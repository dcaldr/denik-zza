import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import '../shared/intake_types.dart';
import 'person_autocomplete.dart';

/// Top bar in intake form containing person autocomplete search and an interactive
/// arrival counter badge showing overall check-in progress.
class IntakePersonRow extends StatelessWidget {
  final PersonSelectedCallback onPersonSelected;
  final IntakeRefreshCallback onRefresh;
  final List<MemoryOsoba> availablePersons;
  final MemoryOsoba? selectedPerson;
  final int? arrivedCount;
  final int? totalCount;

  const IntakePersonRow({
    super.key,
    required this.onPersonSelected,
    required this.onRefresh,
    required this.availablePersons,
    this.selectedPerson,
    this.arrivedCount,
    this.totalCount,
  });

  int get _arrived =>
      arrivedCount ?? availablePersons.where((p) => p.prisel).length;
  int get _total => totalCount ?? availablePersons.length;

  void _showNotArrivedDialog(BuildContext context) {
    final notArrived = availablePersons.where((p) => !p.prisel).toList();
    if (notArrived.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Všichni účastníci již dorazili.'),
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('IntakePersonRow_notArrivedDialog'),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
          title: Row(
            children: [
              const Icon(Icons.people_outline, color: AppColors.primary),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  'Kdo ještě nepřišel (${notArrived.length})',
                  style: Theme.of(dialogContext).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.6,
              maxWidth: 420,
            ),
            child: SizedBox(
              width: double.maxFinite,
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: notArrived.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final person = notArrived[index];
                  final birthDateStr = person.datumNarozeni != null
                      ? DateFormat('dd.MM.yyyy', 'cs_CZ')
                          .format(person.datumNarozeni!)
                      : null;
                  return ListTile(
                    key: Key('IntakePersonRow_notArrivedItem_${person.id}'),
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s,
                      vertical: AppSpacing.xs,
                    ),
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor:
                          Theme.of(context).colorScheme.primaryContainer,
                      child: Text(
                        person.jmeno.isNotEmpty
                            ? person.jmeno[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color:
                              Theme.of(context).colorScheme.onPrimaryContainer,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      '${person.jmeno} ${person.prijmeni}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    subtitle: Text(
                      '${birthDateStr != null ? "$birthDateStr | " : ""}ID: ${person.id}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.greyText,
                          ),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      onPersonSelected(person);
                    },
                  );
                },
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('IntakePersonRow_notArrivedDialog_closeButton'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Zavřít'),
            ),
          ],
        );
      },
    );
  }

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
              selectedPerson: selectedPerson,
            ),
          ),
          if (_total > 0) ...[
            const SizedBox(width: AppSpacing.s),
            _ArrivalProgressBadge(
              arrived: _arrived,
              total: _total,
              isMobile: isMobile,
              onTap: () => _showNotArrivedDialog(context),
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
  final VoidCallback? onTap;

  const _ArrivalProgressBadge({
    required this.arrived,
    required this.total,
    required this.isMobile,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isCompleted = arrived >= total;

    final backgroundColor = isCompleted
        ? AppColors.greenBackground
        : AppColors.blueBackground;
    final borderColor = isCompleted
        ? AppColors.greenBorder
        : AppColors.blueBorderLight;
    final textColor = isCompleted
        ? AppColors.greenText
        : AppColors.blueDark;

    final label = isMobile ? '$arrived / $total' : 'Přišlo: $arrived / $total';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.inputRadius,
        child: Tooltip(
          message: 'Zobrazit nepřišlé účastníky',
          child: Container(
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
          ),
        ),
      ),
    );
  }
}
