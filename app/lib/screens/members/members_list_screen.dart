import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/adaptive_modal.dart';
import '../../models/member.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/member_repository.dart';
import 'member_form_dialog.dart';

/// Members List Screen - displays searchable list of youth members.
///
/// Features:
/// - Search bar for filtering by name or school
/// - Sorting options (first name, last name, school, date)
/// - Filter by category and status
/// - List items show name, school, and category tag
/// - Tap to open member profile
/// - FAB to add new member
class MembersListScreen extends ConsumerStatefulWidget {
  const MembersListScreen({super.key});

  @override
  ConsumerState<MembersListScreen> createState() => _MembersListScreenState();
}

/// Extension to get display name for sort fields.
extension MemberSortFieldExtension on MemberSortField {
  String get displayName {
    switch (this) {
      case MemberSortField.firstName:
        return 'First Name';
      case MemberSortField.lastName:
        return 'Last Name';
      case MemberSortField.school:
        return 'School';
      case MemberSortField.createdAt:
        return 'Date Added';
      case MemberSortField.lastAttended:
        return 'Last Attended';
    }
  }

  IconData get icon {
    switch (this) {
      case MemberSortField.firstName:
      case MemberSortField.lastName:
        return Icons.sort_by_alpha;
      case MemberSortField.school:
        return Icons.school;
      case MemberSortField.createdAt:
      case MemberSortField.lastAttended:
        return Icons.calendar_today;
    }
  }
}

class _MembersListScreenState extends ConsumerState<MembersListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(filteredMembersProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final searchQuery = ref.watch(memberSearchQueryProvider);
    final sortOption = ref.watch(memberSortOptionProvider);
    final filterOption = ref.watch(memberFilterOptionProvider);

    return Scaffold(
      body: Column(
        children: [
          // Search Bar and Board Toggle
          Padding(
            padding: const EdgeInsets.all(AppTheme.spacingMedium),
            child: Row(
              children: [
                // Search Field
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by name or school...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                ref
                                        .read(
                                          memberSearchQueryProvider.notifier,
                                        )
                                        .state =
                                    '';
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusMedium,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                    ),
                    onChanged: (value) {
                      ref.read(memberSearchQueryProvider.notifier).state =
                          value;
                    },
                  ),
                ),
                const SizedBox(width: AppTheme.spacingSmall),
                // Kanban Board Toggle Button
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.view_kanban, color: Colors.white),
                    tooltip: 'Category Board View',
                    onPressed: () => context.push('/members/board'),
                  ),
                ),
              ],
            ),
          ),

          // Sorting and Filtering Bar
          _buildSortFilterBar(
            context,
            sortOption,
            filterOption,
            categoriesAsync,
          ),

          // Members List
          Expanded(
            child: membersAsync.when(
              data: (members) {
                if (members.isEmpty) {
                  return _buildEmptyState(context, searchQuery.isNotEmpty);
                }

                // Get categories map for lookup
                final categories = categoriesAsync.value ?? [];
                final categoryMap = {for (var c in categories) c.id: c};

                return _buildMembersList(context, members, categoryMap);
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text('Error loading members: $error'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(filteredMembersProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddMemberDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, bool hasSearch) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasSearch ? Icons.search_off : Icons.people_outline,
              size: 50,
              color: Colors.blue,
            ),
          ),
          const SizedBox(height: AppTheme.spacingLarge),
          Text(
            hasSearch ? 'No Members Found' : 'No Members Yet',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppTheme.spacingSmall),
          Text(
            hasSearch
                ? 'Try adjusting your search terms.'
                : 'Tap the button below to register your first member.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Builds the sorting and filtering bar below the search field.
  Widget _buildSortFilterBar(
    BuildContext context,
    MemberSortOption sortOption,
    MemberFilterOption filterOption,
    AsyncValue<List<Category>> categoriesAsync,
  ) {
    final categories = categoriesAsync.value ?? [];
    // Separate general and school categories
    final generalCategories = categories
        .where((c) => c.prefix == null || c.prefix!.isEmpty)
        .toList();
    final schoolCategories = categories
        .where((c) => c.prefix != null && c.prefix!.isNotEmpty)
        .toList();

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingMedium,
        vertical: AppTheme.spacingSmall,
      ),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isPhone = constraints.maxWidth < 600;

          if (isPhone) {
            // Phone layout: Sorting row, then filters row below
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Sorting controls
                Row(
                  children: [
                    _buildSortDropdown(context, sortOption),
                    const SizedBox(width: AppTheme.spacingSmall),
                    _buildSortDirectionToggle(context, sortOption),
                  ],
                ),
                const SizedBox(height: AppTheme.spacingSmall),
                // Row 2: Filter controls (wrap for flexibility)
                Wrap(
                  spacing: AppTheme.spacingSmall,
                  runSpacing: AppTheme.spacingSmall,
                  children: [
                    // General Category Filter
                    if (generalCategories.isNotEmpty)
                      _buildCategoryFilterButton(
                        context,
                        label: 'General',
                        icon: Icons.public,
                        categories: generalCategories,
                        selectedId: filterOption.generalCategoryId,
                        onSelected: (id) {
                          ref
                              .read(memberFilterOptionProvider.notifier)
                              .state = filterOption.copyWith(
                            generalCategoryId: id,
                            clearGeneralCategory: id == null,
                          );
                        },
                      ),
                    // School Category Filter
                    if (schoolCategories.isNotEmpty)
                      _buildCategoryFilterButton(
                        context,
                        label: 'School',
                        icon: Icons.school,
                        categories: schoolCategories,
                        selectedId: filterOption.schoolCategoryId,
                        onSelected: (id) {
                          ref
                              .read(memberFilterOptionProvider.notifier)
                              .state = filterOption.copyWith(
                            schoolCategoryId: id,
                            clearSchoolCategory: id == null,
                          );
                        },
                      ),
                    // Inactive Filter Toggle
                    _buildInactiveFilterChip(context, filterOption),
                  ],
                ),
                // Active filters display
                if (filterOption.hasActiveFilters)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTheme.spacingSmall),
                    child: _buildActiveFilters(
                      context,
                      filterOption,
                      categories,
                    ),
                  ),
              ],
            );
          } else {
            // Tablet/Desktop layout: Sorting left, Filters right
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Left: Sorting controls
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSortDropdown(context, sortOption),
                        const SizedBox(width: AppTheme.spacingSmall),
                        _buildSortDirectionToggle(context, sortOption),
                      ],
                    ),
                    const Spacer(),
                    // Right: Filter controls
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // General Category Filter
                        if (generalCategories.isNotEmpty) ...[
                          _buildCategoryFilterButton(
                            context,
                            label: 'General',
                            icon: Icons.public,
                            categories: generalCategories,
                            selectedId: filterOption.generalCategoryId,
                            onSelected: (id) {
                              ref
                                  .read(memberFilterOptionProvider.notifier)
                                  .state = filterOption.copyWith(
                                generalCategoryId: id,
                                clearGeneralCategory: id == null,
                              );
                            },
                          ),
                          const SizedBox(width: AppTheme.spacingSmall),
                        ],
                        // School Category Filter
                        if (schoolCategories.isNotEmpty) ...[
                          _buildCategoryFilterButton(
                            context,
                            label: 'School',
                            icon: Icons.school,
                            categories: schoolCategories,
                            selectedId: filterOption.schoolCategoryId,
                            onSelected: (id) {
                              ref
                                  .read(memberFilterOptionProvider.notifier)
                                  .state = filterOption.copyWith(
                                schoolCategoryId: id,
                                clearSchoolCategory: id == null,
                              );
                            },
                          ),
                          const SizedBox(width: AppTheme.spacingSmall),
                        ],
                        // Inactive Filter Toggle
                        _buildInactiveFilterChip(context, filterOption),
                      ],
                    ),
                  ],
                ),
                // Active filters display
                if (filterOption.hasActiveFilters)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTheme.spacingSmall),
                    child: _buildActiveFilters(
                      context,
                      filterOption,
                      categories,
                    ),
                  ),
              ],
            );
          }
        },
      ),
    );
  }

  /// Builds the inactive filter chip.
  Widget _buildInactiveFilterChip(
    BuildContext context,
    MemberFilterOption filterOption,
  ) {
    final isSelected = filterOption.showInactiveOnly == true;
    return InkWell(
      onTap: () {
        ref.read(memberFilterOptionProvider.notifier).state = filterOption
            .copyWith(
              showInactiveOnly: !isSelected ? true : null,
              clearInactiveFilter: isSelected,
            );
      },
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_off,
              size: 14,
              color: isSelected ? Colors.white : Colors.grey.shade600,
            ),
            const SizedBox(width: 4),
            Text(
              'Inactive',
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the sort field dropdown.
  Widget _buildSortDropdown(BuildContext context, MemberSortOption sortOption) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<MemberSortField>(
          value: sortOption.field,
          isDense: true,
          icon: const Icon(Icons.arrow_drop_down, size: 20),
          items: MemberSortField.values.map((field) {
            return DropdownMenuItem<MemberSortField>(
              value: field,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(field.icon, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Text(field.displayName, style: const TextStyle(fontSize: 14)),
                ],
              ),
            );
          }).toList(),
          onChanged: (field) {
            if (field != null) {
              ref.read(memberSortOptionProvider.notifier).state = sortOption
                  .copyWith(field: field);
            }
          },
        ),
      ),
    );
  }

  /// Builds the sort direction toggle button.
  Widget _buildSortDirectionToggle(
    BuildContext context,
    MemberSortOption sortOption,
  ) {
    final isAsc = sortOption.direction == SortDirection.ascending;
    return InkWell(
      onTap: () {
        ref.read(memberSortOptionProvider.notifier).state = sortOption.copyWith(
          direction: isAsc ? SortDirection.descending : SortDirection.ascending,
        );
      },
      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isAsc ? Icons.arrow_upward : Icons.arrow_downward,
              size: 16,
              color: AppTheme.primaryColor,
            ),
            const SizedBox(width: 4),
            Text(isAsc ? 'Asc' : 'Desc', style: const TextStyle(fontSize: 14)),
          ],
        ),
      ),
    );
  }

  /// Builds the filter chips (dropdown buttons for category filters).
  Widget _buildFilterChips(
    BuildContext context,
    MemberFilterOption filterOption,
    List<Category> generalCategories,
    List<Category> schoolCategories,
  ) {
    return Row(
      children: [
        // General Category Filter
        if (generalCategories.isNotEmpty) ...[
          _buildCategoryFilterButton(
            context,
            label: 'General',
            icon: Icons.public,
            categories: generalCategories,
            selectedId: filterOption.generalCategoryId,
            onSelected: (id) {
              ref.read(memberFilterOptionProvider.notifier).state = filterOption
                  .copyWith(
                    generalCategoryId: id,
                    clearGeneralCategory: id == null,
                  );
            },
          ),
          const SizedBox(width: AppTheme.spacingSmall),
        ],
        // School Category Filter
        if (schoolCategories.isNotEmpty) ...[
          _buildCategoryFilterButton(
            context,
            label: 'School',
            icon: Icons.school,
            categories: schoolCategories,
            selectedId: filterOption.schoolCategoryId,
            onSelected: (id) {
              ref.read(memberFilterOptionProvider.notifier).state = filterOption
                  .copyWith(
                    schoolCategoryId: id,
                    clearSchoolCategory: id == null,
                  );
            },
          ),
          const SizedBox(width: AppTheme.spacingSmall),
        ],
        // Inactive Filter Toggle
        _buildInactiveFilterChip(context, filterOption),
      ],
    );
  }

  /// Builds a category filter dropdown button with description preview.
  Widget _buildCategoryFilterButton(
    BuildContext context, {
    required String label,
    required IconData icon,
    required List<Category> categories,
    required String? selectedId,
    required ValueChanged<String?> onSelected,
  }) {
    // Find selected category for preview
    final selectedCategory = selectedId != null
        ? categories.where((c) => c.id == selectedId).firstOrNull
        : null;
    final previewText = selectedCategory != null
        ? (selectedCategory.prefix != null &&
                  selectedCategory.prefix!.isNotEmpty
              ? selectedCategory.fullTag
              : selectedCategory.value)
        : label;

    return PopupMenuButton<String?>(
      tooltip: 'Filter by $label Category',
      onSelected: onSelected,
      constraints: const BoxConstraints(maxWidth: 280),
      itemBuilder: (context) {
        return [
          PopupMenuItem<String?>(
            value: null,
            child: Row(
              children: [
                Icon(Icons.clear, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 8),
                const Text('All'),
              ],
            ),
          ),
          const PopupMenuDivider(),
          ...categories.map((category) {
            final isSelected = category.id == selectedId;
            final displayName =
                category.prefix != null && category.prefix!.isNotEmpty
                ? category.fullTag
                : category.value;
            return PopupMenuItem<String>(
              value: category.id,
              child: Row(
                children: [
                  if (isSelected)
                    const Icon(
                      Icons.check,
                      size: 16,
                      color: AppTheme.primaryColor,
                    )
                  else
                    const SizedBox(width: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          displayName,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (category.description.isNotEmpty)
                          Text(
                            category.description,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ];
      },
      child: Container(
        constraints: const BoxConstraints(maxWidth: 130),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selectedId != null
              ? AppTheme.primaryColor.withValues(alpha: 0.1)
              : Colors.white,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          border: Border.all(
            color: selectedId != null
                ? AppTheme.primaryColor.withValues(alpha: 0.5)
                : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selectedId != null
                  ? AppTheme.primaryColor
                  : Colors.grey.shade600,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                previewText,
                style: TextStyle(
                  fontSize: 12,
                  color: selectedId != null
                      ? AppTheme.primaryColor
                      : Colors.black87,
                  fontWeight: selectedId != null
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              size: 16,
              color: selectedId != null
                  ? AppTheme.primaryColor
                  : Colors.grey.shade600,
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the active filter chips that can be tapped to remove.
  Widget _buildActiveFilters(
    BuildContext context,
    MemberFilterOption filterOption,
    List<Category> categories,
  ) {
    final categoryMap = {for (var c in categories) c.id: c};

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        // General category active filter
        if (filterOption.generalCategoryId != null)
          _buildActiveFilterChip(
            context,
            label:
                categoryMap[filterOption.generalCategoryId]?.value ?? 'Unknown',
            icon: Icons.public,
            onRemove: () {
              ref.read(memberFilterOptionProvider.notifier).state = filterOption
                  .copyWith(clearGeneralCategory: true);
            },
          ),
        // School category active filter
        if (filterOption.schoolCategoryId != null)
          _buildActiveFilterChip(
            context,
            label:
                categoryMap[filterOption.schoolCategoryId]?.fullTag ??
                'Unknown',
            icon: Icons.school,
            onRemove: () {
              ref.read(memberFilterOptionProvider.notifier).state = filterOption
                  .copyWith(clearSchoolCategory: true);
            },
          ),
        // Inactive filter chip
        if (filterOption.showInactiveOnly == true)
          _buildActiveFilterChip(
            context,
            label: 'Inactive Only',
            icon: Icons.person_off,
            onRemove: () {
              ref.read(memberFilterOptionProvider.notifier).state = filterOption
                  .copyWith(clearInactiveFilter: true);
            },
          ),
        // Clear all button
        TextButton.icon(
          onPressed: () {
            ref.read(memberFilterOptionProvider.notifier).state = filterOption
                .clear();
          },
          icon: const Icon(Icons.clear_all, size: 16),
          label: const Text('Clear All', style: TextStyle(fontSize: 12)),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    );
  }

  /// Builds an individual active filter chip.
  Widget _buildActiveFilterChip(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback onRemove,
  }) {
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      avatar: Icon(icon, size: 14),
      deleteIcon: const Icon(Icons.close, size: 14),
      onDeleted: onRemove,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      labelPadding: const EdgeInsets.only(left: 4, right: 0),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _buildMembersList(
    BuildContext context,
    List<Member> members,
    Map<String, Category> categoryMap,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingMedium),
      itemCount: members.length,
      itemBuilder: (context, index) {
        final member = members[index];
        // Get both categories (general and school)
        final generalCategory = member.generalCategoryId != null
            ? categoryMap[member.generalCategoryId]
            : null;
        final schoolCategory = member.schoolCategoryId != null
            ? categoryMap[member.schoolCategoryId]
            : null;
        final hasAnyCategory =
            generalCategory != null || schoolCategory != null;

        return Card(
          margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
          child: ListTile(
            leading: _buildMemberAvatar(member),
            title: Text(
              member.fullName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (member.school != null && member.school!.isNotEmpty)
                  Text(
                    member.school!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const SizedBox(height: 4),
                if (hasAnyCategory)
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      if (generalCategory != null)
                        _buildCategoryChip(generalCategory, isSchool: false),
                      if (schoolCategory != null)
                        _buildCategoryChip(schoolCategory, isSchool: true),
                    ],
                  )
                else
                  Text(
                    'No category',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openMemberProfile(context, member),
          ),
        );
      },
    );
  }

  /// Returns a consistent color for a given prefix string using hash-based generation.
  Color _getPrefixColor(String prefix) {
    final hash = prefix.hashCode;
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.indigo,
      Colors.pink,
      Colors.cyan,
      Colors.deepOrange,
      Colors.lightBlue,
    ];
    return colors[hash.abs() % colors.length];
  }

  Widget _buildCategoryChip(Category category, {required bool isSchool}) {
    final color =
        isSchool && category.prefix != null && category.prefix!.isNotEmpty
        ? _getPrefixColor(category.prefix!)
        : Colors.grey;
    final icon = isSchool ? Icons.school : Icons.public;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            isSchool ? category.fullTag : category.value,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberAvatar(Member member) {
    if (member.photoUrl != null && member.photoUrl!.isNotEmpty) {
      return CircleAvatar(
        backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
        backgroundImage: NetworkImage(member.photoUrl!),
        onBackgroundImageError: (exception, stackTrace) {
          // Will fall back to child if image fails
        },
        child: Text(
          member.initials,
          style: const TextStyle(
            color: AppTheme.primaryColor,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return CircleAvatar(
      backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
      child: Text(
        member.initials,
        style: const TextStyle(
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showAddMemberDialog(BuildContext context) {
    showAdaptiveFormDialog(context: context, child: const MemberFormDialog());
  }

  void _openMemberProfile(BuildContext context, Member member) {
    context.push('/members/${member.id}');
  }
}
