import 'package:flutter/material.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

class ParticipantDetailHealthCard extends StatelessWidget {
  final List<MemoryOmezeni> omezeniList;
  final List<MemoryLek> lekyList;

  const ParticipantDetailHealthCard({
    super.key,
    required this.omezeniList,
    required this.lekyList,
  });

  @override
  Widget build(BuildContext context) {
    final alergie = omezeniList.where((o) => o.typOmezeni == 2).toList();
    final omezeni = omezeniList.where((o) => o.typOmezeni == 1).toList();

    final hasData = alergie.isNotEmpty || omezeni.isNotEmpty || lekyList.isNotEmpty;

    return Card(
      child: Padding(
        padding: AppSpacing.containerPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Zdravotní stav a léky',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppSpacing.s),
            if (!hasData)
              Container(
                key: const Key('ParticipantDetail_health_all_clear'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.greenBackground,
                  borderRadius: BorderRadius.circular(AppRadii.small),
                  border: Border.all(color: AppColors.greenBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline, size: 16, color: AppColors.greenIcon),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Bez omezení',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.greenText,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              if (alergie.isNotEmpty) ...[
                _buildSectionTitle(context, Icons.warning_amber, Theme.of(context).colorScheme.error, 'Alergie'),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: alergie.map((item) => _buildChip(
                    context,
                    item.omezeni,
                    Theme.of(context).colorScheme.errorContainer,
                    Theme.of(context).colorScheme.error,
                  )).toList(),
                ),
                const SizedBox(height: AppSpacing.s),
              ],
              if (omezeni.isNotEmpty) ...[
                _buildSectionTitle(context, Icons.block, Theme.of(context).colorScheme.secondary, 'Omezení'),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: omezeni.map((item) => _buildChip(
                    context,
                    item.omezeni,
                    Theme.of(context).colorScheme.secondaryContainer,
                    Theme.of(context).colorScheme.secondary,
                  )).toList(),
                ),
                const SizedBox(height: AppSpacing.s),
              ],
              if (lekyList.isNotEmpty) ...[
                _buildSectionTitle(context, Icons.medication, Theme.of(context).colorScheme.primary, 'Léky v úschově'),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: lekyList.map((item) {
                    final label = (item.popisDavkovani != null && item.popisDavkovani!.isNotEmpty)
                        ? '${item.nazev} (${item.popisDavkovani})'
                        : item.nazev;
                    return _buildChip(
                      context,
                      label,
                      Theme.of(context).colorScheme.primaryContainer,
                      Theme.of(context).colorScheme.primary,
                    );
                  }).toList(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, IconData icon, Color color, String title) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: AppSpacing.xs),
        Text(
          title,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
        ),
      ],
    );
  }

  Widget _buildChip(BuildContext context, String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadii.small),
        border: Border.all(color: AppColors.greyBorder),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: AppColors.greyIcon,
        ),
      ),
    );
  }
}
