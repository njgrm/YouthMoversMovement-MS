import 'package:cloud_firestore/cloud_firestore.dart';

/// Model representing a category for youth members.
///
/// Categories are used to classify members (e.g., by school, grade, group).
/// The [fullTag] getter combines prefix and value for display.
class Category {
  final String id;

  /// Optional prefix for the category (e.g., 'CHMSU-A')
  final String? prefix;

  /// Required value for the category (e.g., 'A', 'Group 1')
  final String value;

  /// Description of the category
  final String description;

  final DateTime createdAt;

  const Category({
    required this.id,
    this.prefix,
    required this.value,
    required this.description,
    required this.createdAt,
  });

  /// Returns the full tag combining prefix and value.
  ///
  /// Examples:
  /// - If prefix is 'CHMSU-A' and value is 'A' → 'CHMSU-A. A'
  /// - If prefix is null and value is 'Group 1' → 'Group 1'
  String get fullTag {
    if (prefix != null && prefix!.isNotEmpty) {
      return '$prefix. $value';
    }
    return value;
  }

  /// Display name for the category (alias for fullTag)
  String get displayName => fullTag;

  /// Creates a Category from a Firestore document snapshot.
  factory Category.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Category(
      id: doc.id,
      prefix: data['prefix'] as String?,
      value: data['value'] as String? ?? '',
      description: data['description'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Converts the Category to a Map for Firestore storage.
  Map<String, dynamic> toFirestore() {
    return {
      'prefix': prefix,
      'value': value,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Creates a copy of this Category with the given fields replaced.
  Category copyWith({
    String? id,
    String? prefix,
    String? value,
    String? description,
    DateTime? createdAt,
  }) {
    return Category(
      id: id ?? this.id,
      prefix: prefix ?? this.prefix,
      value: value ?? this.value,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() => 'Category(id: $id, fullTag: $fullTag)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Category && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
