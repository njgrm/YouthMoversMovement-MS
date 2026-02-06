import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../models/member.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/member_repository.dart';
import 'member_form_dialog.dart';
import 'member_profile_screen.dart';

/// Members List Screen - displays searchable list of youth members.
///
/// Features:
/// - Search bar for filtering by name or school
/// - List items show name, school, and category tag
/// - Tap to open member profile
/// - FAB to add new member
class MembersListScreen extends ConsumerStatefulWidget {
  const MembersListScreen({super.key});

  @override
  ConsumerState<MembersListScreen> createState() => _MembersListScreenState();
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

    return Scaffold(
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(AppTheme.spacingMedium),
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
                          ref.read(memberSearchQueryProvider.notifier).state =
                              '';
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              onChanged: (value) {
                ref.read(memberSearchQueryProvider.notifier).state = value;
              },
            ),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddMemberDialog(context),
        icon: const Icon(Icons.person_add),
        label: const Text('Add Member'),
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
        final category = member.categoryId != null
            ? categoryMap[member.categoryId]
            : null;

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
                if (category != null)
                  _buildCategoryChip(category)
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

  Widget _buildCategoryChip(Category category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.3)),
      ),
      child: Text(
        category.fullTag,
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.primaryColor,
          fontWeight: FontWeight.w500,
        ),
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
    showDialog(
      context: context,
      builder: (context) => const MemberFormDialog(),
    );
  }

  void _openMemberProfile(BuildContext context, Member member) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MemberProfileScreen(memberId: member.id),
      ),
    );
  }
}
