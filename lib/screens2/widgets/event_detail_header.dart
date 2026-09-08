import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Header section of ActionDetail showing title, count, dates, and description.
class EventDetailHeader extends StatelessWidget {
  final MemoryAction action;
  final int participantCount;

  const EventDetailHeader({
    super.key,
    required this.action,
    required this.participantCount,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd.MM.yyyy', 'cs_CZ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          action.nadpis,
          style: AppTypography.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const Divider(),
        Row(
          children: [
            const Icon(Icons.people, size: 36),
            const SizedBox(width: AppSpacing.s),
            Text('Počet účastníků: $participantCount'),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            const Icon(Icons.calendar_month, size: 36),
            const SizedBox(width: AppSpacing.s),
            Text(
              'Datum: ${dateFormat.format(action.odkdy)} - ${dateFormat.format(action.dokdy)}',
            ),
          ],
        ),
        if (action.popis?.isNotEmpty == true) ...[
          const SizedBox(height: AppSpacing.s),
          Text(
            action.popis!,
            style: AppTypography.textTheme.bodyMedium,
          ),
        ],
        const Divider(),
      ],
    );
  }
}
