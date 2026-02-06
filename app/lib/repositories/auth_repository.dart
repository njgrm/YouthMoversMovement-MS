import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';

/// Exception thrown when authentication operations fail.
class AuthException implements Exception {
  final String message;
  final String? code;
  final AuthErrorType type;

  const AuthException(
    this.message, {
    this.code,
    this.type = AuthErrorType.unknown,
  });

  @override
  String toString() => message;
}

/// Types of authentication errors for specific handling.
enum AuthErrorType {
  invalidCredentials,
  networkError,
  userNotFound,
  userDisabled,
  tooManyRequests,
  serverError,
  unknown,
}

/// Repository handling all authentication operations.
///
/// Provides methods for:
/// - Sign In with email/password
/// - Sign Up with email/password (creates Firestore user doc with 'pending' status)
/// - Sign Out
/// - Get current user from Firestore
/// - Stream auth state changes
class AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  /// Reference to the users collection in Firestore.
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Returns the current Firebase Auth user, or null if not signed in.
  User? get currentFirebaseUser => _auth.currentUser;

  /// Checks if user has a valid cached session (can work offline).
  ///
  /// Returns true if user is already authenticated via cached session.
  /// This allows offline access for users who have previously logged in.
  bool get hasCachedSession => _auth.currentUser != null;

  /// Attempts to restore a cached session without network.
  ///
  /// Returns the [AppUser] if a cached session exists and user data is available.
  /// Returns null if no cached session or user data unavailable.
  Future<AppUser?> tryRestoreCachedSession() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      // Try to get user data from Firestore cache
      final doc = await _usersCollection.doc(user.uid).get(
        const GetOptions(source: Source.cache),
      );
      if (doc.exists && doc.data() != null) {
        return AppUser.fromFirestore(doc);
      }
    } catch (_) {
      // Cache miss, try server if online
      try {
        return await getAppUser(user.uid);
      } catch (_) {
        // Return minimal user info from Firebase Auth
        return null;
      }
    }
    return null;
  }

  /// Stream of Firebase Auth state changes.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Signs in a user with email and password.
  ///
  /// Returns the [AppUser] from Firestore after successful authentication.
  ///
  /// **Offline Behavior:**
  /// - If user has a cached session from previous login, they can access
  ///   the app offline without re-entering credentials.
  /// - New logins (first-time or expired session) require internet.
  ///
  /// Throws [AuthException] if sign-in fails or user document doesn't exist.
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      // Check if we already have a cached session for this email
      final currentUser = _auth.currentUser;
      if (currentUser != null &&
          currentUser.email?.toLowerCase() == email.trim().toLowerCase()) {
        // User already logged in - try to use cached data
        final cachedUser = await tryRestoreCachedSession();
        if (cachedUser != null) {
          return cachedUser;
        }
      }

      // Attempt network authentication
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = userCredential.user;
      if (user == null) {
        throw const AuthException('Sign in failed. Please try again.');
      }

      // Fetch user document from Firestore (will use cache if offline)
      final appUser = await getAppUser(user.uid);
      if (appUser == null) {
        throw const AuthException(
          'User profile not found. Please contact support.',
        );
      }

      return appUser;
    } on FirebaseAuthException catch (e) {
      // Check for cached session on network errors
      if (e.code == 'network-request-failed') {
        final cachedUser = await tryRestoreCachedSession();
        if (cachedUser != null) {
          return cachedUser;
        }
      }
      final errorInfo = _getAuthErrorInfo(e.code);
      throw AuthException(
        errorInfo.message,
        code: e.code,
        type: errorInfo.type,
      );
    } on SocketException catch (_) {
      // Try cached session before throwing error
      final cachedUser = await tryRestoreCachedSession();
      if (cachedUser != null) {
        return cachedUser;
      }
      throw const AuthException(
        'No internet connection. You need to log in online at least once before using the app offline.',
        code: 'network-error',
        type: AuthErrorType.networkError,
      );
    } catch (e) {
      if (e is AuthException) rethrow;
      // Check if error message contains network-related keywords
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('network') ||
          errorString.contains('timeout') ||
          errorString.contains('unreachable') ||
          errorString.contains('connection')) {
        // Try cached session before throwing error
        final cachedUser = await tryRestoreCachedSession();
        if (cachedUser != null) {
          return cachedUser;
        }
        throw const AuthException(
          'Network error. You need to log in online at least once to use the app offline.',
          code: 'network-error',
          type: AuthErrorType.networkError,
        );
      }
      throw AuthException(
        'Authentication failed: ${_getReadableError(e)}',
        type: AuthErrorType.unknown,
      );
    }
  }

  /// Checks if the device has an active network connection.
  Future<bool> _hasNetworkConnection() async {
    try {
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(const Duration(seconds: 5));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException catch (_) {
      return false;
    } on TimeoutException catch (_) {
      return false;
    } catch (_) {
      // If we can't determine, assume connected and let Firebase handle it
      return true;
    }
  }

  /// Converts an exception to a readable error message.
  String _getReadableError(dynamic e) {
    final errorString = e.toString();
    if (errorString.contains('network')) {
      return 'Network connection issue';
    }
    if (errorString.contains('timeout')) {
      return 'Connection timed out';
    }
    if (errorString.length > 100) {
      return 'An unexpected error occurred';
    }
    return errorString;
  }

  /// Signs up a new user with email and password.
  ///
  /// Creates a new Firebase Auth user and a corresponding Firestore document
  /// with status set to 'pending' and role set to 'monitor' by default.
  ///
  /// **Note:** Registration always requires internet connection.
  /// Once registered and logged in, users can use the app offline.
  ///
  /// Returns the created [AppUser].
  /// Throws [AuthException] if sign-up fails.
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    // Check network connectivity first - registration always needs internet
    if (!await _hasNetworkConnection()) {
      throw const AuthException(
        'Internet required to create an account. Once registered, you can use the app offline.',
        code: 'network-error',
        type: AuthErrorType.networkError,
      );
    }

    try {
      // Create Firebase Auth user
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = userCredential.user;
      if (user == null) {
        throw const AuthException('Sign up failed. Please try again.');
      }

      // Update display name in Firebase Auth
      await user.updateDisplayName(displayName.trim());

      // Create user document in Firestore with 'pending' status
      final appUser = AppUser(
        uid: user.uid,
        email: email.trim(),
        displayName: displayName.trim(),
        role: UserRole.monitor, // Default role is monitor
        status: UserStatus.pending, // Default status is pending
        createdAt: DateTime.now(),
      );

      await _usersCollection.doc(user.uid).set(appUser.toFirestore());

      return appUser;
    } on FirebaseAuthException catch (e) {
      final errorInfo = _getAuthErrorInfo(e.code);
      throw AuthException(
        errorInfo.message,
        code: e.code,
        type: errorInfo.type,
      );
    } on SocketException catch (_) {
      throw const AuthException(
        'Network error. Please check your internet connection.',
        code: 'network-error',
        type: AuthErrorType.networkError,
      );
    } catch (e) {
      if (e is AuthException) rethrow;
      // Check if error message contains network-related keywords
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('network') ||
          errorString.contains('timeout') ||
          errorString.contains('unreachable') ||
          errorString.contains('connection')) {
        throw const AuthException(
          'Network error. Please check your internet connection and try again.',
          code: 'network-error',
          type: AuthErrorType.networkError,
        );
      }
      throw AuthException(
        'Sign up failed: ${_getReadableError(e)}',
        type: AuthErrorType.unknown,
      );
    }
  }

  /// Signs out the current user.
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw AuthException('Sign out failed: $e');
    }
  }

  /// Fetches the [AppUser] document from Firestore for the given [uid].
  ///
  /// Returns null if the document doesn't exist.
  Future<AppUser?> getAppUser(String uid) async {
    try {
      final doc = await _usersCollection.doc(uid).get();
      if (!doc.exists || doc.data() == null) {
        return null;
      }
      return AppUser.fromFirestore(doc);
    } catch (e) {
      throw AuthException('Failed to fetch user profile: $e');
    }
  }

  /// Streams the [AppUser] document from Firestore for the given [uid].
  ///
  /// Returns null if the user is not authenticated.
  Stream<AppUser?> streamAppUser(String uid) {
    return _usersCollection.doc(uid).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) {
        return null;
      }
      return AppUser.fromFirestore(doc);
    });
  }

  /// Sends a password reset email to the given email address.
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      final errorInfo = _getAuthErrorInfo(e.code);
      throw AuthException(
        errorInfo.message,
        code: e.code,
        type: errorInfo.type,
      );
    } catch (e) {
      throw AuthException('Failed to send password reset email: $e');
    }
  }

  /// Converts Firebase Auth error codes to user-friendly messages and error types.
  ({String message, AuthErrorType type}) _getAuthErrorInfo(String code) {
    switch (code) {
      case 'user-not-found':
        return (
          message: 'No account found with this email address.',
          type: AuthErrorType.userNotFound,
        );
      case 'wrong-password':
        return (
          message: 'Incorrect password. Please check and try again.',
          type: AuthErrorType.invalidCredentials,
        );
      case 'invalid-credential':
        return (
          message: 'Invalid email or password. Please check your credentials.',
          type: AuthErrorType.invalidCredentials,
        );
      case 'email-already-in-use':
        return (
          message: 'An account with this email already exists.',
          type: AuthErrorType.unknown,
        );
      case 'weak-password':
        return (
          message: 'Password is too weak. Please use at least 6 characters.',
          type: AuthErrorType.unknown,
        );
      case 'invalid-email':
        return (
          message: 'Please enter a valid email address.',
          type: AuthErrorType.unknown,
        );
      case 'user-disabled':
        return (
          message: 'This account has been disabled. Please contact support.',
          type: AuthErrorType.userDisabled,
        );
      case 'too-many-requests':
        return (
          message:
              'Too many failed attempts. Please wait a few minutes and try again.',
          type: AuthErrorType.tooManyRequests,
        );
      case 'operation-not-allowed':
        return (
          message: 'Email/password sign in is not enabled.',
          type: AuthErrorType.serverError,
        );
      case 'network-request-failed':
        return (
          message: 'Network error. Please check your internet connection.',
          type: AuthErrorType.networkError,
        );
      default:
        // Check if the code contains network-related keywords
        if (code.toLowerCase().contains('network')) {
          return (
            message: 'Network error. Please check your internet connection.',
            type: AuthErrorType.networkError,
          );
        }
        return (
          message: 'Authentication failed. Please try again.',
          type: AuthErrorType.unknown,
        );
    }
  }
}

/// Provider for the AuthRepository instance.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

/// Provider for the Firebase Auth state changes stream.
final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

/// Provider for the current AppUser from Firestore.
///
/// This provider depends on authStateChangesProvider and fetches the
/// corresponding user document from Firestore when the auth state changes.
final currentAppUserProvider = StreamProvider<AppUser?>((ref) {
  final authState = ref.watch(authStateChangesProvider);

  return authState.when(
    data: (user) {
      if (user == null) {
        return Stream.value(null);
      }
      return ref.watch(authRepositoryProvider).streamAppUser(user.uid);
    },
    loading: () => Stream.value(null),
    error: (_, __) => Stream.value(null),
  );
});
