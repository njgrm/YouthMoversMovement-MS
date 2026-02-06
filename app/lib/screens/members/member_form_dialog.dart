import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../models/member.dart';
import '../../repositories/category_repository.dart';
import '../../repositories/member_repository.dart';
import '../../services/image_upload_service.dart';

/// Dialog for creating or editing a member.
///
/// Features:
/// - Profile photo picker with camera/gallery options
/// - Form with First Name, Last Name, School fields
/// - Category picker dropdown that streams from Firestore
/// - "No Category" / "Clear" option to make category optional
class MemberFormDialog extends ConsumerStatefulWidget {
  final Member? member;

  const MemberFormDialog({super.key, this.member});

  @override
  ConsumerState<MemberFormDialog> createState() => _MemberFormDialogState();
}

class _MemberFormDialogState extends ConsumerState<MemberFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _schoolController;

  // Dual category support - members can have both a general and school category
  String? _selectedGeneralCategoryId;
  String? _selectedSchoolCategoryId;

  bool _isLoading = false;
  bool _isUploadingPhoto = false;

  // Photo state
  Uint8List? _compressedImageBytes;
  String? _existingPhotoUrl;

  bool get isEditing => widget.member != null;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(
      text: widget.member?.firstName,
    );
    _lastNameController = TextEditingController(text: widget.member?.lastName);
    _schoolController = TextEditingController(text: widget.member?.school);
    _selectedGeneralCategoryId = widget.member?.generalCategoryId;
    _selectedSchoolCategoryId = widget.member?.schoolCategoryId;
    _existingPhotoUrl = widget.member?.photoUrl;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _schoolController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return AlertDialog(
      title: Text(isEditing ? 'Edit Member' : 'Add Member'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Profile Photo Picker
              _buildPhotoPicker(),
              const SizedBox(height: AppTheme.spacingLarge),

              // First Name Field
              TextFormField(
                controller: _firstNameController,
                decoration: const InputDecoration(
                  labelText: 'First Name *',
                  hintText: 'Enter first name',
                  prefixIcon: Icon(Icons.person),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'First name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // Last Name Field
              TextFormField(
                controller: _lastNameController,
                decoration: const InputDecoration(
                  labelText: 'Last Name *',
                  hintText: 'Enter last name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Last name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // School Field (Optional)
              TextFormField(
                controller: _schoolController,
                decoration: const InputDecoration(
                  labelText: 'School (Optional)',
                  hintText: 'Enter school name',
                  prefixIcon: Icon(Icons.school),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: AppTheme.spacingLarge),

              // Category Section Header
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                child: Row(
                  children: [
                    Icon(Icons.category, size: 18, color: Colors.grey.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'Categories',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              const SizedBox(height: AppTheme.spacingMedium),

              // General Category Dropdown (no prefix)
              categoriesAsync.when(
                data: (categories) => _buildGeneralCategoryDropdown(categories),
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stack) => Container(
                  padding: const EdgeInsets.all(AppTheme.spacingSmall),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  ),
                  child: Text(
                    'Error loading categories: $error',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spacingMedium),

              // School Category Dropdown (with prefix)
              categoriesAsync.when(
                data: (categories) => _buildSchoolCategoryDropdown(categories),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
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

  /// Builds the profile photo picker widget.
  Widget _buildPhotoPicker() {
    return Center(
      child: Column(
        children: [
          Stack(
            children: [
              // Photo preview
              GestureDetector(
                onTap: _isUploadingPhoto ? null : _showPhotoOptions,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: ClipOval(child: _buildPhotoContent()),
                ),
              ),

              // Edit button overlay
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),

              // Loading overlay
              if (_isUploadingPhoto)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.5),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tap to ${_hasPhoto ? 'change' : 'add'} photo',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  /// Builds the photo content (image, initials, or placeholder).
  Widget _buildPhotoContent() {
    // Show newly selected image
    if (_compressedImageBytes != null) {
      return Image.memory(
        _compressedImageBytes!,
        fit: BoxFit.cover,
        width: 100,
        height: 100,
      );
    }

    // Show existing photo URL
    if (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty) {
      return Image.network(
        _existingPhotoUrl!,
        fit: BoxFit.cover,
        width: 100,
        height: 100,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildInitialsPlaceholder();
        },
      );
    }

    // Show placeholder
    return _buildInitialsPlaceholder();
  }

  Widget _buildInitialsPlaceholder() {
    final firstName = _firstNameController.text;
    final lastName = _lastNameController.text;
    String initials = '';
    if (firstName.isNotEmpty) initials += firstName[0].toUpperCase();
    if (lastName.isNotEmpty) initials += lastName[0].toUpperCase();

    if (initials.isEmpty) {
      return const Icon(Icons.person, size: 40, color: AppTheme.primaryColor);
    }

    return Center(
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: AppTheme.primaryColor,
        ),
      ),
    );
  }

  bool get _hasPhoto =>
      _compressedImageBytes != null ||
      (_existingPhotoUrl != null && _existingPhotoUrl!.isNotEmpty);

  /// Shows photo source options (camera/gallery/remove).
  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  'Remove Photo',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _removePhoto();
                },
              ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  /// Picks and compresses an image.
  Future<void> _pickImage(ImageSource source) async {
    setState(() => _isUploadingPhoto = true);

    try {
      final imageService = ref.read(imageUploadServiceProvider);
      final pickedFile = source == ImageSource.camera
          ? await imageService.pickFromCamera()
          : await imageService.pickFromGallery();

      if (pickedFile != null) {
        // Compress the image
        final compressed = await imageService.compressXFile(pickedFile);

        if (mounted && compressed != null) {
          setState(() {
            _compressedImageBytes = compressed;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick image: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  /// Removes the selected/existing photo.
  void _removePhoto() {
    setState(() {
      _compressedImageBytes = null;
      _existingPhotoUrl = null;
    });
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

  /// Builds the General Category dropdown (categories WITHOUT prefix).
  /// These apply globally to the member regardless of school.
  Widget _buildGeneralCategoryDropdown(List<Category> categories) {
    final generalCategories = categories
        .where((c) => c.prefix == null || c.prefix!.isEmpty)
        .toList();
    // Sort by value
    generalCategories.sort((a, b) => a.value.compareTo(b.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String?>(
          // ignore: deprecated_member_use
          value: _selectedGeneralCategoryId,
          decoration: const InputDecoration(
            labelText: 'General Category',
            prefixIcon: Icon(Icons.public),
            helperText: 'Global role/status (e.g., Resident Watcher)',
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text(
                'None',
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey,
                ),
              ),
            ),
            ...generalCategories.map(
              (category) => DropdownMenuItem<String?>(
                value: category.id,
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          category.value.isNotEmpty
                              ? category.value[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            category.value,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (category.description.isNotEmpty)
                            Text(
                              category.description,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                                fontStyle: FontStyle.italic,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          onChanged: (value) =>
              setState(() => _selectedGeneralCategoryId = value),
          isExpanded: true,
          selectedItemBuilder: (context) => [
            // "None" selected display
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'None',
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey,
                ),
              ),
            ),
            // Category selected displays
            ...generalCategories.map(
              (category) => Align(
                alignment: Alignment.centerLeft,
                child: Text(category.value, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
        // Show description below dropdown when category is selected
        if (_selectedGeneralCategoryId != null)
          Builder(
            builder: (context) {
              final selected = generalCategories.cast<Category?>().firstWhere(
                (c) => c?.id == _selectedGeneralCategoryId,
                orElse: () => null,
              );
              if (selected != null && selected.description.isNotEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    selected.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        if (_selectedGeneralCategoryId != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => _selectedGeneralCategoryId = null),
              icon: const Icon(Icons.clear, size: 16),
              label: const Text('Clear'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
      ],
    );
  }

  /// Builds the School Category dropdown (categories WITH prefix).
  /// These are specific to the member's school fellowship.
  /// Grouped by prefix for better organization.
  Widget _buildSchoolCategoryDropdown(List<Category> categories) {
    final schoolCategories = categories
        .where((c) => c.prefix != null && c.prefix!.isNotEmpty)
        .toList();

    // Group by prefix for better organization in dropdown
    schoolCategories.sort((a, b) {
      final prefixCompare = (a.prefix ?? '').compareTo(b.prefix ?? '');
      if (prefixCompare != 0) return prefixCompare;
      return a.value.compareTo(b.value);
    });

    // Build grouped items with section headers
    final List<DropdownMenuItem<String?>> items = [
      const DropdownMenuItem<String?>(
        value: null,
        child: Text(
          'None',
          style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey),
        ),
      ),
    ];

    String? lastPrefix;
    for (final category in schoolCategories) {
      final prefixColor = _getPrefixColor(category.prefix!);

      // Add separator/header for new prefix group
      if (lastPrefix != category.prefix) {
        if (lastPrefix != null) {
          // Add divider between groups
          items.add(
            DropdownMenuItem<String?>(
              enabled: false,
              value: '__divider_${category.prefix}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Divider(height: 1, color: Colors.grey.shade300),
              ),
            ),
          );
        }
        // Add prefix header
        items.add(
          DropdownMenuItem<String?>(
            enabled: false,
            value: '__header_${category.prefix}',
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(Icons.school, size: 14, color: prefixColor),
                  const SizedBox(width: 6),
                  Text(
                    category.prefix!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: prefixColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        lastPrefix = category.prefix;
      }

      // Add category item
      items.add(
        DropdownMenuItem<String?>(
          value: category.id,
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: prefixColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Center(
                    child: Text(
                      category.value.isNotEmpty
                          ? category.value[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: prefixColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        category.value,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (category.description.isNotEmpty)
                        Text(
                          category.description,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String?>(
          // ignore: deprecated_member_use
          value: _selectedSchoolCategoryId,
          decoration: const InputDecoration(
            labelText: 'School Category',
            prefixIcon: Icon(Icons.school),
            helperText: 'Fellowship-specific role (e.g., CHMSU-A)',
          ),
          items: items,
          onChanged: (value) {
            // Ignore header/divider selections
            if (value != null &&
                (value.startsWith('__header_') ||
                    value.startsWith('__divider_'))) {
              return;
            }
            setState(() => _selectedSchoolCategoryId = value);
          },
          isExpanded: true,
          selectedItemBuilder: (context) {
            // Build display items for selected state
            final displayItems = <Widget>[
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'None',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: Colors.grey,
                  ),
                ),
              ),
            ];

            for (final item in items.skip(1)) {
              final value = item.value;
              if (value != null &&
                  (value.startsWith('__header_') ||
                      value.startsWith('__divider_'))) {
                // These are never selected, just add placeholder
                displayItems.add(const SizedBox.shrink());
              } else {
                final category = schoolCategories.cast<Category?>().firstWhere(
                  (c) => c?.id == value,
                  orElse: () => null,
                );
                displayItems.add(
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      category?.fullTag ?? '',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              }
            }
            return displayItems;
          },
        ),
        // Show description below dropdown when category is selected
        if (_selectedSchoolCategoryId != null)
          Builder(
            builder: (context) {
              final selected = schoolCategories.cast<Category?>().firstWhere(
                (c) => c?.id == _selectedSchoolCategoryId,
                orElse: () => null,
              );
              if (selected != null && selected.description.isNotEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(
                    selected.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        if (_selectedSchoolCategoryId != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton.icon(
              onPressed: () => setState(() => _selectedSchoolCategoryId = null),
              icon: const Icon(Icons.clear, size: 16),
              label: const Text('Clear'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final repository = ref.read(memberRepositoryProvider);
      final imageService = ref.read(imageUploadServiceProvider);
      final firstName = _firstNameController.text.trim();
      final lastName = _lastNameController.text.trim();
      final school = _schoolController.text.trim();

      String? photoUrl = _existingPhotoUrl;

      // Upload new photo if selected
      if (_compressedImageBytes != null) {
        // For new members, we need to create first then upload
        // For existing members, we can use their ID
        if (isEditing) {
          photoUrl = await imageService.uploadMemberPhoto(
            memberId: widget.member!.id,
            imageBytes: _compressedImageBytes!,
          );
        }
      } else if (_existingPhotoUrl == null && widget.member?.photoUrl != null) {
        // Photo was removed
        photoUrl = null;
        // Optionally delete from storage
        try {
          await imageService.deleteImage(widget.member!.photoUrl!);
        } catch (_) {
          // Ignore deletion errors
        }
      }

      if (isEditing) {
        await repository.updateMember(
          memberId: widget.member!.id,
          firstName: firstName,
          lastName: lastName,
          school: school.isEmpty ? null : school,
          generalCategoryId: _selectedGeneralCategoryId,
          schoolCategoryId: _selectedSchoolCategoryId,
          photoUrl: photoUrl,
        );
      } else {
        // Create member first
        final memberId = await repository.createMember(
          firstName: firstName,
          lastName: lastName,
          school: school.isEmpty ? null : school,
          generalCategoryId: _selectedGeneralCategoryId,
          schoolCategoryId: _selectedSchoolCategoryId,
        );

        // Upload photo if selected (now we have the member ID)
        if (_compressedImageBytes != null) {
          photoUrl = await imageService.uploadMemberPhoto(
            memberId: memberId,
            imageBytes: _compressedImageBytes!,
          );
          // Update member with photo URL
          await repository.updateMemberPhoto(
            memberId: memberId,
            photoUrl: photoUrl,
          );
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? 'Member updated successfully'
                  : 'Member created successfully',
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
