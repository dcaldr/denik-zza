import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_badges.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_bottom_sheet.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_chip_wrap.dart';

class NewRecordHealthInfo extends StatelessWidget {
  final bool isNarrow;
  final List<MemoryOmezeni> omezeniList;
  final List<MemoryLek> lekyList;

  const NewRecordHealthInfo({
    super.key,
    required this.isNarrow,
    required this.omezeniList,
    required this.lekyList,
    bool? isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final split = _splitOmezeni();
    final alergieList = split.alergie;
    final omezeniOnlyList = split.omezeni;
    final sections = _buildSections(
      context,
      alergieList: alergieList,
      omezeniList: omezeniOnlyList,
      lekyList: lekyList,
    );

    final totalItems = sections.fold<int>(0, (sum, s) => sum + s.items.length);
    if (totalItems == 0) {
      return isNarrow ? const SizedBox.shrink() : _buildHealthAllClearIndicator();
    }

    if (isNarrow) {
      return NewRecordHealthBadges(
        criticalCount: sections[0].items.length + sections[1].items.length,
        medCount: sections[2].items.length,
        onTap: () => _showHealthDetailsBottomSheet(context),
      );
    }

    return NewRecordHealthChipWrap(
      sections: sections,
      onShowDetails: () => _showHealthDetailsBottomSheet(context),
      buildChips: (section) =>
          _buildSectionChips(context: context, section: section),
    );
  }

  Widget _buildHealthAllClearIndicator() {
    return Container(
      key: const Key('NewRecordPage_health_all_clear'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.greenBackground,
        borderRadius: BorderRadius.circular(AppRadii.small),
        border: Border.all(color: AppColors.greenBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline, size: 14, color: AppColors.greenIcon),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Bez omezení',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.greenText,
            ),
          ),
        ],
      ),
    );
  }

  void _showHealthDetailsBottomSheet(BuildContext context) {
    final split = _splitOmezeni();
    final sections = _buildSections(
      context,
      alergieList: split.alergie,
      omezeniList: split.omezeni,
      lekyList: lekyList,
    );

    NewRecordHealthBottomSheet.show(
      context,
      sections: sections,
      isDesktop: !isNarrow,
      buildChip: (section, text, maxChars) => _buildHealthChip(
        context: context,
        icon: null,
        iconColor: section.iconColor,
        backgroundColor: section.backgroundColor,
        text: text,
        maxChars: maxChars,
        showCopyButton: false,
        onTap: null,
      ),
    );
  }

  ({List<MemoryOmezeni> alergie, List<MemoryOmezeni> omezeni}) _splitOmezeni() => (
        alergie: omezeniList.where((o) => o.typOmezeni == 2).toList(),
        omezeni: omezeniList.where((o) => o.typOmezeni == 1).toList(),
      );

  List<NewRecordHealthSectionData> _buildSections(
    BuildContext context, {
    required List<MemoryOmezeni> alergieList,
    required List<MemoryOmezeni> omezeniList,
    required List<MemoryLek> lekyList,
  }) {
    List<String> clean(Iterable<String> items) =>
        items.map((i) => i.trim()).where((i) => i.isNotEmpty).toList();
    final scheme = Theme.of(context).colorScheme;

    return [
      NewRecordHealthSectionData(
        label: 'Alergie',
        icon: Icons.warning_amber,
        iconColor: scheme.error,
        backgroundColor: scheme.errorContainer,
        items: clean(alergieList.map((i) => i.omezeni)),
      ),
      NewRecordHealthSectionData(
        label: 'Omezení',
        icon: Icons.block,
        iconColor: scheme.secondary,
        backgroundColor: scheme.secondaryContainer,
        items: clean(omezeniList.map((i) => i.omezeni)),
      ),
      NewRecordHealthSectionData(
        label: 'Léky',
        icon: Icons.medication,
        iconColor: scheme.primary,
        backgroundColor: scheme.primaryContainer,
        items: clean(lekyList.map((l) => l.nazev)),
      ),
    ];
  }

  List<Widget> _buildSectionChips({
    required BuildContext context,
    required NewRecordHealthSectionData section,
  }) {
    return section.items
        .map(
          (text) => _buildHealthChip(
            context: context,
            icon: section.icon,
            iconColor: section.iconColor,
            backgroundColor: section.backgroundColor,
            text: text,
          ),
        )
        .toList();
  }

  static void _defaultTapAction() {}

  Widget _buildHealthChip({
    required BuildContext context,
    IconData? icon,
    required Color iconColor,
    required Color backgroundColor,
    required String text,
    int maxChars = 25,
    bool showCopyButton = false,
    VoidCallback? onTap = _defaultTapAction,
  }) {
    final normalized = text.trim();
    if (normalized.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDetailed = maxChars > 500;
    final truncated = normalized.length > maxChars;
    final displayText =
        truncated ? '${normalized.substring(0, maxChars)}...' : normalized;
    final handleTap = identical(onTap, _defaultTapAction)
        ? () => _showHealthDetailsBottomSheet(context)
        : onTap;

    return Tooltip(
      message: normalized,
      waitDuration: const Duration(milliseconds: 300),
      child: InkWell(
        onTap: handleTap,
        borderRadius: BorderRadius.circular(AppRadii.small),
        child: Container(
          constraints: isDetailed ? const BoxConstraints(maxWidth: 480) : null,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(AppRadii.small),
            border: Border.all(color: AppColors.greyBorder, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: iconColor),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  displayText,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.greyIcon,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow:
                      isDetailed ? TextOverflow.visible : TextOverflow.ellipsis,
                ),
              ),
              if (showCopyButton) ...[
                const SizedBox(width: AppSpacing.xs),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: normalized));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Zkopírováno do schránky'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(2.0),
                    child: Icon(Icons.copy, size: 12, color: AppColors.greyText),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
