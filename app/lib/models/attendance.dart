import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents an attendance record for a member at an event.
///
/// Following the "Implicit Absent" strategy:
/// - If a record EXISTS: Member is PRESENT
/// - If NO record exists AND event.isCompleted is false: Member is UNMARKED
/// - If NO record exists AND event.isCompleted is true: Member is ABSENT
class AttendanceRecord {
  final String id;
  final String eventId;
  final String memberId;
  final DateTime markedAt;
  final String markedBy;

  AttendanceRecord({
    required this.id,
    required this.eventId,
    required this.memberId,
    required this.markedAt,
    required this.markedBy,
  });

  /// Factory constructor to create an AttendanceRecord from Firestore document.
  factory AttendanceRecord.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AttendanceRecord(
      id: doc.id,
      eventId: data['eventId'] ?? '',
      memberId: data['memberId'] ?? '',
      markedAt: (data['markedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      markedBy: data['markedBy'] ?? '',
    );
  }

  /// Converts the AttendanceRecord to a Firestore-compatible map.
  Map<String, dynamic> toFirestore() {
    return {
      'eventId': eventId,
      'memberId': memberId,
      'markedAt': Timestamp.fromDate(markedAt),
      'markedBy': markedBy,
    };
  }

  @override
  String toString() {
    return 'AttendanceRecord(id: $id, eventId: $eventId, memberId: $memberId, markedAt: $markedAt)';
  }
}

/// Represents the calculated attendance status for a member at an event.
enum AttendanceStatus {
  /// Member is marked as present (attendance record exists).
  present,

  /// Event is not completed and member has not been marked yet.
  unmarked,

  /// Event is completed and member was never marked (implicitly absent).
  absent,
}
