import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/adaptive_modal.dart';
import '../../models/member.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/member_repository.dart';
import 'member_form_dialog.dart';

/// Member Profile Screen - displays detailed member information.
///
/// Features:
/// - Header with name and avatar
/// - Stats card (placeholder for attendance counts)
/// - Edit button to modify member details
/// - Delete option
class MemberProfileScreen extends ConsumerWidget {
  final String memberId;

  const MemberProfileScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memberAsync = ref.watch(memberDetailProvider(memberId));
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Member Profile'),
        actions: [
          memberAsync.whenOrNull(
                data: (member) {
                  if (member == null) return const SizedBox.shrink();
                  return PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        _showEditDialog(context, member);
                      } else if (value == 'delete') {
                        _showDeleteConfirmation(context, ref, member);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: Icon(Icons.edit),
                          title: Text('Edit'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(Icons.delete, color: Colors.red),
                          title: Text(
                            'Delete',
                            style: TextStyle(color: Colors.red),
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  );
                },
              ) ??
              const SizedBox.shrink(),
        ],
      ),
      body: memberAsync.when(
        data: (member) {
          if (member == null) {
            return const Center(child: Text('Member not found'));
          }

          // Get categories if assigned (member can have both general and school categories)
          final categories = categoriesAsync.value ?? [];
          final generalCategory = member.generalCategoryId != null
              ? categories.cast<Category?>().firstWhere(
                  (c) => c?.id == member.generalCategoryId,
                  orElse: () => null,
                )
              : null;
          final schoolCategory = member.schoolCategoryId != null
              ? categories.cast<Category?>().firstWhere(
                  (c) => c?.id == member.schoolCategoryId,
                  orElse: () => null,
                )
              : null;

          return _buildProfileContent(
            context,
            member,
            generalCategory,
            schoolCategory,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error loading member: $error'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileContent(
    BuildContext context,
    Member member,
    Category? generalCategory,
    Category? schoolCategory,
  ) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width >= 600;
    final hasAnyCategory = generalCategory != null || schoolCategory != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppTheme.spacingMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.spacingLarge),
              child: Column(
                children: [
                  // Avatar with photo support
                  _buildAvatar(member, isTablet),
                  const SizedBox(height: AppTheme.spacingMedium),

                  // Name
                  Text(
                    member.fullName,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppTheme.spacingSmall),

                  // School
                  if (member.school != null && member.school!.isNotEmpty)
                    Text(
                      member.school!,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: AppTheme.spacingMedium),

                  // Category Tags (can have both general and school)
                  if (hasAnyCategory)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        if (generalCategory != null)
                          _buildCategoryChip(generalCategory, isSchool: false),
                        if (schoolCategory != null)
                          _buildCategoryChip(schoolCategory, isSchool: true),
                      ],
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        'No Category',
                        style: TextStyle(
                          color: Colors.grey,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTheme.spacingMedium),

          // Stats Card
          _buildStatsCard(context, member),
          const SizedBox(height: AppTheme.spacingMedium),

          // Member Details Card
          _buildDetailsCard(context, member),
        ],
      ),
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                isSchool ? category.fullTag : category.value,
                style: TextStyle(
                  fontSize: 14,
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (category.description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              category.description,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  /// Builds the avatar with photo support.
  Widget _buildAvatar(Member member, bool isTablet) {
    final radius = isTablet ? 60.0 : 50.0;

    if (member.photoUrl != null && member.photoUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
        backgroundImage: NetworkImage(member.photoUrl!),
        onBackgroundImageError: (exception, stackTrace) {
          // Will fall back to child if image fails
        },
        child: Text(
          member.initials,
          style: TextStyle(
            color: AppTheme.primaryColor,
            fontSize: isTablet ? 36 : 28,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.primaryColor,
      child: Text(
        member.initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: isTablet ? 36 : 28,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildStatsCard(BuildContext context, Member member) {
    final stats = member.stats ?? const MemberStats();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Text(
                  'Attendance Statistics',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingMedium),
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    context,
                    icon: Icons.event,
                    label: 'Total Events',
                    value: stats.totalEvents.toString(),
                    color: Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    context,
                    icon: Icons.check_circle,
                    label: 'Present',
                    value: stats.presentCount.toString(),
                    color: Colors.green,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    context,
                    icon: Icons.cancel,
                    label: 'Absent',
                    value: stats.absentCount.toString(),
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            if (stats.totalEvents > 0) ...[
              const SizedBox(height: AppTheme.spacingMedium),
              LinearProgressIndicator(
                value: stats.attendancePercentage / 100,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(
                  stats.attendancePercentage >= 75
                      ? Colors.green
                      : stats.attendancePercentage >= 50
                      ? Colors.orange
                      : Colors.red,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Attendance Rate: ${stats.attendancePercentage.toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            if (stats.totalEvents == 0)
              Padding(
                padding: const EdgeInsets.only(top: AppTheme.spacingSmall),
                child: Text(
                  'No attendance data yet. Statistics will appear after events are recorded.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _buildDetailsCard(BuildContext context, Member member) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.info_outline, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Text(
                  'Member Details',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingMedium),
            _buildDetailRow('First Name', member.firstName),
            _buildDetailRow('Last Name', member.lastName),
            _buildDetailRow('School', member.school ?? 'Not specified'),
            _buildDetailRow('Registered', _formatDate(member.createdAt)),
            if (member.updatedAt != null)
              _buildDetailRow('Last Updated', _formatDate(member.updatedAt!)),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  void _showEditDialog(BuildContext context, Member member) {
    showAdaptiveFormDialog(
      context: context,
      child: MemberFormDialog(member: member),
    );
  }

  void _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    Member member,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Member'),
        content: Text(
          'Are you sure you want to delete "${member.fullName}"?\n\n'
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                await ref
                    .read(memberRepositoryProvider)
                    .deleteMember(member.id);
                if (context.mounted) {
                  Navigator.of(context).pop(); // Close profile screen
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Member "${member.fullName}" deleted'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error deleting member: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
