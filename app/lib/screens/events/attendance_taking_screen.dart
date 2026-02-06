import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/member.dart';
import '../../providers/category_board_providers.dart';
import '../../repositories/attendance_repository.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/event_repository.dart';
import '../../repositories/member_repository.dart';

/// Screen for taking attendance at an event.
///
/// Features:
/// - Header with event title and live present counter
/// - Search bar to filter members
/// - School prefix filter chips
/// - List of all active members with toggle switch
/// - Optimistic UI updates for smooth UX
class AttendanceTakingScreen extends ConsumerStatefulWidget {
  final String eventId;

  const AttendanceTakingScreen({super.key, required this.eventId});

  @override
  ConsumerState<AttendanceTakingScreen> createState() =>
      _AttendanceTakingScreenState();
}

class _AttendanceTakingScreenState
    extends ConsumerState<AttendanceTakingScreen> {
  final TextEditingController _searchController = TextEditingController();

  // Local optimistic state for attendance toggles
  final Map<String, bool> _optimisticState = {};
  final Set<String> _processingMembers = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eventAsync = ref.watch(eventByIdProvider(widget.eventId));
    final membersAsync = ref.watch(activeMembersProvider);
    final attendanceAsync = ref.watch(eventAttendanceProvider(widget.eventId));
    final prefixesAsync = ref.watch(uniquePrefixesProvider);
    final searchQuery = ref.watch(attendanceSearchProvider);
    final selectedPrefix = ref.watch(attendancePrefixFilterProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: eventAsync.when(
          data: (event) => event != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(fontSize: 18, color: Colors.white),
                    ),
                    Text(
                      DateFormat('EEE, MMM d • h:mm a').format(event.startTime),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                )
              : const Text('Take Attendance'),
          loading: () => const Text('Loading...'),
          error: (_, __) => const Text('Error'),
        ),
        actions: [
          // Live present counter
          attendanceAsync.when(
            data: (presentIds) => Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, size: 18, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    '${presentIds.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search and Filter Section
          Container(
            padding: const EdgeInsets.all(AppTheme.spacingMedium),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              children: [
                // Search Bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search members...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref
                                      .read(attendanceSearchProvider.notifier)
                                      .state =
                                  '';
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (value) {
                    ref.read(attendanceSearchProvider.notifier).state = value;
                  },
                ),
                const SizedBox(height: AppTheme.spacingSmall),

                // School Prefix Filter Chips
                prefixesAsync.when(
                  data: (prefixes) =>
                      _buildPrefixChips(prefixes, selectedPrefix),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ],
            ),
          ),

          // Members List
          Expanded(
            child: membersAsync.when(
              data: (allMembers) => attendanceAsync.when(
                data: (presentIds) {
                  // Filter members
                  var members = allMembers.where((m) {
                    // Search filter
                    if (searchQuery.isNotEmpty) {
                      final query = searchQuery.toLowerCase();
                      if (!m.firstName.toLowerCase().contains(query) &&
                          !m.lastName.toLowerCase().contains(query)) {
                        return false;
                      }
                    }
                    return true;
                  }).toList();

                  // Prefix filter - need to check school category
                  if (selectedPrefix != null) {
                    final categories = categoriesAsync.value ?? [];
                    members = members.where((m) {
                      if (m.schoolCategoryId == null) return false;
                      final category = categories.cast<Category?>().firstWhere(
                        (c) => c?.id == m.schoolCategoryId,
                        orElse: () => null,
                      );
                      return category?.prefix == selectedPrefix;
                    }).toList();
                  }

                  // Sort: Present first, then alphabetically
                  members.sort((a, b) {
                    final aPresent = _isPresent(a.id, presentIds);
                    final bPresent = _isPresent(b.id, presentIds);
                    if (aPresent != bPresent) {
                      return aPresent ? -1 : 1;
                    }
                    return a.lastName.compareTo(b.lastName);
                  });

                  if (members.isEmpty) {
                    return _buildEmptyState(searchQuery, selectedPrefix);
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppTheme.spacingSmall,
                    ),
                    itemCount: members.length,
                    itemBuilder: (context, index) {
                      final member = members[index];
                      final isPresent = _isPresent(member.id, presentIds);
                      final isProcessing = _processingMembers.contains(
                        member.id,
                      );

                      return _MemberAttendanceRow(
                        member: member,
                        isPresent: isPresent,
                        isProcessing: isProcessing,
                        onToggle: () => _toggleAttendance(member.id, isPresent),
                        categories: categoriesAsync.value ?? [],
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(child: Text('Error: $error')),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('Error: $error')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrefixChips(List<String> prefixes, String? selectedPrefix) {
    if (prefixes.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // "All" chip
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('All'),
              selected: selectedPrefix == null,
              onSelected: (_) {
                ref.read(attendancePrefixFilterProvider.notifier).state = null;
              },
              backgroundColor: Colors.white,
              selectedColor: AppTheme.primaryColor.withValues(alpha: 0.2),
              checkmarkColor: AppTheme.primaryColor,
              labelStyle: TextStyle(
                color: selectedPrefix == null
                    ? AppTheme.primaryColor
                    : Colors.grey.shade700,
                fontWeight: selectedPrefix == null
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ),
          // School prefix chips
          ...prefixes.map((prefix) {
            final color = _getPrefixColor(prefix);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Icon(Icons.school, size: 16, color: color),
                label: Text(prefix),
                selected: selectedPrefix == prefix,
                onSelected: (_) {
                  ref.read(attendancePrefixFilterProvider.notifier).state =
                      selectedPrefix == prefix ? null : prefix;
                },
                backgroundColor: Colors.white,
                selectedColor: color.withValues(alpha: 0.2),
                checkmarkColor: color,
                labelStyle: TextStyle(
                  color: selectedPrefix == prefix
                      ? color
                      : Colors.grey.shade700,
                  fontWeight: selectedPrefix == prefix
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String searchQuery, String? selectedPrefix) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: AppTheme.spacingMedium),
          Text(
            searchQuery.isNotEmpty || selectedPrefix != null
                ? 'No members match your filters'
                : 'No active members found',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          if (searchQuery.isNotEmpty || selectedPrefix != null) ...[
            const SizedBox(height: AppTheme.spacingSmall),
            TextButton(
              onPressed: () {
                _searchController.clear();
                ref.read(attendanceSearchProvider.notifier).state = '';
                ref.read(attendancePrefixFilterProvider.notifier).state = null;
              },
              child: const Text('Clear Filters'),
            ),
          ],
        ],
      ),
    );
  }

  /// Determines if a member is present, considering optimistic state.
  bool _isPresent(String memberId, Set<String> serverPresentIds) {
    // Check optimistic state first
    if (_optimisticState.containsKey(memberId)) {
      return _optimisticState[memberId]!;
    }
    return serverPresentIds.contains(memberId);
  }

  /// Toggles attendance with optimistic UI update.
  Future<void> _toggleAttendance(String memberId, bool currentlyPresent) async {
    final newState = !currentlyPresent;

    // Optimistic update
    setState(() {
      _optimisticState[memberId] = newState;
      _processingMembers.add(memberId);
    });

    try {
      final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final repo = ref.read(attendanceRepositoryProvider);

      if (newState) {
        await repo.markPresent(
          eventId: widget.eventId,
          memberId: memberId,
          markedBy: userId,
        );
      } else {
        await repo.markAbsent(eventId: widget.eventId, memberId: memberId);
      }

      // Success - clear optimistic state (server state will take over)
      if (mounted) {
        setState(() {
          _optimisticState.remove(memberId);
        });
      }
    } catch (e) {
      // Revert optimistic state on error
      if (mounted) {
        setState(() {
          _optimisticState.remove(memberId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update attendance: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _processingMembers.remove(memberId);
        });
      }
    }
  }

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
}

/// Row widget for a member in the attendance list.
class _MemberAttendanceRow extends StatelessWidget {
  final Member member;
  final bool isPresent;
  final bool isProcessing;
  final VoidCallback onToggle;
  final List<Category> categories;

  const _MemberAttendanceRow({
    required this.member,
    required this.isPresent,
    required this.isProcessing,
    required this.onToggle,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    // Get school category for display
    final schoolCategory = member.schoolCategoryId != null
        ? categories.cast<Category?>().firstWhere(
            (c) => c?.id == member.schoolCategoryId,
            orElse: () => null,
          )
        : null;

    return InkWell(
      onTap: onToggle,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingMedium,
          vertical: AppTheme.spacingSmall,
        ),
        decoration: BoxDecoration(
          color: isPresent ? Colors.green.withValues(alpha: 0.05) : null,
          border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
        ),
        child: Row(
          children: [
            // Avatar
            Stack(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: isPresent
                      ? Colors.green.shade100
                      : Colors.grey.shade200,
                  backgroundImage:
                      member.photoUrl != null && member.photoUrl!.isNotEmpty
                      ? NetworkImage(member.photoUrl!)
                      : null,
                  child: member.photoUrl == null || member.photoUrl!.isEmpty
                      ? Text(
                          member.initials,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isPresent
                                ? Colors.green.shade700
                                : Colors.grey.shade600,
                          ),
                        )
                      : null,
                ),
                // Present checkmark
                if (isPresent)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.check,
                        size: 10,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: AppTheme.spacingMedium),

            // Name and school tag
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.fullName,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isPresent ? Colors.green.shade800 : Colors.black87,
                    ),
                  ),
                  if (schoolCategory != null)
                    Row(
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _getPrefixColor(
                              schoolCategory.prefix ?? '',
                            ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            schoolCategory.fullTag,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: _getPrefixColor(
                                schoolCategory.prefix ?? '',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Toggle Switch
            if (isProcessing)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Switch(
                value: isPresent,
                onChanged: (_) => onToggle(),
                activeTrackColor: Colors.green.shade200,
                activeThumbColor: Colors.green,
              ),
          ],
        ),
      ),
    );
  }

  Color _getPrefixColor(String prefix) {
    if (prefix.isEmpty) return Colors.grey;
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
}
