import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/attendance.dart';
import '../../models/event.dart';
import '../../models/member.dart';
import '../../repositories/attendance_repository.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/event_repository.dart';
import '../../repositories/member_repository.dart';

/// Screen displaying the attendance report for a completed event.
///
/// Features:
/// - Statistics: Total Present vs Total Members
/// - List of members with calculated status (Present/Absent)
/// - Absent members highlighted in red if event is completed
/// - Filter tabs: All / Present / Absent
/// - Admin can edit attendance records
class EventReportScreen extends ConsumerStatefulWidget {
  final String eventId;

  const EventReportScreen({super.key, required this.eventId});

  @override
  ConsumerState<EventReportScreen> createState() => _EventReportScreenState();
}

class _EventReportScreenState extends ConsumerState<EventReportScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isEditMode = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eventAsync = ref.watch(eventByIdProvider(widget.eventId));
    final membersAsync = ref.watch(activeMembersProvider);
    final attendanceAsync = ref.watch(eventAttendanceProvider(widget.eventId));
    final categoriesAsync = ref.watch(categoriesProvider);
    final currentUserAsync = ref.watch(currentAppUserProvider);
    final isAdmin = currentUserAsync.value?.isAdmin ?? false;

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
              : const Text('Event Report'),
          loading: () => const Text('Loading...'),
          error: (_, __) => const Text('Error'),
        ),
        actions: [
          // Edit mode toggle for admins
          if (isAdmin)
            _isEditMode
                ? TextButton.icon(
                    onPressed: () => setState(() => _isEditMode = false),
                    icon: const Icon(Icons.check, color: Colors.white),
                    label: const Text(
                      'Done',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.edit_note),
                    tooltip: 'Edit Attendance',
                    onPressed: () => setState(() => _isEditMode = true),
                  ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(text: 'All'),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, size: 16),
                  const SizedBox(width: 4),
                  const Text('Present'),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cancel, size: 16),
                  const SizedBox(width: 4),
                  const Text('Absent'),
                ],
              ),
            ),
          ],
        ),
      ),
      body: eventAsync.when(
        data: (event) {
          if (event == null) {
            return const Center(child: Text('Event not found'));
          }

          return membersAsync.when(
            data: (allMembers) => attendanceAsync.when(
              data: (presentIds) {
                return Column(
                  children: [
                    // Edit mode banner
                    if (_isEditMode)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        color: Colors.orange.shade100,
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit,
                              size: 18,
                              color: Colors.orange.shade800,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Edit Mode: Tap members to toggle attendance',
                              style: TextStyle(
                                color: Colors.orange.shade800,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Statistics Card
                    _buildStatisticsCard(
                      event,
                      allMembers.length,
                      presentIds.length,
                    ),
                    // Members List
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildMembersList(
                            allMembers,
                            presentIds,
                            event,
                            filter: null,
                            categories: categoriesAsync.value ?? [],
                            isEditMode: _isEditMode,
                          ),
                          _buildMembersList(
                            allMembers,
                            presentIds,
                            event,
                            filter: AttendanceStatus.present,
                            categories: categoriesAsync.value ?? [],
                            isEditMode: _isEditMode,
                          ),
                          _buildMembersList(
                            allMembers,
                            presentIds,
                            event,
                            filter: AttendanceStatus.absent,
                            categories: categoriesAsync.value ?? [],
                            isEditMode: _isEditMode,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('Error: $error')),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(child: Text('Error: $error')),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Error: $error')),
      ),
    );
  }

  Widget _buildStatisticsCard(Event event, int totalMembers, int presentCount) {
    final absentCount = totalMembers - presentCount;
    final attendanceRate = totalMembers > 0
        ? (presentCount / totalMembers * 100).toStringAsFixed(1)
        : '0.0';

    return Container(
      margin: const EdgeInsets.all(AppTheme.spacingMedium),
      padding: const EdgeInsets.all(AppTheme.spacingMedium),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Event Status Badge
          if (event.isCompleted)
            Container(
              margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle,
                    size: 14,
                    color: Colors.green.shade700,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Event Completed',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade700,
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orange.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule, size: 14, color: Colors.orange.shade700),
                  const SizedBox(width: 4),
                  Text(
                    'Attendance Still Open',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange.shade700,
                    ),
                  ),
                ],
              ),
            ),

          // Statistics Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStatItem(
                icon: Icons.check_circle,
                color: Colors.green,
                value: '$presentCount',
                label: 'Present',
              ),
              Container(height: 40, width: 1, color: Colors.grey.shade300),
              _buildStatItem(
                icon: Icons.cancel,
                color: Colors.red,
                value: '$absentCount',
                label: event.isCompleted ? 'Absent' : 'Unmarked',
              ),
              Container(height: 40, width: 1, color: Colors.grey.shade300),
              _buildStatItem(
                icon: Icons.percent,
                color: Colors.blue,
                value: '$attendanceRate%',
                label: 'Rate',
              ),
            ],
          ),

          const SizedBox(height: AppTheme.spacingSmall),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: totalMembers > 0 ? presentCount / totalMembers : 0,
              minHeight: 8,
              backgroundColor: Colors.red.shade100,
              valueColor: AlwaysStoppedAnimation(Colors.green),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildMembersList(
    List<Member> allMembers,
    Set<String> presentIds,
    Event event, {
    required AttendanceStatus? filter,
    required List<Category> categories,
    bool isEditMode = false,
  }) {
    // Calculate status for each member and filter
    final members = allMembers.where((m) {
      final status = _getAttendanceStatus(m.id, presentIds, event);
      if (filter == null) return true;
      return status == filter;
    }).toList();

    // Sort: Present first, then by name
    members.sort((a, b) {
      final aPresent = presentIds.contains(a.id);
      final bPresent = presentIds.contains(b.id);
      if (aPresent != bPresent) return aPresent ? -1 : 1;
      return a.lastName.compareTo(b.lastName);
    });

    if (members.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              filter == AttendanceStatus.present
                  ? Icons.sentiment_dissatisfied
                  : filter == AttendanceStatus.absent
                  ? Icons.celebration
                  : Icons.people_outline,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: AppTheme.spacingMedium),
            Text(
              filter == AttendanceStatus.present
                  ? 'No one was marked present'
                  : filter == AttendanceStatus.absent
                  ? 'Everyone attended!'
                  : 'No members found',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppTheme.spacingSmall),
      itemCount: members.length,
      itemBuilder: (context, index) {
        final member = members[index];
        final status = _getAttendanceStatus(member.id, presentIds, event);
        final isPresent = presentIds.contains(member.id);

        return _MemberReportRow(
          member: member,
          status: status,
          categories: categories,
          isEditMode: isEditMode,
          onToggle: isEditMode
              ? () => _toggleAttendance(member.id, isPresent, event)
              : null,
        );
      },
    );
  }

  Future<void> _toggleAttendance(
    String memberId,
    bool isCurrentlyPresent,
    Event event,
  ) async {
    try {
      final attendanceRepo = ref.read(attendanceRepositoryProvider);
      final currentUser = ref.read(currentAppUserProvider).value;
      final markedBy = currentUser?.uid ?? 'unknown';

      if (isCurrentlyPresent) {
        await attendanceRepo.markAbsent(eventId: event.id, memberId: memberId);
      } else {
        await attendanceRepo.markPresent(
          eventId: event.id,
          memberId: memberId,
          markedBy: markedBy,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update attendance: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  AttendanceStatus _getAttendanceStatus(
    String memberId,
    Set<String> presentIds,
    Event event,
  ) {
    if (presentIds.contains(memberId)) {
      return AttendanceStatus.present;
    }
    return event.isCompleted
        ? AttendanceStatus.absent
        : AttendanceStatus.unmarked;
  }
}

/// Row widget for a member in the report list.
class _MemberReportRow extends StatelessWidget {
  final Member member;
  final AttendanceStatus status;
  final List<Category> categories;
  final bool isEditMode;
  final VoidCallback? onToggle;

  const _MemberReportRow({
    required this.member,
    required this.status,
    required this.categories,
    this.isEditMode = false,
    this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isPresent = status == AttendanceStatus.present;
    final isAbsent = status == AttendanceStatus.absent;

    // Get school category for display
    final schoolCategory = member.schoolCategoryId != null
        ? categories.cast<Category?>().firstWhere(
            (c) => c?.id == member.schoolCategoryId,
            orElse: () => null,
          )
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
      color: isEditMode
          ? (isPresent ? Colors.green.shade50 : Colors.red.shade50)
          : null,
      child: InkWell(
        onTap: isEditMode ? onToggle : null,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          leading: Stack(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: isPresent
                    ? Colors.green.shade100
                    : isAbsent
                    ? Colors.red.shade100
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
                              : isAbsent
                              ? Colors.red.shade700
                              : Colors.grey.shade600,
                        ),
                      )
                    : null,
              ),
              // Status indicator
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isPresent
                        ? Colors.green
                        : isAbsent
                        ? Colors.red
                        : Colors.orange,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    isPresent
                        ? Icons.check
                        : isAbsent
                        ? Icons.close
                        : Icons.schedule,
                    size: 10,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          title: Text(
            member.fullName,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: isAbsent ? Colors.red.shade700 : Colors.black87,
            ),
          ),
          subtitle: schoolCategory != null
              ? Row(
                  children: [
                    Container(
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
                          color: _getPrefixColor(schoolCategory.prefix ?? ''),
                        ),
                      ),
                    ),
                  ],
                )
              : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isEditMode)
                Icon(
                  isPresent ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: isPresent ? Colors.green : Colors.grey,
                  size: 24,
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPresent
                        ? Colors.green.shade100
                        : isAbsent
                        ? Colors.red.shade100
                        : Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isPresent
                        ? 'Present'
                        : isAbsent
                        ? 'Absent'
                        : 'Unmarked',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isPresent
                          ? Colors.green.shade700
                          : isAbsent
                          ? Colors.red.shade700
                          : Colors.orange.shade700,
                    ),
                  ),
                ),
            ],
          ),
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
