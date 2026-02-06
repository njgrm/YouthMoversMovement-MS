import 'package:cloud_firestore/cloud_firestore.dart';

/// Enum representing the user's role in the system.
enum UserRole {
  admin,
  monitor;

  /// Converts a string value to UserRole enum.
  static UserRole fromString(String value) {
    switch (value.toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'monitor':
      default:
        return UserRole.monitor;
    }
  }

  /// Converts UserRole enum to string.
  String toValue() => name;
}

/// Enum representing the user's approval status.
enum UserStatus {
  pending,
  approved,
  rejected;

  /// Converts a string value to UserStatus enum.
  static UserStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'approved':
        return UserStatus.approved;
      case 'rejected':
        return UserStatus.rejected;
      case 'pending':
      default:
        return UserStatus.pending;
    }
  }

  /// Converts UserStatus enum to string.
  String toValue() => name;
}

/// User model representing a user in the YMM-MS system.
///
/// Contains fields for:
/// - [uid]: Firebase Auth unique identifier
/// - [email]: User's email address
/// - [displayName]: User's display name
/// - [role]: User role (admin or monitor)
/// - [status]: Approval status (pending, approved, or rejected)
/// - [createdAt]: Account creation timestamp
class AppUser {
  final String uid;
  final String email;
  final String displayName;
  final UserRole role;
  final UserStatus status;
  final DateTime createdAt;

  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    required this.status,
    required this.createdAt,
  });

  /// Creates an AppUser from a Firestore document snapshot.
  factory AppUser.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return AppUser(
      uid: doc.id,
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      role: UserRole.fromString(data['role'] as String? ?? 'monitor'),
      status: UserStatus.fromString(data['status'] as String? ?? 'pending'),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Creates an AppUser from a Map (useful for testing or local storage).
  factory AppUser.fromMap(Map<String, dynamic> map, String uid) {
    return AppUser(
      uid: uid,
      email: map['email'] as String? ?? '',
      displayName: map['displayName'] as String? ?? '',
      role: UserRole.fromString(map['role'] as String? ?? 'monitor'),
      status: UserStatus.fromString(map['status'] as String? ?? 'pending'),
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
                DateTime.now(),
    );
  }

  /// Converts the AppUser to a Map for Firestore storage.
  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'displayName': displayName,
      'role': role.toValue(),
      'status': status.toValue(),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Creates a copy of this AppUser with the given fields replaced.
  AppUser copyWith({
    String? uid,
    String? email,
    String? displayName,
    UserRole? role,
    UserStatus? status,
    DateTime? createdAt,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Checks if the user is approved.
  bool get isApproved => status == UserStatus.approved;

  /// Checks if the user is pending approval.
  bool get isPending => status == UserStatus.pending;

  /// Checks if the user is an admin.
  bool get isAdmin => role == UserRole.admin;

  /// Checks if the user is a monitor.
  bool get isMonitor => role == UserRole.monitor;

  @override
  String toString() {
    return 'AppUser(uid: $uid, email: $email, displayName: $displayName, role: $role, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUser && other.uid == uid;
  }

  @override
  int get hashCode => uid.hashCode;
}
