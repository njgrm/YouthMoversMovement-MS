import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';

/// Exception thrown when authentication operations fail.
class AuthException implements Exception {
  final String message;
  final String? code;

  const AuthException(this.message, {this.code});

  @override
  String toString() => message;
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

  /// Stream of Firebase Auth state changes.
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Signs in a user with email and password.
  ///
  /// Returns the [AppUser] from Firestore after successful authentication.
  /// Throws [AuthException] if sign-in fails or user document doesn't exist.
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = userCredential.user;
      if (user == null) {
        throw const AuthException('Sign in failed. Please try again.');
      }

      // Fetch user document from Firestore
      final appUser = await getAppUser(user.uid);
      if (appUser == null) {
        throw const AuthException(
          'User profile not found. Please contact support.',
        );
      }

      return appUser;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_getAuthErrorMessage(e.code), code: e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException('An unexpected error occurred: $e');
    }
  }

  /// Signs up a new user with email and password.
  ///
  /// Creates a new Firebase Auth user and a corresponding Firestore document
  /// with status set to 'pending' and role set to 'monitor' by default.
  ///
  /// Returns the created [AppUser].
  /// Throws [AuthException] if sign-up fails.
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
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
      throw AuthException(_getAuthErrorMessage(e.code), code: e.code);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException('An unexpected error occurred: $e');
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
      throw AuthException(_getAuthErrorMessage(e.code), code: e.code);
    } catch (e) {
      throw AuthException('Failed to send password reset email: $e');
    }
  }

  /// Converts Firebase Auth error codes to user-friendly messages.
  String _getAuthErrorMessage(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No user found with this email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password is too weak. Please use at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'operation-not-allowed':
        return 'Email/password sign in is not enabled.';
      case 'invalid-credential':
        return 'Invalid email or password. Please try again.';
      default:
        return 'Authentication failed. Please try again.';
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
