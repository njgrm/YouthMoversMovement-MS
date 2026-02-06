import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/category.dart';

export '../models/category.dart';

/// Repository for category operations.
///
/// Categories are managed by Admins only (enforced by Firestore rules).
class CategoryRepository {
  final FirebaseFirestore _firestore;

  CategoryRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Reference to the categories collection in Firestore.
  CollectionReference<Map<String, dynamic>> get _categoriesCollection =>
      _firestore.collection('categories');

  /// Streams all categories ordered by value.
  Stream<List<Category>> streamCategories() {
    return _categoriesCollection
        .orderBy('value')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Category.fromFirestore(doc)).toList(),
        );
  }

  /// Gets a single category by ID.
  Future<Category?> getCategory(String categoryId) async {
    try {
      final doc = await _categoriesCollection.doc(categoryId).get();
      if (!doc.exists) return null;
      return Category.fromFirestore(doc);
    } catch (e) {
      throw Exception('Failed to get category: $e');
    }
  }

  /// Creates a new category.
  ///
  /// Only admins should call this method (enforced by Firestore rules).
  Future<String> createCategory({
    String? prefix,
    required String value,
    required String description,
  }) async {
    try {
      final docRef = await _categoriesCollection.add({
        'prefix': prefix,
        'value': value,
        'description': description,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create category: $e');
    }
  }

  /// Updates an existing category.
  ///
  /// Only admins should call this method (enforced by Firestore rules).
  Future<void> updateCategory({
    required String categoryId,
    String? prefix,
    required String value,
    required String description,
  }) async {
    try {
      await _categoriesCollection.doc(categoryId).update({
        'prefix': prefix,
        'value': value,
        'description': description,
      });
    } catch (e) {
      throw Exception('Failed to update category: $e');
    }
  }

  /// Deletes a category.
  ///
  /// Only admins should call this method (enforced by Firestore rules).
  /// Note: This does NOT remove the categoryId from members who have it.
  Future<void> deleteCategory(String categoryId) async {
    try {
      await _categoriesCollection.doc(categoryId).delete();
    } catch (e) {
      throw Exception('Failed to delete category: $e');
    }
  }
}

/// Provider for the CategoryRepository instance.
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository();
});

/// Provider for streaming all categories.
final categoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).streamCategories();
});
