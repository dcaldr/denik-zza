import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

/// Status bar showing whether a participant confirmation file is attached
/// and displaying a horizontal swipe navigation hint on mobile.
class IntakeFileStatusBar extends StatelessWidget {
  final bool hasUploadedFile;

  const IntakeFileStatusBar({
    super.key,
    required this.hasUploadedFile,
  });

  @override
  Widget build(BuildContext context) {
    final backgroundColor = hasUploadedFile
        ? AppColors.greenBackground
        : AppColors.greyBackgroundMedium;
    final iconColor = hasUploadedFile ? AppColors.actionGreen : AppColors.greyText;
    final textColor = hasUploadedFile ? AppColors.greenText : AppColors.greyText;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.xs,
      ),
      color: backgroundColor,
      child: Row(
        children: [
          Icon(
            hasUploadedFile ? Icons.insert_drive_file : Icons.add_photo_alternate,
            size: 16,
            color: iconColor,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            hasUploadedFile ? 'Soubor nahrán' : 'Žádný soubor',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
          const Spacer(),
          Icon(Icons.swipe, size: 14, color: AppColors.greyText),
          const SizedBox(width: 2),
          Text(
            '←→',
            style: TextStyle(fontSize: 11, color: AppColors.greyText),
          ),
        ],
      ),
    );
  }
}
