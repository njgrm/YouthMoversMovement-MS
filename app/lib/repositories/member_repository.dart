import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/member.dart';

/// Repository for member operations.
///
/// Members are data-only records (Youth) - they do not have login accounts.
class MemberRepository {
  final FirebaseFirestore _firestore;

  MemberRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Reference to the members collection in Firestore.
  CollectionReference<Map<String, dynamic>> get _membersCollection =>
      _firestore.collection('members');

  /// Streams all members ordered by last name.
  Stream<List<Member>> streamMembers() {
    return _membersCollection
        .orderBy('lastName')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Member.fromFirestore(doc)).toList(),
        );
  }

  /// Streams members filtered by search query.
  ///
  /// Searches by first name and last name (case-insensitive).
  /// Note: Firestore doesn't support full-text search, so we fetch all
  /// and filter client-side. For large datasets, consider Algolia.
  Stream<List<Member>> streamMembersWithSearch(String query) {
    return streamMembers().map((members) {
      if (query.isEmpty) return members;
      final lowerQuery = query.toLowerCase();
      return members.where((member) {
        return member.firstName.toLowerCase().contains(lowerQuery) ||
            member.lastName.toLowerCase().contains(lowerQuery) ||
            member.fullName.toLowerCase().contains(lowerQuery) ||
            (member.school?.toLowerCase().contains(lowerQuery) ?? false);
      }).toList();
    });
  }

  /// Streams members filtered by category.
  Stream<List<Member>> streamMembersByCategory(String? categoryId) {
    if (categoryId == null) {
      return streamMembers();
    }
    return _membersCollection
        .where('categoryId', isEqualTo: categoryId)
        .orderBy('lastName')
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Member.fromFirestore(doc)).toList(),
        );
  }

  /// Gets a single member by ID.
  Future<Member?> getMember(String memberId) async {
    try {
      final doc = await _membersCollection.doc(memberId).get();
      if (!doc.exists) return null;
      return Member.fromFirestore(doc);
    } catch (e) {
      throw Exception('Failed to get member: $e');
    }
  }

  /// Streams a single member by ID.
  Stream<Member?> streamMember(String memberId) {
    return _membersCollection.doc(memberId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return Member.fromFirestore(doc);
    });
  }

  /// Creates a new member.
  Future<String> createMember({
    required String firstName,
    required String lastName,
    String? school,
    String? categoryId,
    String? photoUrl,
  }) async {
    try {
      final docRef = await _membersCollection.add({
        'firstName': firstName,
        'lastName': lastName,
        'school': school,
        'categoryId': categoryId,
        'photoUrl': photoUrl,
        'stats': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': null,
      });
      return docRef.id;
    } catch (e) {
      throw Exception('Failed to create member: $e');
    }
  }

  /// Updates an existing member.
  Future<void> updateMember({
    required String memberId,
    required String firstName,
    required String lastName,
    String? school,
    String? categoryId,
    String? photoUrl,
  }) async {
    try {
      await _membersCollection.doc(memberId).update({
        'firstName': firstName,
        'lastName': lastName,
        'school': school,
        'categoryId': categoryId,
        'photoUrl': photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update member: $e');
    }
  }

  /// Updates only the photo URL of a member.
  Future<void> updateMemberPhoto({
    required String memberId,
    String? photoUrl,
  }) async {
    try {
      await _membersCollection.doc(memberId).update({
        'photoUrl': photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update member photo: $e');
    }
  }

  /// Updates only the category of a member.
  Future<void> updateMemberCategory({
    required String memberId,
    String? categoryId,
  }) async {
    try {
      await _membersCollection.doc(memberId).update({
        'categoryId': categoryId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update member category: $e');
    }
  }

  /// Deletes a member.
  Future<void> deleteMember(String memberId) async {
    try {
      await _membersCollection.doc(memberId).delete();
    } catch (e) {
      throw Exception('Failed to delete member: $e');
    }
  }

  /// Gets the count of members in a specific category.
  Future<int> getMemberCountByCategory(String categoryId) async {
    try {
      final snapshot = await _membersCollection
          .where('categoryId', isEqualTo: categoryId)
          .count()
          .get();
      return snapshot.count ?? 0;
    } catch (e) {
      throw Exception('Failed to get member count: $e');
    }
  }
}

/// Provider for the MemberRepository instance.
final memberRepositoryProvider = Provider<MemberRepository>((ref) {
  return MemberRepository();
});

/// Provider for streaming all members.
final membersProvider = StreamProvider<List<Member>>((ref) {
  return ref.watch(memberRepositoryProvider).streamMembers();
});

/// Provider for the current search query.
final memberSearchQueryProvider = StateProvider<String>((ref) {
  return '';
});

/// Provider for streaming members with search filter.
final filteredMembersProvider = StreamProvider<List<Member>>((ref) {
  final query = ref.watch(memberSearchQueryProvider);
  return ref.watch(memberRepositoryProvider).streamMembersWithSearch(query);
});

/// Provider for streaming a single member.
final memberDetailProvider = StreamProvider.family<Member?, String>((
  ref,
  memberId,
) {
  return ref.watch(memberRepositoryProvider).streamMember(memberId);
});
