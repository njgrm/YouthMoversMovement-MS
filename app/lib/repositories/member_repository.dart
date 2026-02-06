import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/member.dart';

/// Enum for sorting members by different fields.
enum MemberSortField { firstName, lastName, school, createdAt, lastAttended }

/// Enum for sort direction.
enum SortDirection { ascending, descending }

/// Model for member sorting options.
class MemberSortOption {
  final MemberSortField field;
  final SortDirection direction;

  const MemberSortOption({
    this.field = MemberSortField.firstName,
    this.direction = SortDirection.ascending,
  });

  MemberSortOption copyWith({
    MemberSortField? field,
    SortDirection? direction,
  }) {
    return MemberSortOption(
      field: field ?? this.field,
      direction: direction ?? this.direction,
    );
  }
}

/// Model for member filter options.
class MemberFilterOption {
  final String? generalCategoryId;
  final String? schoolCategoryId;
  final bool? showInactiveOnly;

  const MemberFilterOption({
    this.generalCategoryId,
    this.schoolCategoryId,
    this.showInactiveOnly,
  });

  bool get hasActiveFilters =>
      generalCategoryId != null ||
      schoolCategoryId != null ||
      showInactiveOnly == true;

  MemberFilterOption copyWith({
    String? generalCategoryId,
    String? schoolCategoryId,
    bool? showInactiveOnly,
    bool clearGeneralCategory = false,
    bool clearSchoolCategory = false,
    bool clearInactiveFilter = false,
  }) {
    return MemberFilterOption(
      generalCategoryId: clearGeneralCategory
          ? null
          : (generalCategoryId ?? this.generalCategoryId),
      schoolCategoryId: clearSchoolCategory
          ? null
          : (schoolCategoryId ?? this.schoolCategoryId),
      showInactiveOnly: clearInactiveFilter
          ? null
          : (showInactiveOnly ?? this.showInactiveOnly),
    );
  }

  MemberFilterOption clear() {
    return const MemberFilterOption();
  }
}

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
    String? generalCategoryId,
    String? schoolCategoryId,
    String? photoUrl,
  }) async {
    try {
      final docRef = await _membersCollection.add({
        'firstName': firstName,
        'lastName': lastName,
        'school': school,
        'generalCategoryId': generalCategoryId,
        'schoolCategoryId': schoolCategoryId,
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
    String? generalCategoryId,
    String? schoolCategoryId,
    String? photoUrl,
    bool? manualInactiveOverride,
  }) async {
    try {
      await _membersCollection.doc(memberId).update({
        'firstName': firstName,
        'lastName': lastName,
        'school': school,
        'generalCategoryId': generalCategoryId,
        'schoolCategoryId': schoolCategoryId,
        'photoUrl': photoUrl,
        'manualInactiveOverride': manualInactiveOverride,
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

  /// Updates only the categories of a member.
  Future<void> updateMemberCategories({
    required String memberId,
    String? generalCategoryId,
    String? schoolCategoryId,
  }) async {
    try {
      await _membersCollection.doc(memberId).update({
        'generalCategoryId': generalCategoryId,
        'schoolCategoryId': schoolCategoryId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to update member categories: $e');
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
  /// Checks both generalCategoryId and schoolCategoryId.
  Future<int> getMemberCountByCategory(String categoryId) async {
    try {
      // Count members with this as their general category
      final generalSnapshot = await _membersCollection
          .where('generalCategoryId', isEqualTo: categoryId)
          .count()
          .get();

      // Count members with this as their school category
      final schoolSnapshot = await _membersCollection
          .where('schoolCategoryId', isEqualTo: categoryId)
          .count()
          .get();

      return (generalSnapshot.count ?? 0) + (schoolSnapshot.count ?? 0);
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

/// Provider for streaming active members (not long-term inactive).
/// Used for attendance taking where we want to show only active youth.
final activeMembersProvider = StreamProvider<List<Member>>((ref) {
  return ref.watch(memberRepositoryProvider).streamMembers().map((members) {
    return members.where((m) => !m.isLongTermInactive).toList();
  });
});

/// Provider for the current search query.
final memberSearchQueryProvider = StateProvider<String>((ref) {
  return '';
});

/// Provider for current sort option (default: firstName ascending).
final memberSortOptionProvider = StateProvider<MemberSortOption>((ref) {
  return const MemberSortOption(
    field: MemberSortField.firstName,
    direction: SortDirection.ascending,
  );
});

/// Provider for current filter options.
final memberFilterOptionProvider = StateProvider<MemberFilterOption>((ref) {
  return const MemberFilterOption();
});

/// Helper function to sort members.
List<Member> _sortMembers(List<Member> members, MemberSortOption sortOption) {
  final sorted = List<Member>.from(members);

  sorted.sort((a, b) {
    int comparison;
    switch (sortOption.field) {
      case MemberSortField.firstName:
        comparison = a.firstName.toLowerCase().compareTo(
          b.firstName.toLowerCase(),
        );
        break;
      case MemberSortField.lastName:
        comparison = a.lastName.toLowerCase().compareTo(
          b.lastName.toLowerCase(),
        );
        break;
      case MemberSortField.school:
        final aSchool = a.school?.toLowerCase() ?? '';
        final bSchool = b.school?.toLowerCase() ?? '';
        comparison = aSchool.compareTo(bSchool);
        break;
      case MemberSortField.createdAt:
        comparison = a.createdAt.compareTo(b.createdAt);
        break;
      case MemberSortField.lastAttended:
        final aDate = a.lastAttended ?? DateTime(1970);
        final bDate = b.lastAttended ?? DateTime(1970);
        comparison = aDate.compareTo(bDate);
        break;
    }

    return sortOption.direction == SortDirection.ascending
        ? comparison
        : -comparison;
  });

  return sorted;
}

/// Helper function to filter members.
List<Member> _filterMembers(
  List<Member> members,
  MemberFilterOption filterOption,
) {
  return members.where((member) {
    // Filter by general category
    if (filterOption.generalCategoryId != null &&
        member.generalCategoryId != filterOption.generalCategoryId) {
      return false;
    }

    // Filter by school category
    if (filterOption.schoolCategoryId != null &&
        member.schoolCategoryId != filterOption.schoolCategoryId) {
      return false;
    }

    // Filter by inactive status
    if (filterOption.showInactiveOnly == true && !member.isLongTermInactive) {
      return false;
    }

    return true;
  }).toList();
}

/// Provider for streaming members with search, sort, and filter.
final filteredMembersProvider = StreamProvider<List<Member>>((ref) {
  final query = ref.watch(memberSearchQueryProvider);
  final sortOption = ref.watch(memberSortOptionProvider);
  final filterOption = ref.watch(memberFilterOptionProvider);

  return ref.watch(memberRepositoryProvider).streamMembersWithSearch(query).map(
    (members) {
      // Apply filters first
      var result = _filterMembers(members, filterOption);
      // Then apply sorting
      result = _sortMembers(result, sortOption);
      return result;
    },
  );
});

/// Provider for streaming a single member.
final memberDetailProvider = StreamProvider.family<Member?, String>((
  ref,
  memberId,
) {
  return ref.watch(memberRepositoryProvider).streamMember(memberId);
});
