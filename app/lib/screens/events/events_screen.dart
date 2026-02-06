import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/adaptive_modal.dart';
import '../../models/event.dart';
import '../../repositories/attendance_repository.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/event_repository.dart';
import 'event_form_dialog.dart';

/// Events screen - displays list of events with tabs.
///
/// This is embedded in MainScaffold and provides:
/// - Tab view: Upcoming / History
/// - Upcoming: Events with endTime in the future
/// - History: Events with endTime in the past
/// - FAB to create new events
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Tab Bar
        Container(
          color: AppTheme.primaryColor,
          child: TabBar(
            controller: _tabController,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(icon: Icon(Icons.upcoming, size: 20), text: 'Upcoming'),
              Tab(icon: Icon(Icons.history, size: 20), text: 'History'),
            ],
          ),
        ),
        // Tab Views
        Expanded(
          child: Stack(
            children: [
              TabBarView(
                controller: _tabController,
                children: [_buildUpcomingTab(), _buildHistoryTab()],
              ),
              // FAB
              Positioned(
                right: 16,
                bottom: 16,
                child: FloatingActionButton(
                  onPressed: _showCreateEventDialog,
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  child: const Icon(Icons.add),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUpcomingTab() {
    final eventsAsync = ref.watch(upcomingEventsProvider);

    return eventsAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return _buildEmptyState(
            icon: Icons.event_available,
            title: 'No Upcoming Events',
            subtitle: 'Tap the button below to create a new event',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.spacingMedium),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            return _EventCard(
              event: event,
              isUpcoming: true,
              onTakeAttendance: () => _navigateToAttendance(event),
              onEdit: () => _showEditEventDialog(event),
              onDelete: () => _confirmDeleteEvent(event),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }

  Widget _buildHistoryTab() {
    final eventsAsync = ref.watch(pastEventsProvider);
    final currentUserAsync = ref.watch(currentAppUserProvider);
    final isAdmin = currentUserAsync.value?.isAdmin ?? false;

    return eventsAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return _buildEmptyState(
            icon: Icons.history,
            title: 'No Past Events',
            subtitle: 'Past events will appear here',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(AppTheme.spacingMedium),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            return _EventCard(
              event: event,
              isUpcoming: false,
              isAdmin: isAdmin,
              onViewReport: () => _navigateToReport(event),
              onEditAttendance: isAdmin
                  ? () => _navigateToAttendance(event)
                  : null,
              onEdit: isAdmin ? () => _showEditEventDialog(event) : null,
              onDelete: () => _confirmDeleteEvent(event),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Error: $error')),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingLarge),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: AppTheme.spacingMedium),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: AppTheme.spacingSmall),
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateEventDialog() {
    showAdaptiveFormDialog(context: context, child: const EventFormDialog());
  }

  void _showEditEventDialog(Event event) {
    showAdaptiveFormDialog(
      context: context,
      child: EventFormDialog(event: event),
    );
  }

  void _navigateToAttendance(Event event) {
    context.push('/events/${event.id}/attendance');
  }

  void _navigateToReport(Event event) {
    context.push('/events/${event.id}/report');
  }

  Future<void> _confirmDeleteEvent(Event event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Event?'),
        content: Text(
          'Are you sure you want to delete "${event.title}"?\n\n'
          'This will also delete all attendance records for this event.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        // Delete attendance records first
        await ref
            .read(attendanceRepositoryProvider)
            .deleteEventAttendance(event.id);
        // Then delete the event
        await ref.read(eventRepositoryProvider).deleteEvent(event.id);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Event "${event.title}" deleted'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete event: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}

/// Card widget displaying an event's information.
class _EventCard extends ConsumerWidget {
  final Event event;
  final bool isUpcoming;
  final bool isAdmin;
  final VoidCallback? onTakeAttendance;
  final VoidCallback? onViewReport;
  final VoidCallback? onEditAttendance;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _EventCard({
    required this.event,
    required this.isUpcoming,
    this.isAdmin = false,
    this.onTakeAttendance,
    this.onViewReport,
    this.onEditAttendance,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendanceCountAsync = ref.watch(
      eventAttendanceCountProvider(event.id),
    );
    final dateFormat = DateFormat('EEE, MMM d');
    final timeFormat = DateFormat('h:mm a');

    final typeColor = _getTypeColor(event.type);

    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingMedium),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: event.isOngoing ? Colors.green.shade300 : Colors.transparent,
          width: event.isOngoing ? 2 : 0,
        ),
      ),
      child: InkWell(
        onTap: isUpcoming ? onTakeAttendance : onViewReport,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spacingMedium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row: Type badge + Status + Menu
              Row(
                children: [
                  // Event Type Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(event.type.icon, size: 14, color: typeColor),
                        const SizedBox(width: 4),
                        Text(
                          event.type.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: typeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Status Badge
                  if (event.isOngoing)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  // Attendance Count
                  attendanceCountAsync.when(
                    data: (count) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.people,
                            size: 14,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$count',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  // Menu
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 20),
                    itemBuilder: (context) => [
                      if (isUpcoming || (isAdmin && onEdit != null)) ...[
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit, size: 18),
                              SizedBox(width: 8),
                              Text('Edit Event'),
                            ],
                          ),
                        ),
                      ],
                      if (!isUpcoming &&
                          isAdmin &&
                          onEditAttendance != null) ...[
                        const PopupMenuItem(
                          value: 'edit_attendance',
                          child: Row(
                            children: [
                              Icon(Icons.how_to_reg, size: 18),
                              SizedBox(width: 8),
                              Text('Edit Attendance'),
                            ],
                          ),
                        ),
                      ],
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 18, color: Colors.red),
                            const SizedBox(width: 8),
                            const Text(
                              'Delete',
                              style: TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      if (value == 'edit') onEdit?.call();
                      if (value == 'edit_attendance') onEditAttendance?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spacingSmall),

              // Event Title
              Text(
                event.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (event.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  event.description,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: AppTheme.spacingSmall),

              // Date & Time
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 16,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    dateFormat.format(event.startTime),
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  const SizedBox(width: 12),
                  Icon(
                    Icons.access_time,
                    size: 16,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${timeFormat.format(event.startTime)} - ${timeFormat.format(event.endTime)}',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // Action Buttons
              if (isUpcoming)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onTakeAttendance,
                    icon: const Icon(Icons.how_to_reg, size: 18),
                    label: const Text('Take Attendance'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onViewReport,
                        icon: const Icon(Icons.assessment, size: 18),
                        label: const Text(
                          'View Report',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    if (isAdmin && onEditAttendance != null) ...[
                      const SizedBox(width: AppTheme.spacingSmall),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onEditAttendance,
                          icon: const Icon(Icons.edit_note, size: 18),
                          label: const Text('Edit'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getTypeColor(EventType type) {
    switch (type) {
      case EventType.fellowship:
        return Colors.indigo;
      case EventType.event:
        return Colors.purple;
      case EventType.outreach:
        return Colors.teal;
      case EventType.training:
        return Colors.orange;
      case EventType.meeting:
        return Colors.blue;
      case EventType.other:
        return Colors.grey;
    }
  }
}
