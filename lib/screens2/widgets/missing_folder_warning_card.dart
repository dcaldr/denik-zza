import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:flutter/material.dart';

/// Reusable warning card shown when an event's storage folder is missing or disconnected.
class MissingFolderWarningCard extends StatelessWidget {
  final String? folderPath;
  final VoidCallback onPickFolder;
  final VoidCallback onRecreateDefault;

  const MissingFolderWarningCard({
    super.key,
    required this.folderPath,
    required this.onPickFolder,
    required this.onRecreateDefault,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('EventDetail_missingFolderCard'),
      color: AppColors.yellowBackground,
      margin: const EdgeInsets.only(bottom: AppSpacing.m),
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Colors.amber, width: 1.5),
        borderRadius: AppRadii.cardRadius,
      ),
      child: Padding(
        padding: AppSpacing.screenPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Colors.amber),
                const SizedBox(width: AppSpacing.s),
                Text(
                  'Složka akce není dostupná',
                  style: AppTypography.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Cesta "${folderPath ?? "Není zadána"}" nebyla nalezena. Může jít o odpojený USB disk nebo smazanou složku.',
              style: AppTypography.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: AppSpacing.s,
              children: [
                FilledButton.icon(
                  key: const Key('EventDetail_pickFolderButton'),
                  icon: const Icon(Icons.folder_open),
                  label: const Text('Vybrat složku'),
                  onPressed: onPickFolder,
                ),
                OutlinedButton.icon(
                  key: const Key('EventDetail_recreateFolderButton'),
                  icon: const Icon(Icons.create_new_folder),
                  label: const Text('Vytvořit výchozí'),
                  onPressed: onRecreateDefault,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
