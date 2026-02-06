import 'package:cloud_firestore/cloud_firestore.dart';

/// Statistics placeholder for member attendance.
///
/// This will be populated with actual attendance data in Phase 3.
class MemberStats {
  final int totalEvents;
  final int presentCount;
  final int absentCount;

  const MemberStats({
    this.totalEvents = 0,
    this.presentCount = 0,
    this.absentCount = 0,
  });

  /// Returns the attendance percentage (0-100).
  double get attendancePercentage {
    if (totalEvents == 0) return 0;
    return (presentCount / totalEvents) * 100;
  }

  factory MemberStats.fromMap(Map<String, dynamic>? data) {
    if (data == null) return const MemberStats();
    return MemberStats(
      totalEvents: data['totalEvents'] as int? ?? 0,
      presentCount: data['presentCount'] as int? ?? 0,
      absentCount: data['absentCount'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'totalEvents': totalEvents,
      'presentCount': presentCount,
      'absentCount': absentCount,
    };
  }

  @override
  String toString() =>
      'MemberStats(total: $totalEvents, present: $presentCount, absent: $absentCount)';
}

/// Model representing a youth member.
///
/// Members are the youth participants in the movement.
/// They DO NOT have login accounts - they are data records only.
class Member {
  final String id;
  final String firstName;
  final String lastName;

  /// School or institution name (optional)
  final String? school;

  /// Category ID for grouping (nullable/optional)
  final String? categoryId;

  /// Profile photo URL stored in Firebase Storage (optional)
  final String? photoUrl;

  /// Attendance statistics (placeholder for Phase 3)
  final MemberStats? stats;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const Member({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.school,
    this.categoryId,
    this.photoUrl,
    this.stats,
    required this.createdAt,
    this.updatedAt,
  });

  /// Returns the full name of the member.
  String get fullName => '$firstName $lastName';

  /// Returns initials for avatar display.
  String get initials {
    final first = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';
    final last = lastName.isNotEmpty ? lastName[0].toUpperCase() : '';
    return '$first$last';
  }

  /// Creates a Member from a Firestore document snapshot.
  factory Member.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Member(
      id: doc.id,
      firstName: data['firstName'] as String? ?? '',
      lastName: data['lastName'] as String? ?? '',
      school: data['school'] as String?,
      categoryId: data['categoryId'] as String?,
      photoUrl: data['photoUrl'] as String?,
      stats: MemberStats.fromMap(data['stats'] as Map<String, dynamic>?),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Converts the Member to a Map for Firestore storage.
  Map<String, dynamic> toFirestore() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'school': school,
      'categoryId': categoryId,
      'photoUrl': photoUrl,
      'stats': stats?.toMap(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }

  /// Creates a copy of this Member with the given fields replaced.
  Member copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? school,
    String? categoryId,
    String? photoUrl,
    MemberStats? stats,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Member(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      school: school ?? this.school,
      categoryId: categoryId ?? this.categoryId,
      photoUrl: photoUrl ?? this.photoUrl,
      stats: stats ?? this.stats,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Creates a copy with category cleared (set to null)
  Member clearCategory() {
    return Member(
      id: id,
      firstName: firstName,
      lastName: lastName,
      school: school,
      categoryId: null,
      photoUrl: photoUrl,
      stats: stats,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  @override
  String toString() => 'Member(id: $id, name: $fullName)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Member && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
