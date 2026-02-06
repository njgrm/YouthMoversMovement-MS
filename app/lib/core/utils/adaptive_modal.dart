import 'package:flutter/material.dart';

/// Shows an adaptive modal that displays as a bottom sheet on phones
/// and as a dialog on tablets.
///
/// On phones (width < 600), shows a draggable bottom sheet that takes
/// the full width and can be dragged to dismiss.
///
/// On tablets (width >= 600), shows a centered dialog.
Future<T?> showAdaptiveModal<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, bool isBottomSheet) builder,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = true,
  double? maxWidth,
}) {
  final size = MediaQuery.of(context).size;
  final isPhone = size.width < 600;

  if (isPhone) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      useRootNavigator: useRootNavigator,
      backgroundColor: Colors.transparent,
      builder: (context) => _AdaptiveBottomSheet(child: builder(context, true)),
    );
  } else {
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      useRootNavigator: useRootNavigator,
      builder: (context) => builder(context, false),
    );
  }
}

/// Shows a form dialog adaptively - as bottom sheet on phone, dialog on tablet.
/// This is a simpler helper that wraps an existing AlertDialog-style widget.
Future<T?> showAdaptiveFormDialog<T>({
  required BuildContext context,
  required Widget child,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = true,
}) {
  final size = MediaQuery.of(context).size;
  final isPhone = size.width < 600;

  if (isPhone) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      useRootNavigator: useRootNavigator,
      backgroundColor: Colors.transparent,
      builder: (context) => _DialogAsBottomSheet(child: child),
    );
  } else {
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      useRootNavigator: useRootNavigator,
      builder: (context) => child,
    );
  }
}

/// Shows a simple confirmation dialog (always centered, never bottom sheet).
/// Use this for quick confirmations like logout, delete, etc.
Future<bool> showConfirmationDialog({
  required BuildContext context,
  required String title,
  required String message,
  String cancelText = 'Cancel',
  String confirmText = 'Confirm',
  Color? confirmColor,
  bool isDismissible = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: isDismissible,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelText),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: confirmColor != null
              ? FilledButton.styleFrom(backgroundColor: confirmColor)
              : null,
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Shows a confirmation dialog for exiting the app.
Future<bool> showExitConfirmation(BuildContext context) {
  return showConfirmationDialog(
    context: context,
    title: 'Exit App?',
    message: 'Are you sure you want to exit the app?',
    confirmText: 'Exit',
  );
}

/// Shows a confirmation dialog for logging out.
Future<bool> showLogoutConfirmation(BuildContext context) {
  return showConfirmationDialog(
    context: context,
    title: 'Sign Out?',
    message: 'Are you sure you want to sign out of your account?',
    confirmText: 'Sign Out',
    confirmColor: Colors.red,
  );
}

/// Shows a confirmation dialog for deleting something.
Future<bool> showDeleteConfirmation(BuildContext context, {String? itemName}) {
  return showConfirmationDialog(
    context: context,
    title: 'Delete${itemName != null ? ' $itemName' : ''}?',
    message: 'This action cannot be undone. Are you sure you want to proceed?',
    confirmText: 'Delete',
    confirmColor: Colors.red,
  );
}

/// Wraps an AlertDialog-style widget to display as a bottom sheet.
class _DialogAsBottomSheet extends StatelessWidget {
  final Widget child;

  const _DialogAsBottomSheet({required this.child});

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    // Max height accounts for keyboard
    final maxHeight =
        screenHeight -
        viewInsets.bottom -
        MediaQuery.of(context).padding.top -
        50;

    return Padding(
      // Push the sheet up when keyboard appears
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Container(
        width: screenWidth,
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 4),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Content - extract AlertDialog content
            Flexible(child: _extractDialogContent(context, child)),
          ],
        ),
      ),
    );
  }

  Widget _extractDialogContent(BuildContext context, Widget dialog) {
    final screenWidth = MediaQuery.of(context).size.width;

    // If it's an AlertDialog, we need to restructure it for bottom sheet
    if (dialog is AlertDialog) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title row with close button
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: dialog.title != null
                      ? DefaultTextStyle(
                          style: Theme.of(context).textTheme.titleLarge!
                              .copyWith(fontWeight: FontWeight.bold),
                          child: dialog.title!,
                        )
                      : const SizedBox.shrink(),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Content - force full width with minimal padding
          if (dialog.content != null)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: SizedBox(width: screenWidth, child: dialog.content!),
              ),
            ),
          // Actions - full width buttons
          if (dialog.actions != null && dialog.actions!.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: dialog.actions!.length == 2
                      ? [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: dialog.actions![0],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: SizedBox(
                              height: 48,
                              child: dialog.actions![1],
                            ),
                          ),
                        ]
                      : dialog.actions!
                            .map(
                              (action) => Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: SizedBox(height: 48, child: action),
                                ),
                              ),
                            )
                            .toList(),
                ),
              ),
            ),
        ],
      );
    }

    // For Dialog widget, just return the child
    if (dialog is Dialog) {
      return dialog.child ?? const SizedBox.shrink();
    }

    // Default: return as-is with full width
    return SizedBox(width: double.infinity, child: dialog);
  }
}

/// A bottom sheet wrapper that provides proper styling and handles
/// the drag indicator.
class _AdaptiveBottomSheet extends StatelessWidget {
  final Widget child;

  const _AdaptiveBottomSheet({required this.child});

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Content
          Flexible(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomPadding),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ],
      ),
    );
  }
}
