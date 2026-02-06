import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/attendance.dart';

/// Provider for the AttendanceRepository.
final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository();
});

/// Provider that streams attendance records for a specific event.
/// Returns a set of member IDs who are marked present.
final eventAttendanceProvider = StreamProvider.family<Set<String>, String>((
  ref,
  eventId,
) {
  return ref.watch(attendanceRepositoryProvider).streamEventAttendance(eventId);
});

/// Provider that gets the attendance count for a specific event.
final eventAttendanceCountProvider = StreamProvider.family<int, String>((
  ref,
  eventId,
) {
  return ref
      .watch(attendanceRepositoryProvider)
      .streamEventAttendanceCount(eventId);
});

/// Repository for managing attendance records in Firestore.
///
/// Uses the "Implicit Absent" strategy:
/// - A record in the collection = Present
/// - No record + event incomplete = Unmarked
/// - No record + event complete = Absent
class AttendanceRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _attendanceRef =>
      _firestore.collection('attendance');

  /// Marks a member as present for an event.
  ///
  /// Uses a composite document ID (eventId_memberId) for easy lookup
  /// and to prevent duplicates.
  Future<void> markPresent({
    required String eventId,
    required String memberId,
    required String markedBy,
  }) async {
    final docId = '${eventId}_$memberId';
    await _attendanceRef.doc(docId).set({
      'eventId': eventId,
      'memberId': memberId,
      'markedAt': FieldValue.serverTimestamp(),
      'markedBy': markedBy,
    });
  }

  /// Marks a member as absent for an event.
  ///
  /// This simply deletes the attendance record, making them "implicitly absent".
  Future<void> markAbsent({
    required String eventId,
    required String memberId,
  }) async {
    final docId = '${eventId}_$memberId';
    await _attendanceRef.doc(docId).delete();
  }

  /// Toggles attendance for a member at an event.
  ///
  /// Returns true if now present, false if now absent.
  Future<bool> toggleAttendance({
    required String eventId,
    required String memberId,
    required String markedBy,
  }) async {
    final docId = '${eventId}_$memberId';
    final doc = await _attendanceRef.doc(docId).get();

    if (doc.exists) {
      await _attendanceRef.doc(docId).delete();
      return false; // Now absent
    } else {
      await _attendanceRef.doc(docId).set({
        'eventId': eventId,
        'memberId': memberId,
        'markedAt': FieldValue.serverTimestamp(),
        'markedBy': markedBy,
      });
      return true; // Now present
    }
  }

  /// Checks if a member is marked present for an event.
  Future<bool> isPresent({
    required String eventId,
    required String memberId,
  }) async {
    final docId = '${eventId}_$memberId';
    final doc = await _attendanceRef.doc(docId).get();
    return doc.exists;
  }

  /// Streams the set of member IDs who are marked present for an event.
  Stream<Set<String>> streamEventAttendance(String eventId) {
    return _attendanceRef.where('eventId', isEqualTo: eventId).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs.map((doc) => doc['memberId'] as String).toSet();
    });
  }

  /// Streams the attendance count for an event.
  Stream<int> streamEventAttendanceCount(String eventId) {
    return _attendanceRef
        .where('eventId', isEqualTo: eventId)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  /// Gets all attendance records for an event.
  Future<List<AttendanceRecord>> getEventAttendance(String eventId) async {
    final snapshot = await _attendanceRef
        .where('eventId', isEqualTo: eventId)
        .get();

    return snapshot.docs
        .map((doc) => AttendanceRecord.fromFirestore(doc))
        .toList();
  }

  /// Gets all attendance records for a member across all events.
  Future<List<AttendanceRecord>> getMemberAttendance(String memberId) async {
    final snapshot = await _attendanceRef
        .where('memberId', isEqualTo: memberId)
        .get();

    return snapshot.docs
        .map((doc) => AttendanceRecord.fromFirestore(doc))
        .toList();
  }

  /// Deletes all attendance records for an event.
  ///
  /// Useful when deleting an event.
  Future<void> deleteEventAttendance(String eventId) async {
    final snapshot = await _attendanceRef
        .where('eventId', isEqualTo: eventId)
        .get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
