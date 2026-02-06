import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/event.dart';

/// Provider for the EventRepository.
final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository();
});

/// Provider that streams all events ordered by start time.
final allEventsProvider = StreamProvider<List<Event>>((ref) {
  return ref.watch(eventRepositoryProvider).streamAllEvents();
});

/// Provider that streams upcoming events (endTime > now).
final upcomingEventsProvider = StreamProvider<List<Event>>((ref) {
  return ref.watch(eventRepositoryProvider).streamUpcomingEvents();
});

/// Provider that streams past events (endTime <= now).
final pastEventsProvider = StreamProvider<List<Event>>((ref) {
  return ref.watch(eventRepositoryProvider).streamPastEvents();
});

/// Provider for a single event by ID.
final eventByIdProvider = StreamProvider.family<Event?, String>((ref, eventId) {
  return ref.watch(eventRepositoryProvider).streamEventById(eventId);
});

/// Repository for managing events in Firestore.
///
/// Handles CRUD operations for the 'events' collection.
class EventRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _eventsRef =>
      _firestore.collection('events');

  /// Creates a new event in Firestore.
  ///
  /// Returns the ID of the created event.
  Future<String> createEvent({
    required String title,
    required String description,
    required EventType type,
    required DateTime startTime,
    required DateTime endTime,
    required String createdBy,
  }) async {
    final docRef = await _eventsRef.add({
      'title': title,
      'description': description,
      'type': type.value,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': createdBy,
    });
    return docRef.id;
  }

  /// Updates an existing event in Firestore.
  Future<void> updateEvent({
    required String eventId,
    String? title,
    String? description,
    EventType? type,
    DateTime? startTime,
    DateTime? endTime,
  }) async {
    final updates = <String, dynamic>{};

    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (type != null) updates['type'] = type.value;
    if (startTime != null) updates['startTime'] = Timestamp.fromDate(startTime);
    if (endTime != null) updates['endTime'] = Timestamp.fromDate(endTime);

    if (updates.isNotEmpty) {
      await _eventsRef.doc(eventId).update(updates);
    }
  }

  /// Deletes an event from Firestore.
  ///
  /// Note: This does NOT delete associated attendance records.
  /// Consider cleaning those up separately if needed.
  Future<void> deleteEvent(String eventId) async {
    await _eventsRef.doc(eventId).delete();
  }

  /// Streams all events ordered by start time (newest first).
  Stream<List<Event>> streamAllEvents() {
    return _eventsRef.orderBy('startTime', descending: true).snapshots().map((
      snapshot,
    ) {
      return snapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
    });
  }

  /// Streams upcoming events (endTime > now).
  Stream<List<Event>> streamUpcomingEvents() {
    return _eventsRef
        .where('endTime', isGreaterThan: Timestamp.now())
        .orderBy('endTime', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
        });
  }

  /// Streams past events (endTime <= now).
  Stream<List<Event>> streamPastEvents() {
    return _eventsRef
        .where('endTime', isLessThanOrEqualTo: Timestamp.now())
        .orderBy('endTime', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => Event.fromFirestore(doc)).toList();
        });
  }

  /// Streams a single event by ID.
  Stream<Event?> streamEventById(String eventId) {
    return _eventsRef.doc(eventId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return Event.fromFirestore(doc);
    });
  }

  /// Gets a single event by ID.
  Future<Event?> getEventById(String eventId) async {
    final doc = await _eventsRef.doc(eventId).get();
    if (!doc.exists) return null;
    return Event.fromFirestore(doc);
  }
}
