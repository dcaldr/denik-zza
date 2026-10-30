import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';

class ParticipantDetailInfoCard extends StatelessWidget {
  final MemoryOsoba participant;
  final VoidCallback? onToggleArrival;

  const ParticipantDetailInfoCard({
    super.key,
    required this.participant,
    this.onToggleArrival,
  });

  String _formatBirthDate(DateTime? date) {
    if (date == null) return 'Neuvedeno';
    return DateFormat('dd.MM.yyyy', 'cs_CZ').format(date);
  }

  void _copyToClipboard(BuildContext context, String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    CenterToast.show(context, 'Zkopírováno: $value');
  }

  @override
  Widget build(BuildContext context) {
    final gender = participant.pohlavi == MemoryOsoba.POHLAVI_MUZ
        ? 'Muž'
        : (participant.pohlavi == MemoryOsoba.POHLAVI_ZENA ? 'Žena' : 'Neuvedeno');

    return Card(
      child: Padding(
        padding: AppSpacing.containerPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Osobní údaje',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: AppSpacing.s),
            _buildRow(context, 'Datum narození:', _formatBirthDate(participant.datumNarozeni)),
            _buildRow(context, 'Pohlaví:', gender),
            _buildRow(context, 'Adresa:', participant.adresa ?? 'Neuvedeno'),
            _buildRow(context, 'Pojišťovna:', participant.zdravotniPojistovna ?? 'Neuvedeno'),
            _buildCopyableRow(
              context,
              'Rodné číslo:',
              participant.cisloPojisteni,
              copyKey: const Key('ParticipantDetail_copy_cisloPojisteni'),
            ),
            _buildCopyableRow(
              context,
              'Telefon rodiče:',
              participant.telefonRodice,
              copyKey: const Key('ParticipantDetail_copy_telefon'),
            ),
            const Divider(height: AppSpacing.m),
            _buildRow(
              context,
              'Bezinfekčnost:',
              participant.bezinfekcnost == true ? 'Ano' : 'Ne',
            ),
            _buildRow(
              context,
              'Způsobilost:',
              participant.zpusobilost == true ? 'Ano' : 'Ne',
            ),
            _buildArrivalRow(context),
          ],
        ),
      ),
    );
  }

  Widget _buildArrivalRow(BuildContext context) {
    final isArrived = participant.prisel;
    final isFemale = participant.pohlavi == MemoryOsoba.POHLAVI_ZENA;
    final statusText = isArrived
        ? (isFemale ? 'Přítomna' : 'Přítomen')
        : (isFemale ? 'Zatím nedorazila' : 'Zatím nedorazil');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Docházka:', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(width: AppSpacing.s),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    statusText,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: isArrived ? Colors.green.shade800 : Colors.orange.shade900,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                if (onToggleArrival != null) ...[
                  const SizedBox(width: AppSpacing.s),
                  TextButton(
                    key: const Key('ParticipantDetail_toggleArrival_button'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onToggleArrival,
                    child: Text(
                      isArrived ? 'Změnit' : 'Označit příchod',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(width: AppSpacing.s),
          Flexible(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyLarge,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCopyableRow(
    BuildContext context,
    String label,
    String? value, {
    required Key copyKey,
  }) {
    final textValue = (value == null || value.trim().isEmpty) ? 'Neuvedeno' : value.trim();
    final canCopy = textValue != 'Neuvedeno';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(width: AppSpacing.s),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    textValue,
                    style: Theme.of(context).textTheme.bodyLarge,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
                if (canCopy) ...[
                  const SizedBox(width: AppSpacing.xs),
                  IconButton(
                    key: copyKey,
                    icon: const Icon(Icons.copy, size: 16),
                    color: AppColors.greyIcon,
                    tooltip: 'Kopírovat',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => _copyToClipboard(context, textValue, label),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
