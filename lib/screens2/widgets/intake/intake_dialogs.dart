import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';

/// Reusable confirmation dialogs for the intake workflow.
class IntakeDialogs {
  const IntakeDialogs._();

  /// Shows a confirmation dialog when the user attempts to discard unsaved changes.
  ///
  /// Returns `true` if the user confirms discarding changes, `false` otherwise.
  static Future<bool> showDiscardConfirmationDialog(
    BuildContext context, {
    required String title,
    required String content,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Zrušit'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orangeBackground,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
