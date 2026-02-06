import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../models/member.dart';
import '../repositories/category_repository.dart';
import '../repositories/member_repository.dart';

/// The 5 fixed category values for the Kanban board columns.
const List<String> kBoardCategoryValues = ['A', 'B', 'C', 'D', 'E'];

/// Enum for board view mode - whether viewing by general or school categories
enum BoardViewMode { general, school }

/// State provider for the board view mode.
/// - general: View by general categories (global roles)
/// - school: View by school categories (fellowship-specific)
final boardViewModeProvider = StateProvider<BoardViewMode>((ref) {
  return BoardViewMode.school; // Default to school view
});

/// State provider for the selected school prefix filter.
/// Only applies when boardViewMode is 'school'.
///
/// null = 'All Schools' (no filter)
/// 'CHMSU-A' = Filter to show only members in categories with that prefix
final categoryBoardFilterProvider = StateProvider<String?>((ref) {
  return null; // Default to 'All Schools'
});

/// Provider that extracts unique prefixes from all categories.
///
/// Used to populate the school filter dropdown.
/// Returns a list of unique, non-null prefixes sorted alphabetically.
final uniquePrefixesProvider = Provider<AsyncValue<List<String>>>((ref) {
  final categoriesAsync = ref.watch(categoriesProvider);

  return categoriesAsync.when(
    data: (categories) {
      final prefixes =
          categories
              .map((c) => c.prefix)
              .where((p) => p != null && p.isNotEmpty)
              .cast<String>()
              .toSet()
              .toList()
            ..sort();
      return AsyncValue.data(prefixes);
    },
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});

/// Data class representing a category column with its members.
class CategoryColumn {
  /// The category value (A, B, C, D, or E)
  final String value;

  /// The full Category object if it exists, null otherwise
  final Category? category;

  /// Members belonging to this category column
  final List<Member> members;

  const CategoryColumn({
    required this.value,
    this.category,
    required this.members,
  });

  /// Returns true if this column has any members
  bool get hasMenbers => members.isNotEmpty;

  /// Returns the count of members in this column
  int get memberCount => members.length;
}

/// Provider that groups members into the 5 category columns (A-E).
///
/// Applies the board view mode and school prefix filter.
/// Each column contains:
/// - The category value (A, B, C, D, E)
/// - The matching Category object (if exists for the selected mode/prefix)
/// - Members that match the category based on the view mode
///
/// BOARD VIEW MODES:
/// - General mode: Uses member's generalCategoryId
/// - School mode with prefix filter: Uses member's schoolCategoryId filtered by prefix
/// - School mode without filter: Uses member's schoolCategoryId
final membersGroupedByCategoryProvider =
    Provider<AsyncValue<List<CategoryColumn>>>((ref) {
      final membersAsync = ref.watch(membersProvider);
      final categoriesAsync = ref.watch(categoriesProvider);
      final viewMode = ref.watch(boardViewModeProvider);
      final selectedPrefix = ref.watch(categoryBoardFilterProvider);

      // Wait for both streams to have data
      if (membersAsync.isLoading || categoriesAsync.isLoading) {
        return const AsyncValue.loading();
      }

      if (membersAsync.hasError) {
        return AsyncValue.error(
          membersAsync.error!,
          membersAsync.stackTrace ?? StackTrace.current,
        );
      }

      if (categoriesAsync.hasError) {
        return AsyncValue.error(
          categoriesAsync.error!,
          categoriesAsync.stackTrace ?? StackTrace.current,
        );
      }

      final allMembers = membersAsync.value ?? [];
      final allCategories = categoriesAsync.value ?? [];

      // Build a map of categoryId -> Category for quick lookup
      final categoryMap = {for (var c in allCategories) c.id: c};

      // Build the 5 columns
      final columns = kBoardCategoryValues.map((value) {
        Category? matchingCategory;
        List<Member> columnMembers;

        if (viewMode == BoardViewMode.general) {
          // GENERAL MODE: Find general category with this value
          matchingCategory = allCategories.cast<Category?>().firstWhere(
            (c) => c!.value == value && (c.prefix == null || c.prefix!.isEmpty),
            orElse: () => null,
          );

          // Filter members by their generalCategoryId
          columnMembers = allMembers.where((member) {
            if (member.generalCategoryId == null) return false;
            final generalCategory = categoryMap[member.generalCategoryId];
            if (generalCategory == null) return false;
            return generalCategory.value == value;
          }).toList();
        } else {
          // SCHOOL MODE: Filter by school categories
          if (selectedPrefix != null) {
            // Find the category that matches both value and prefix
            matchingCategory = allCategories.cast<Category?>().firstWhere(
              (c) => c!.value == value && c.prefix == selectedPrefix,
              orElse: () => null,
            );

            // Filter members by their schoolCategoryId with prefix match
            columnMembers = allMembers.where((member) {
              if (member.schoolCategoryId == null) return false;
              final schoolCategory = categoryMap[member.schoolCategoryId];
              if (schoolCategory == null) return false;
              return schoolCategory.value == value &&
                  schoolCategory.prefix == selectedPrefix;
            }).toList();
          } else {
            // No prefix filter - show all school categories with this value
            matchingCategory = allCategories.cast<Category?>().firstWhere(
              (c) =>
                  c!.value == value && c.prefix != null && c.prefix!.isNotEmpty,
              orElse: () => null,
            );

            // Filter members who have any school category with this value
            columnMembers = allMembers.where((member) {
              if (member.schoolCategoryId == null) return false;
              final schoolCategory = categoryMap[member.schoolCategoryId];
              if (schoolCategory == null) return false;
              return schoolCategory.value == value;
            }).toList();
          }
        }

        // Sort by last name
        columnMembers.sort((a, b) => a.lastName.compareTo(b.lastName));

        return CategoryColumn(
          value: value,
          category: matchingCategory,
          members: columnMembers,
        );
      }).toList();

      return AsyncValue.data(columns);
    });

/// Provider for the total member count across all visible columns.
final visibleMemberCountProvider = Provider<int>((ref) {
  final columnsAsync = ref.watch(membersGroupedByCategoryProvider);
  return columnsAsync.when(
    data: (columns) => columns.fold(0, (sum, col) => sum + col.memberCount),
    loading: () => 0,
    error: (_, __) => 0,
  );
});

/// Provider for members without ANY categories assigned.
/// These are members who have neither generalCategoryId nor schoolCategoryId.
final uncategorizedMembersProvider = Provider<AsyncValue<List<Member>>>((ref) {
  final membersAsync = ref.watch(membersProvider);

  return membersAsync.when(
    data: (members) {
      final uncategorized =
          members
              .where(
                (m) =>
                    m.generalCategoryId == null && m.schoolCategoryId == null,
              )
              .toList()
            ..sort((a, b) => a.lastName.compareTo(b.lastName));
      return AsyncValue.data(uncategorized);
    },
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
  );
});

/// Provider for the count of uncategorized members.
final uncategorizedMemberCountProvider = Provider<int>((ref) {
  final uncategorizedAsync = ref.watch(uncategorizedMembersProvider);
  return uncategorizedAsync.when(
    data: (members) => members.length,
    loading: () => 0,
    error: (_, __) => 0,
  );
});

/// Provider for total member count.
final totalMemberCountProvider = Provider<int>((ref) {
  final membersAsync = ref.watch(membersProvider);
  return membersAsync.when(
    data: (members) => members.length,
    loading: () => 0,
    error: (_, __) => 0,
  );
});

// --- ATTENDANCE SCREEN PROVIDERS ---

/// Provider for search query in attendance screen.
final attendanceSearchProvider = StateProvider.autoDispose<String>((ref) => '');

/// Provider for selected prefix filter in attendance screen.
final attendancePrefixFilterProvider = StateProvider.autoDispose<String?>(
  (ref) => null,
);
