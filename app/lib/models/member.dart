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
///
/// A member can have TWO categories:
/// - [generalCategoryId]: A general category (no prefix, e.g., "A" for resident watchers)
/// - [schoolCategoryId]: A school-specific category (with prefix, e.g., "CHMSU-A. A")
class Member {
  final String id;
  final String firstName;
  final String lastName;

  /// School or institution name (optional)
  final String? school;

  /// General category ID (categories without prefix, e.g., "A", "B")
  /// Represents the member's general status across all fellowships
  final String? generalCategoryId;

  /// School-specific category ID (categories with prefix, e.g., "CHMSU-A. A")
  /// Represents the member's status at their specific school fellowship
  final String? schoolCategoryId;

  /// Profile photo URL stored in Firebase Storage (optional)
  final String? photoUrl;

  /// Last attendance date for tracking activity
  final DateTime? lastAttended;

  /// Flag to manually override inactive status display
  /// When true, shows red text regardless of lastAttended date
  /// When false, uses automatic calculation based on lastAttended
  final bool? manualInactiveOverride;

  /// Attendance statistics (placeholder for Phase 3)
  final MemberStats? stats;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const Member({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.school,
    this.generalCategoryId,
    this.schoolCategoryId,
    this.photoUrl,
    this.lastAttended,
    this.manualInactiveOverride,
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

  /// Returns true if member has any category assigned.
  bool get hasAnyCategory =>
      generalCategoryId != null || schoolCategoryId != null;

  /// Returns list of all category IDs for this member.
  List<String> get allCategoryIds => [
    if (generalCategoryId != null) generalCategoryId!,
    if (schoolCategoryId != null) schoolCategoryId!,
  ];

  /// Returns true if the member is considered long-term inactive.
  ///
  /// A member is inactive if:
  /// 1. [manualInactiveOverride] is explicitly set to true, OR
  /// 2. [lastAttended] is not null AND it has been more than 365 days.
  ///
  /// If [manualInactiveOverride] is false, always returns false (manual correction).
  bool get isLongTermInactive {
    // Manual override takes precedence
    if (manualInactiveOverride != null) {
      return manualInactiveOverride!;
    }

    // Automatic calculation based on lastAttended
    if (lastAttended == null) return false;
    final daysSinceLastAttendance = DateTime.now()
        .difference(lastAttended!)
        .inDays;
    return daysSinceLastAttendance > 365;
  }

  /// Creates a Member from a Firestore document snapshot.
  factory Member.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Member(
      id: doc.id,
      firstName: data['firstName'] as String? ?? '',
      lastName: data['lastName'] as String? ?? '',
      school: data['school'] as String?,
      generalCategoryId: data['generalCategoryId'] as String?,
      schoolCategoryId: data['schoolCategoryId'] as String?,
      photoUrl: data['photoUrl'] as String?,
      lastAttended: (data['lastAttended'] as Timestamp?)?.toDate(),
      manualInactiveOverride: data['manualInactiveOverride'] as bool?,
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
      'generalCategoryId': generalCategoryId,
      'schoolCategoryId': schoolCategoryId,
      'photoUrl': photoUrl,
      'lastAttended': lastAttended != null
          ? Timestamp.fromDate(lastAttended!)
          : null,
      'manualInactiveOverride': manualInactiveOverride,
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
    String? generalCategoryId,
    String? schoolCategoryId,
    String? photoUrl,
    DateTime? lastAttended,
    bool? manualInactiveOverride,
    MemberStats? stats,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Member(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      school: school ?? this.school,
      generalCategoryId: generalCategoryId ?? this.generalCategoryId,
      schoolCategoryId: schoolCategoryId ?? this.schoolCategoryId,
      photoUrl: photoUrl ?? this.photoUrl,
      lastAttended: lastAttended ?? this.lastAttended,
      manualInactiveOverride:
          manualInactiveOverride ?? this.manualInactiveOverride,
      stats: stats ?? this.stats,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Creates a copy with all categories cleared (set to null)
  Member clearCategories() {
    return Member(
      id: id,
      firstName: firstName,
      lastName: lastName,
      school: school,
      generalCategoryId: null,
      schoolCategoryId: null,
      photoUrl: photoUrl,
      lastAttended: lastAttended,
      manualInactiveOverride: manualInactiveOverride,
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
