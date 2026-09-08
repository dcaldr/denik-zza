import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:flutter/material.dart';

/// Reusable empty state widget for screens with no data.
///
/// Shows a centered icon, title, subtitle, and optional primary/secondary action buttons.
class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onPressed;
  final IconData? actionIcon;
  final Key? actionKey;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryPressed;
  final IconData? secondaryActionIcon;
  final Key? secondaryActionKey;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onPressed,
    this.actionIcon,
    this.actionKey,
    this.secondaryActionLabel,
    this.onSecondaryPressed,
    this.secondaryActionIcon,
    this.secondaryActionKey,
  });

  @override
  Widget build(BuildContext context) {
    final hasPrimary = actionLabel != null && onPressed != null;
    final hasSecondary =
        secondaryActionLabel != null && onSecondaryPressed != null;

    return Center(
      child: Padding(
        padding: AppSpacing.screenPadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: AppColors.greyTextLight),
            const SizedBox(height: AppSpacing.m),
            Text(
              title,
              style: AppTypography.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.greyText,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              subtitle,
              style: AppTypography.textTheme.bodyMedium?.copyWith(
                color: AppColors.greyTextLight,
              ),
              textAlign: TextAlign.center,
            ),
            if (hasPrimary || hasSecondary) ...[
              const SizedBox(height: AppSpacing.l),
              Wrap(
                spacing: AppSpacing.m,
                runSpacing: AppSpacing.s,
                alignment: WrapAlignment.center,
                children: [
                  if (hasPrimary)
                    FilledButton.icon(
                      key: actionKey,
                      onPressed: onPressed,
                      icon: Icon(actionIcon ?? Icons.add_circle_outline),
                      label: Text(actionLabel!),
                    ),
                  if (hasSecondary)
                    OutlinedButton.icon(
                      key: secondaryActionKey,
                      onPressed: onSecondaryPressed,
                      icon: Icon(secondaryActionIcon ?? Icons.add),
                      label: Text(secondaryActionLabel!),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
