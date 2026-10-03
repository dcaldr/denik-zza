import 'package:flutter/material.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import '../shared/intake_types.dart';
import 'person_autocomplete.dart';

class IntakePersonRow extends StatelessWidget {
  final PersonSelectedCallback onPersonSelected;
  final IntakeRefreshCallback onRefresh;
  final List<MemoryOsoba> availablePersons;
  final int? arrivedCount;
  final int? totalCount;

  const IntakePersonRow({
    super.key,
    required this.onPersonSelected,
    required this.onRefresh,
    required this.availablePersons,
    this.arrivedCount,
    this.totalCount,
  });

  int get _arrived =>
      arrivedCount ?? availablePersons.where((p) => p.prisel).length;
  int get _total => totalCount ?? availablePersons.length;

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);

    return Padding(
      padding: isMobile
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.s,
              vertical: AppSpacing.xs,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.l,
              vertical: AppSpacing.s,
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: PersonAutocomplete(
              onPersonSelected: onPersonSelected,
              onRefresh: onRefresh,
              availablePersons: availablePersons,
            ),
          ),
          if (_total > 0) ...[
            const SizedBox(width: AppSpacing.s),
            _ArrivalProgressBadge(
              arrived: _arrived,
              total: _total,
              isMobile: isMobile,
            ),
          ],
        ],
      ),
    );
  }
}

class _ArrivalProgressBadge extends StatelessWidget {
  final int arrived;
  final int total;
  final bool isMobile;

  const _ArrivalProgressBadge({
    required this.arrived,
    required this.total,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isCompleted = arrived >= total;

    final backgroundColor = isCompleted
        ? AppColors.greenBackground
        : colorScheme.surfaceContainerHighest;
    final borderColor = isCompleted
        ? AppColors.greenBorder
        : colorScheme.outlineVariant;
    final textColor = isCompleted
        ? AppColors.greenText
        : colorScheme.onSurfaceVariant;

    final label = isMobile ? '$arrived / $total' : 'Přišlo: $arrived / $total';

    return Container(
      key: const Key('IntakePersonRow_arrival_progress_badge'),
      height: 48,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppRadii.inputRadius,
        border: Border.all(color: borderColor),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            isCompleted ? Icons.check_circle_outline : Icons.people_outline,
            size: 18,
            color: textColor,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
