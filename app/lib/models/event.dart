import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Represents an event in the YMM system.
///
/// Events can be Fellowships, outreach activities, or other gatherings.
/// Each event has a start and end time, and tracks attendance.
class Event {
  final String id;
  final String title;
  final String description;
  final EventType type;
  final DateTime startTime;
  final DateTime endTime;
  final DateTime createdAt;
  final String createdBy;

  Event({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.startTime,
    required this.endTime,
    required this.createdAt,
    required this.createdBy,
  });

  /// Returns true if the event is completed.
  /// An event is considered completed 2 hours after its end time.
  /// This grace period allows monitors to finish taking attendance.
  bool get isCompleted =>
      DateTime.now().isAfter(endTime.add(const Duration(hours: 2)));

  /// Returns true if the event is currently ongoing.
  bool get isOngoing {
    final now = DateTime.now();
    return now.isAfter(startTime) && now.isBefore(endTime);
  }

  /// Returns true if the event hasn't started yet.
  bool get isUpcoming => DateTime.now().isBefore(startTime);

  /// Returns the duration of the event.
  Duration get duration => endTime.difference(startTime);

  /// Factory constructor to create an Event from Firestore document.
  factory Event.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Event(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      type: EventType.fromString(data['type'] ?? 'fellowship'),
      startTime: (data['startTime'] as Timestamp).toDate(),
      endTime: (data['endTime'] as Timestamp).toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: data['createdBy'] ?? '',
    );
  }

  /// Converts the Event to a Firestore-compatible map.
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'type': type.value,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }

  /// Creates a copy of this Event with the given fields replaced.
  Event copyWith({
    String? id,
    String? title,
    String? description,
    EventType? type,
    DateTime? startTime,
    DateTime? endTime,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return Event(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }

  @override
  String toString() {
    return 'Event(id: $id, title: $title, type: ${type.value}, startTime: $startTime, endTime: $endTime, isCompleted: $isCompleted)';
  }
}

/// Types of events in the YMM system.
enum EventType {
  fellowship('fellowship', 'Fellowship', Icons.favorite),
  event('event', 'Event', Icons.celebration),
  outreach('outreach', 'Outreach', Icons.public),
  training('training', 'Training', Icons.menu_book),
  meeting('meeting', 'Meeting', Icons.groups),
  other('other', 'Other', Icons.push_pin);

  final String value;
  final String label;
  final IconData icon;

  const EventType(this.value, this.label, this.icon);

  /// Creates an EventType from its string value.
  static EventType fromString(String value) {
    return EventType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => EventType.other,
    );
  }
}
