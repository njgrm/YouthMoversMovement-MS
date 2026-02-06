import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/adaptive_modal.dart';
import '../../repositories/category_repository.dart';

/// Search query provider for category filtering.
final categorySearchQueryProvider = StateProvider<String>((ref) => '');

/// Category Manager Screen for Admins to manage member categories.
///
/// Features:
/// - Categories grouped by prefix (school categories first, then general)
/// - Search by value, prefix, or description
/// - Dynamic icons to differentiate general vs prefixed categories
/// - FAB to add new category
/// - Edit and delete existing categories
class CategoryManagerScreen extends ConsumerStatefulWidget {
  const CategoryManagerScreen({super.key});

  @override
  ConsumerState<CategoryManagerScreen> createState() =>
      _CategoryManagerScreenState();
}

class _CategoryManagerScreenState extends ConsumerState<CategoryManagerScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final searchQuery = ref.watch(categorySearchQueryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Category Manager'), centerTitle: true),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(AppTheme.spacingMedium),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search categories...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(categorySearchQueryProvider.notifier).state =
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
                ref.read(categorySearchQueryProvider.notifier).state = value;
              },
            ),
          ),

          // Categories List
          Expanded(
            child: categoriesAsync.when(
              data: (categories) {
                if (categories.isEmpty) {
                  return _buildEmptyState(context);
                }

                // Filter categories by search query
                final filteredCategories = _filterCategories(
                  categories,
                  searchQuery,
                );

                if (filteredCategories.isEmpty) {
                  return _buildNoResultsState(context);
                }

                // Group and sort categories
                final groupedCategories = _groupCategories(filteredCategories);

                return _buildCategoryList(context, ref, groupedCategories);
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
                    Text('Error loading categories: $error'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(categoriesProvider),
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
        onPressed: () => _showCategoryDialog(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  /// Filters categories by search query.
  List<Category> _filterCategories(List<Category> categories, String query) {
    if (query.isEmpty) return categories;

    final lowerQuery = query.toLowerCase();
    return categories.where((category) {
      return category.value.toLowerCase().contains(lowerQuery) ||
          (category.prefix?.toLowerCase().contains(lowerQuery) ?? false) ||
          category.description.toLowerCase().contains(lowerQuery) ||
          category.fullTag.toLowerCase().contains(lowerQuery);
    }).toList();
  }

  /// Groups categories by prefix.
  /// Returns a map with prefix as key (null for general categories).
  /// Sorted: prefixed categories first (alphabetically), then general.
  Map<String?, List<Category>> _groupCategories(List<Category> categories) {
    final grouped = <String?, List<Category>>{};

    for (final category in categories) {
      final key = category.prefix?.isNotEmpty == true ? category.prefix : null;
      grouped.putIfAbsent(key, () => []).add(category);
    }

    // Sort each group by value
    for (final list in grouped.values) {
      list.sort((a, b) => a.value.compareTo(b.value));
    }

    // Create ordered map: prefixed first (sorted), then general (null key)
    final orderedMap = <String?, List<Category>>{};

    // Add prefixed categories first (sorted alphabetically)
    final prefixedKeys =
        grouped.keys.where((k) => k != null).cast<String>().toList()..sort();

    for (final key in prefixedKeys) {
      orderedMap[key] = grouped[key]!;
    }

    // Add general categories last
    if (grouped.containsKey(null)) {
      orderedMap[null] = grouped[null]!;
    }

    return orderedMap;
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.category_outlined,
              size: 50,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: AppTheme.spacingLarge),
          Text(
            'No Categories Yet',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppTheme.spacingSmall),
          Text(
            'Tap the button below to create your first category.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: AppTheme.spacingMedium),
          Text(
            'No Categories Found',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppTheme.spacingSmall),
          Text(
            'Try a different search term.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryList(
    BuildContext context,
    WidgetRef ref,
    Map<String?, List<Category>> groupedCategories,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.only(
        left: AppTheme.spacingMedium,
        right: AppTheme.spacingMedium,
        bottom: 80, // Space for FAB
      ),
      itemCount: groupedCategories.length,
      itemBuilder: (context, index) {
        final prefix = groupedCategories.keys.elementAt(index);
        final categories = groupedCategories[prefix]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Header
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppTheme.spacingMedium,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: prefix != null
                          ? _getPrefixColor(prefix).withValues(alpha: 0.15)
                          : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: prefix != null
                            ? _getPrefixColor(prefix).withValues(alpha: 0.4)
                            : Colors.grey.shade400,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          prefix != null ? Icons.school : Icons.public,
                          size: 16,
                          color: prefix != null
                              ? _getPrefixColor(prefix)
                              : Colors.grey.shade700,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          prefix ?? 'General Categories',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: prefix != null
                                ? _getPrefixColor(prefix)
                                : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '(${categories.length})',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                ],
              ),
            ),

            // Category Cards
            ...categories.map(
              (category) => _buildCategoryCard(context, ref, category),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCategoryCard(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) {
    final isGeneral = category.prefix == null || category.prefix!.isEmpty;
    final iconColor = isGeneral
        ? Colors.grey.shade700
        : _getPrefixColor(category.prefix!);

    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingSmall),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
            border: Border.all(
              color: iconColor.withValues(alpha: 0.4),
              width: 2,
            ),
          ),
          child: Center(
            child: isGeneral
                ? Text(
                    category.value.isNotEmpty
                        ? category.value[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: iconColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        category.value.isNotEmpty
                            ? category.value[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: iconColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Icon(Icons.school, size: 12, color: iconColor),
                    ],
                  ),
          ),
        ),
        title: Text(
          category.fullTag,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          category.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              _showCategoryDialog(context, ref, category: category);
            } else if (value == 'delete') {
              _showDeleteConfirmation(context, ref, category);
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
                title: Text('Delete', style: TextStyle(color: Colors.red)),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Returns a consistent color for a given prefix.
  Color _getPrefixColor(String prefix) {
    // Generate a color based on prefix hash for consistency
    final hash = prefix.hashCode;
    final colors = [
      Colors.blue.shade700,
      Colors.green.shade700,
      Colors.orange.shade700,
      Colors.purple.shade700,
      Colors.teal.shade700,
      Colors.indigo.shade700,
      Colors.pink.shade700,
      Colors.cyan.shade700,
      Colors.amber.shade800,
      Colors.red.shade700,
    ];
    return colors[hash.abs() % colors.length];
  }

  void _showCategoryDialog(
    BuildContext context,
    WidgetRef ref, {
    Category? category,
  }) {
    showAdaptiveFormDialog(
      context: context,
      child: _CategoryFormDialog(category: category),
    );
  }

  void _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    Category category,
  ) {
    showAdaptiveFormDialog(
      context: context,
      child: AlertDialog(
        title: const Text('Delete Category'),
        content: Text(
          'Are you sure you want to delete "${category.fullTag}"?\n\n'
          'Note: Members assigned to this category will keep their assignment, '
          'but the category will no longer be available for new assignments.',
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
                    .read(categoryRepositoryProvider)
                    .deleteCategory(category.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Category "${category.fullTag}" deleted'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error deleting category: $e'),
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

/// Dialog for creating or editing a category.
class _CategoryFormDialog extends ConsumerStatefulWidget {
  final Category? category;

  const _CategoryFormDialog({this.category});

  @override
  ConsumerState<_CategoryFormDialog> createState() =>
      _CategoryFormDialogState();
}

class _CategoryFormDialogState extends ConsumerState<_CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _prefixController;
  late TextEditingController _valueController;
  late TextEditingController _descriptionController;
  bool _isLoading = false;

  bool get isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    _prefixController = TextEditingController(text: widget.category?.prefix);
    _valueController = TextEditingController(text: widget.category?.value);
    _descriptionController = TextEditingController(
      text: widget.category?.description,
    );
  }

  @override
  void dispose() {
    _prefixController.dispose();
    _valueController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isGeneral = _prefixController.text.trim().isEmpty;

    return AlertDialog(
      title: Text(isEditing ? 'Edit Category' : 'Add Category'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info Card
              Container(
                padding: const EdgeInsets.all(AppTheme.spacingSmall),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.blue.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Leave prefix empty for general categories (e.g., "A" for all resident watchers)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // Prefix Field (Optional)
              TextFormField(
                controller: _prefixController,
                decoration: const InputDecoration(
                  labelText: 'Prefix (Optional)',
                  hintText: 'e.g., CHMSU-A',
                  helperText: 'School or group prefix',
                  prefixIcon: Icon(Icons.school),
                ),
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // Value Field (Required)
              TextFormField(
                controller: _valueController,
                decoration: const InputDecoration(
                  labelText: 'Value *',
                  hintText: 'e.g., A, B, C, D, E',
                  helperText: 'Category identifier',
                  prefixIcon: Icon(Icons.label),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Value is required';
                  }
                  return null;
                },
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // Description Field (Required)
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  hintText: 'e.g., Youth who are resident Watchers',
                  helperText: 'Brief description of this category',
                  prefixIcon: Icon(Icons.description),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Description is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // Preview
              if (_valueController.text.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingSmall),
                  decoration: BoxDecoration(
                    color: isGeneral
                        ? Colors.grey.shade100
                        : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    border: Border.all(
                      color: isGeneral
                          ? Colors.grey.shade400
                          : Colors.blue.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isGeneral ? Icons.public : Icons.school,
                        size: 20,
                        color: isGeneral
                            ? Colors.grey.shade700
                            : Colors.blue.shade700,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isGeneral
                                  ? 'General Category'
                                  : 'School Category',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              _getPreviewTag(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _submit,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEditing ? 'Save' : 'Create'),
        ),
      ],
    );
  }

  String _getPreviewTag() {
    final prefix = _prefixController.text.trim();
    final value = _valueController.text.trim();
    if (prefix.isNotEmpty) {
      return '$prefix. $value';
    }
    return value.isNotEmpty ? value : '(empty)';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final repository = ref.read(categoryRepositoryProvider);
      final prefix = _prefixController.text.trim();
      final value = _valueController.text.trim();
      final description = _descriptionController.text.trim();

      if (isEditing) {
        await repository.updateCategory(
          categoryId: widget.category!.id,
          prefix: prefix.isEmpty ? null : prefix,
          value: value,
          description: description,
        );
      } else {
        await repository.createCategory(
          prefix: prefix.isEmpty ? null : prefix,
          value: value,
          description: description,
        );
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? 'Category updated successfully'
                  : 'Category created successfully',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
