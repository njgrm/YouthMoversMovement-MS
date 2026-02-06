import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_user.dart';

/// Repository for user management operations.
///
/// Used by Admins to:
/// - Fetch pending users for approval
/// - Approve or reject users
/// - Fetch all users
class UserRepository {
  final FirebaseFirestore _firestore;

  UserRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Reference to the users collection in Firestore.
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Streams all users with 'pending' status.
  ///
  /// Used by admins to see new user requests that need approval.
  /// Note: To sort by createdAt, create a composite index in Firebase Console
  /// for: users(status ASC, createdAt DESC)
  Stream<List<AppUser>> streamPendingUsers() {
    return _usersCollection
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) {
          final users = snapshot.docs
              .map((doc) => AppUser.fromFirestore(doc))
              .toList();
          // Sort client-side by createdAt descending
          users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return users;
        });
  }

  /// Streams all approved users.
  /// Note: To sort by createdAt, create a composite index in Firebase Console
  /// for: users(status ASC, createdAt DESC)
  Stream<List<AppUser>> streamApprovedUsers() {
    return _usersCollection
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .map((snapshot) {
          final users = snapshot.docs
              .map((doc) => AppUser.fromFirestore(doc))
              .toList();
          // Sort client-side by createdAt descending
          users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return users;
        });
  }

  /// Streams all users regardless of status.
  Stream<List<AppUser>> streamAllUsers() {
    return _usersCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => AppUser.fromFirestore(doc)).toList(),
        );
  }

  /// Approves a pending user by updating their status to 'approved'.
  ///
  /// Only admins should call this method (enforced by Firestore rules).
  Future<void> approveUser(String userId) async {
    try {
      await _usersCollection.doc(userId).update({'status': 'approved'});
    } catch (e) {
      throw Exception('Failed to approve user: $e');
    }
  }

  /// Rejects a pending user by updating their status to 'rejected'.
  ///
  /// Only admins should call this method (enforced by Firestore rules).
  Future<void> rejectUser(String userId) async {
    try {
      await _usersCollection.doc(userId).update({'status': 'rejected'});
    } catch (e) {
      throw Exception('Failed to reject user: $e');
    }
  }

  /// Updates a user's role.
  ///
  /// Only admins should call this method (enforced by Firestore rules).
  Future<void> updateUserRole(String userId, UserRole newRole) async {
    try {
      await _usersCollection.doc(userId).update({'role': newRole.toValue()});
    } catch (e) {
      throw Exception('Failed to update user role: $e');
    }
  }

  /// Fetches a single user by ID.
  Future<AppUser?> getUser(String userId) async {
    try {
      final doc = await _usersCollection.doc(userId).get();
      if (!doc.exists || doc.data() == null) {
        return null;
      }
      return AppUser.fromFirestore(doc);
    } catch (e) {
      throw Exception('Failed to fetch user: $e');
    }
  }
}

/// Provider for the UserRepository instance.
final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository();
});

/// Provider for streaming pending users.
final pendingUsersProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(userRepositoryProvider).streamPendingUsers();
});

/// Provider for streaming approved users.
final approvedUsersProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(userRepositoryProvider).streamApprovedUsers();
});

/// Provider for streaming all users.
final allUsersProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(userRepositoryProvider).streamAllUsers();
});
