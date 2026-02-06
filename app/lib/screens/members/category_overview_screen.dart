import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../models/member.dart';
import '../../providers/category_board_providers.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/member_repository.dart';

/// Kanban-style board view for visualizing members by category.
///
/// Layout Strategy:
/// - Phone (width < 600): TabController with 5 swipeable tabs (A-E) + Uncategorized
/// - Tablet (width >= 600): Horizontal Row with 5 columns
///
/// Features:
/// - Toggle between General and School category views
/// - School prefix filter in School mode
/// - Category description displayed in column headers
/// - Cross-category tags (shows the other category beside member names)
/// - Uncategorized members section
/// - Compact member cards with photo and name
/// - Red text for long-term inactive members
class CategoryOverviewScreen extends ConsumerStatefulWidget {
  const CategoryOverviewScreen({super.key});

  @override
  ConsumerState<CategoryOverviewScreen> createState() =>
      _CategoryOverviewScreenState();
}

class _CategoryOverviewScreenState extends ConsumerState<CategoryOverviewScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _showUncategorized = false;

  @override
  void initState() {
    super.initState();
    // 5 category tabs + 1 for uncategorized
    _tabController = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width >= 600;
    final columnsAsync = ref.watch(membersGroupedByCategoryProvider);
    final viewMode = ref.watch(boardViewModeProvider);
    final selectedPrefix = ref.watch(categoryBoardFilterProvider);
    final prefixesAsync = ref.watch(uniquePrefixesProvider);
    final visibleCount = ref.watch(visibleMemberCountProvider);
    final uncategorizedCount = ref.watch(uncategorizedMemberCountProvider);
    final totalCount = ref.watch(totalMemberCountProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: const Text('Category Board'),
        // Only show controls in AppBar on tablet
        actions: isTablet
            ? [
                _buildViewModeToggle(viewMode),
                const SizedBox(width: 8),
                if (viewMode == BoardViewMode.school)
                  _buildSchoolFilterDropdown(prefixesAsync, selectedPrefix),
                const SizedBox(width: AppTheme.spacingSmall),
              ]
            : null,
      ),
      body: Column(
        children: [
          // Controls bar for phone (below AppBar)
          if (!isTablet)
            _buildPhoneControlsBar(
              viewMode,
              prefixesAsync,
              selectedPrefix,
              visibleCount,
              totalCount,
            ),
          // Uncategorized alert banner
          if (uncategorizedCount > 0)
            _buildUncategorizedBanner(uncategorizedCount),
          // Main content
          Expanded(
            child: columnsAsync.when(
              data: (columns) {
                if (_showUncategorized) {
                  return _buildUncategorizedView();
                }
                if (isTablet) {
                  return _buildTabletLayout(
                    columns,
                    viewMode,
                    selectedPrefix,
                    categoriesAsync,
                  );
                } else {
                  return _buildPhoneLayout(
                    columns,
                    viewMode,
                    selectedPrefix,
                    categoriesAsync,
                  );
                }
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) =>
                  Center(child: Text('Error loading data: $error')),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the controls bar for phone layout (below AppBar).
  Widget _buildPhoneControlsBar(
    BoardViewMode viewMode,
    AsyncValue<List<String>> prefixesAsync,
    String? selectedPrefix,
    int visibleCount,
    int totalCount,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // View mode toggle and member count
          Row(
            children: [
              // View Mode Toggle
              Expanded(child: _buildViewModeToggle(viewMode)),
              const SizedBox(width: 12),
              // Member count
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$visibleCount / $totalCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          // School filter (only in school mode)
          if (viewMode == BoardViewMode.school) ...[
            const SizedBox(height: 8),
            _buildSchoolFilterRow(prefixesAsync, selectedPrefix),
          ],
        ],
      ),
    );
  }

  /// Builds the school filter as a row of chips for phone.
  Widget _buildSchoolFilterRow(
    AsyncValue<List<String>> prefixesAsync,
    String? selectedPrefix,
  ) {
    return prefixesAsync.when(
      data: (prefixes) {
        return SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              // "All" chip
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: const Text('All Schools'),
                  selected: selectedPrefix == null,
                  onSelected: (_) {
                    ref.read(categoryBoardFilterProvider.notifier).state = null;
                  },
                  labelStyle: TextStyle(
                    fontSize: 12,
                    color: selectedPrefix == null
                        ? Colors.white
                        : AppTheme.primaryColor,
                  ),
                  backgroundColor: Colors.white,
                  selectedColor: AppTheme.primaryColor.withValues(alpha: 0.8),
                  side: BorderSide(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              // School prefix chips
              ...prefixes.map(
                (prefix) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(prefix),
                    selected: selectedPrefix == prefix,
                    onSelected: (_) {
                      ref.read(categoryBoardFilterProvider.notifier).state =
                          prefix;
                    },
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: selectedPrefix == prefix
                          ? Colors.white
                          : _getPrefixColor(prefix),
                    ),
                    backgroundColor: Colors.white,
                    selectedColor: _getPrefixColor(prefix),
                    side: BorderSide(
                      color: selectedPrefix == prefix
                          ? Colors.transparent
                          : _getPrefixColor(prefix).withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox(
        height: 32,
        child: Center(
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  /// Returns a consistent color for a given prefix string.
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

  /// Builds the view mode toggle button.
  Widget _buildViewModeToggle(BoardViewMode viewMode) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModeButton(
            icon: Icons.public,
            label: 'General',
            isSelected: viewMode == BoardViewMode.general,
            onTap: () {
              ref.read(boardViewModeProvider.notifier).state =
                  BoardViewMode.general;
            },
          ),
          _buildModeButton(
            icon: Icons.school,
            label: 'School',
            isSelected: viewMode == BoardViewMode.school,
            onTap: () {
              ref.read(boardViewModeProvider.notifier).state =
                  BoardViewMode.school;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildModeButton({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the uncategorized banner.
  Widget _buildUncategorizedBanner(int count) {
    return GestureDetector(
      onTap: () => setState(() => _showUncategorized = !_showUncategorized),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: _showUncategorized
              ? Colors.orange.shade100
              : Colors.orange.shade50,
          border: Border(bottom: BorderSide(color: Colors.orange.shade200)),
        ),
        child: Row(
          children: [
            Icon(
              _showUncategorized
                  ? Icons.grid_view
                  : Icons.warning_amber_rounded,
              color: Colors.orange.shade700,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _showUncategorized
                    ? 'Viewing $count uncategorized members'
                    : '$count members without any category assigned',
                style: TextStyle(
                  color: Colors.orange.shade800,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              _showUncategorized ? 'Show Board' : 'View List',
              style: TextStyle(
                color: Colors.orange.shade700,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            Icon(
              _showUncategorized ? Icons.grid_view : Icons.arrow_forward_ios,
              color: Colors.orange.shade700,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the school prefix filter dropdown for the AppBar.
  Widget _buildSchoolFilterDropdown(
    AsyncValue<List<String>> prefixesAsync,
    String? selectedPrefix,
  ) {
    return prefixesAsync.when(
      data: (prefixes) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: selectedPrefix,
              hint: const Text(
                'All Schools',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              dropdownColor: AppTheme.primaryColor,
              iconEnabledColor: Colors.white,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Schools'),
                ),
                ...prefixes.map(
                  (prefix) => DropdownMenuItem<String?>(
                    value: prefix,
                    child: Text(prefix),
                  ),
                ),
              ],
              onChanged: (value) {
                ref.read(categoryBoardFilterProvider.notifier).state = value;
              },
            ),
          ),
        );
      },
      loading: () => const SizedBox(
        width: 100,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          ),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  /// Builds the uncategorized members view.
  Widget _buildUncategorizedView() {
    final uncategorizedAsync = ref.watch(uncategorizedMembersProvider);

    return uncategorizedAsync.when(
      data: (members) {
        if (members.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.check_circle,
                  size: 64,
                  color: Colors.green.shade400,
                ),
                const SizedBox(height: 16),
                const Text(
                  'All members have at least one category!',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.spacingMedium),
          itemCount: members.length,
          itemBuilder: (context, index) {
            final member = members[index];
            return _UncategorizedMemberCard(
              member: member,
              onTap: () => _navigateToMemberProfile(member),
              onAssignCategory: () => _showAssignCategoryDialog(member),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }

  /// Builds the phone layout with swipeable tabs.
  Widget _buildPhoneLayout(
    List<CategoryColumn> columns,
    BoardViewMode viewMode,
    String? selectedPrefix,
    AsyncValue<List<Category>> categoriesAsync,
  ) {
    final categories = categoriesAsync.value ?? [];
    final categoryMap = {for (var c in categories) c.id: c};

    return Column(
      children: [
        // Tab Bar
        Container(
          color: AppTheme.primaryColor,
          child: TabBar(
            controller: _tabController,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white60,
            isScrollable: true,
            tabs: [
              ...columns.map((col) {
                return Tab(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        col.value,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${col.memberCount}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                );
              }),
              // Uncategorized tab
              Tab(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.help_outline, size: 18),
                    Consumer(
                      builder: (context, ref, _) {
                        final count = ref.watch(
                          uncategorizedMemberCountProvider,
                        );
                        return Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 12,
                            color: count > 0 ? Colors.orange.shade200 : null,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Category description bar (for selected tab)
        _buildCategoryDescriptionBar(columns, categoriesAsync),
        // Tab Views
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              ...columns.map((column) {
                return _buildColumnContent(column, viewMode, categoryMap);
              }),
              // Uncategorized tab content
              _buildUncategorizedView(),
            ],
          ),
        ),
      ],
    );
  }

  /// Builds the category description bar for phone layout.
  Widget _buildCategoryDescriptionBar(
    List<CategoryColumn> columns,
    AsyncValue<List<Category>> categoriesAsync,
  ) {
    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        final index = _tabController.index;
        if (index >= columns.length) {
          // Uncategorized tab
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.grey.shade100,
            child: const Text(
              'Members without any category assigned',
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
              textAlign: TextAlign.center,
            ),
          );
        }

        final column = columns[index];
        final description = column.category?.description ?? '';

        if (description.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: _getCategoryColor(column.value).withValues(alpha: 0.1),
          child: Text(
            description,
            style: TextStyle(
              fontSize: 12,
              color: _getCategoryColor(column.value),
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }

  /// Builds the tablet layout with horizontal columns.
  Widget _buildTabletLayout(
    List<CategoryColumn> columns,
    BoardViewMode viewMode,
    String? selectedPrefix,
    AsyncValue<List<Category>> categoriesAsync,
  ) {
    final categories = categoriesAsync.value ?? [];
    final categoryMap = {for (var c in categories) c.id: c};
    final screenWidth = MediaQuery.of(context).size.width;
    // Calculate column width: minimum 200px, or equal split if there's enough space
    final columnWidth = (screenWidth / columns.length) < 200 ? 200.0 : null;
    final prefixesAsync = ref.watch(uniquePrefixesProvider);

    return Column(
      children: [
        // Controls bar for tablet (in landscape, AppBar controls may be hidden)
        _buildTabletControlsBar(viewMode, prefixesAsync, selectedPrefix),
        // Columns
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.spacingSmall,
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: columns.map((column) {
                  return Container(
                    width: columnWidth ?? (screenWidth - 32) / columns.length,
                    margin: const EdgeInsets.all(AppTheme.spacingSmall),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      children: [
                        // Column Header with description
                        _buildColumnHeader(column),
                        // Column Content
                        Expanded(
                          child: _buildColumnContent(
                            column,
                            viewMode,
                            categoryMap,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Builds the controls bar for tablet layout.
  Widget _buildTabletControlsBar(
    BoardViewMode viewMode,
    AsyncValue<List<String>> prefixesAsync,
    String? selectedPrefix,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // View Mode Toggle
          _buildViewModeToggle(viewMode),
          const SizedBox(width: 16),
          // School filter (only in school mode)
          if (viewMode == BoardViewMode.school)
            Expanded(
              child: _buildSchoolFilterRow(prefixesAsync, selectedPrefix),
            ),
          if (viewMode != BoardViewMode.school) const Spacer(),
          // Member counts
          Consumer(
            builder: (context, ref, _) {
              final visibleCount = ref.watch(visibleMemberCountProvider);
              final totalCount = ref.watch(totalMemberCountProvider);
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$visibleCount / $totalCount members',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Builds the column header with category name and description.
  Widget _buildColumnHeader(CategoryColumn column) {
    final description = column.category?.description ?? '';

    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingSmall),
      decoration: BoxDecoration(
        color: _getCategoryColor(column.value),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                column.value,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${column.memberCount}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
          if (description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                description,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  /// Builds the scrollable content for a single column.
  Widget _buildColumnContent(
    CategoryColumn column,
    BoardViewMode viewMode,
    Map<String, Category> categoryMap,
  ) {
    if (column.members.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spacingLarge),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.people_outline, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: AppTheme.spacingSmall),
              Text(
                'No members',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppTheme.spacingSmall),
      itemCount: column.members.length,
      itemBuilder: (context, index) {
        final member = column.members[index];

        // Get the cross-category (the other category type)
        Category? crossCategory;
        if (viewMode == BoardViewMode.general &&
            member.schoolCategoryId != null) {
          crossCategory = categoryMap[member.schoolCategoryId];
        } else if (viewMode == BoardViewMode.school &&
            member.generalCategoryId != null) {
          crossCategory = categoryMap[member.generalCategoryId];
        }

        return _MemberCard(
          member: member,
          viewMode: viewMode,
          crossCategory: crossCategory,
          onTap: () => _navigateToMemberProfile(member),
          onToggleInactive: () => _toggleInactiveStatus(member),
        );
      },
    );
  }

  /// Returns a color for the category column header.
  Color _getCategoryColor(String value) {
    switch (value) {
      case 'A':
        return Colors.blue.shade700;
      case 'B':
        return Colors.green.shade700;
      case 'C':
        return Colors.orange.shade700;
      case 'D':
        return Colors.purple.shade700;
      case 'E':
        return Colors.teal.shade700;
      default:
        return Colors.grey.shade700;
    }
  }

  /// Navigates to the member profile screen.
  void _navigateToMemberProfile(Member member) {
    context.push('/members/${member.id}');
  }

  /// Shows dialog to assign category to uncategorized member.
  void _showAssignCategoryDialog(Member member) {
    // Navigate to member edit
    context.push('/members/${member.id}');
  }

  /// Toggles the manual inactive override for a member.
  Future<void> _toggleInactiveStatus(Member member) async {
    final repo = ref.read(memberRepositoryProvider);

    bool? newOverride;
    if (member.manualInactiveOverride == null) {
      newOverride = !member.isLongTermInactive;
    } else {
      newOverride = !member.manualInactiveOverride!;
      final calculated =
          member.lastAttended != null &&
          DateTime.now().difference(member.lastAttended!).inDays > 365;
      if (newOverride == calculated) {
        newOverride = null;
      }
    }

    try {
      await repo.updateMember(
        memberId: member.id,
        firstName: member.firstName,
        lastName: member.lastName,
        school: member.school,
        generalCategoryId: member.generalCategoryId,
        schoolCategoryId: member.schoolCategoryId,
        photoUrl: member.photoUrl,
        manualInactiveOverride: newOverride,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newOverride == true
                  ? 'Marked as inactive'
                  : newOverride == false
                  ? 'Marked as active'
                  : 'Reset to automatic',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

/// Returns a consistent color for a given prefix string.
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

/// Compact member card widget for the Kanban board.
class _MemberCard extends StatelessWidget {
  final Member member;
  final BoardViewMode viewMode;
  final Category? crossCategory;
  final VoidCallback onTap;
  final VoidCallback onToggleInactive;

  const _MemberCard({
    required this.member,
    required this.viewMode,
    required this.crossCategory,
    required this.onTap,
    required this.onToggleInactive,
  });

  @override
  Widget build(BuildContext context) {
    final isInactive = member.isLongTermInactive;
    final nameColor = isInactive ? const Color(0xFFE53935) : Colors.black87;

    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spacingSmall),
          child: Row(
            children: [
              // Avatar
              _buildAvatar(),
              const SizedBox(width: AppTheme.spacingSmall),
              // Name and cross-category tag
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Name with optional inactive indicator
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            member.fullName,
                            style: TextStyle(
                              color: nameColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isInactive)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: Color(0xFFE53935),
                            ),
                          ),
                      ],
                    ),
                    // Cross-category tag
                    if (crossCategory != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: _buildCrossCategoryChip(crossCategory!),
                      ),
                  ],
                ),
              ),
              // Popup menu
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert,
                  size: 18,
                  color: Colors.grey.shade600,
                ),
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    value: 'toggle_inactive',
                    child: Row(
                      children: [
                        Icon(
                          isInactive ? Icons.check_circle : Icons.cancel,
                          size: 18,
                          color: isInactive ? Colors.green : Colors.red,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isInactive ? 'Mark as Active' : 'Mark as Inactive',
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'view',
                    child: Row(
                      children: [
                        Icon(Icons.person, size: 18),
                        SizedBox(width: 8),
                        Text('View Profile'),
                      ],
                    ),
                  ),
                ],
                onSelected: (value) {
                  if (value == 'toggle_inactive') {
                    onToggleInactive();
                  } else if (value == 'view') {
                    onTap();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the cross-category chip.
  Widget _buildCrossCategoryChip(Category category) {
    final isSchool = category.prefix != null && category.prefix!.isNotEmpty;
    final color = isSchool ? _getPrefixColor(category.prefix!) : Colors.grey;
    final icon = isSchool ? Icons.school : Icons.public;
    final label = isSchool ? category.fullTag : category.value;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the member avatar.
  Widget _buildAvatar() {
    const size = 40.0;

    if (member.photoUrl != null && member.photoUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: size / 2,
        backgroundImage: NetworkImage(member.photoUrl!),
        onBackgroundImageError: (_, __) {},
      );
    }

    return CircleAvatar(
      radius: size / 2,
      backgroundColor: Colors.grey.shade300,
      child: Text(
        member.initials,
        style: const TextStyle(
          color: Colors.black54,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }
}

/// Card widget for uncategorized members.
class _UncategorizedMemberCard extends StatelessWidget {
  final Member member;
  final VoidCallback onTap;
  final VoidCallback onAssignCategory;

  const _UncategorizedMemberCard({
    required this.member,
    required this.onTap,
    required this.onAssignCategory,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.orange.shade100,
          backgroundImage: member.photoUrl != null
              ? NetworkImage(member.photoUrl!)
              : null,
          child: member.photoUrl == null
              ? Text(
                  member.initials,
                  style: TextStyle(
                    color: Colors.orange.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                )
              : null,
        ),
        title: Text(
          member.fullName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: member.school != null && member.school!.isNotEmpty
            ? Text(member.school!, style: const TextStyle(fontSize: 12))
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.tonal(
              onPressed: onAssignCategory,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('Assign', style: TextStyle(fontSize: 12)),
            ),
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: onTap),
          ],
        ),
      ),
    );
  }
}
