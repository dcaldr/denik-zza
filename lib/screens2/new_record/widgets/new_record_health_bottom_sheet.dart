import 'package:flutter/material.dart';

import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

class NewRecordHealthSectionData {
  final String label;
  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final List<String> items;

  const NewRecordHealthSectionData({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.items,
  });
}

class NewRecordHealthBottomSheet extends StatelessWidget {
  final List<NewRecordHealthSectionData> sections;
  final Widget Function(NewRecordHealthSectionData data, String text, int maxChars)
      buildChip;
  final bool isDesktop;

  const NewRecordHealthBottomSheet({
    super.key,
    required this.sections,
    required this.buildChip,
    this.isDesktop = false,
  });

  static Future<void> show(
    BuildContext context, {
    required List<NewRecordHealthSectionData> sections,
    required bool isDesktop,
    required Widget Function(
      NewRecordHealthSectionData data,
      String text,
      int maxChars,
    ) buildChip,
  }) {
    if (isDesktop) {
      return showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.large),
          ),
          child: NewRecordHealthBottomSheet(
            sections: sections,
            buildChip: buildChip,
            isDesktop: true,
          ),
        ),
      );
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.large)),
      ),
      builder: (ctx) => NewRecordHealthBottomSheet(
        sections: sections,
        buildChip: buildChip,
        isDesktop: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasAnyItems = sections.any((section) => section.items.isNotEmpty);
    final screenHeight = MediaQuery.of(context).size.height;

    final content = SelectionArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: isDesktop ? 550 : screenHeight * 0.85,
          maxWidth: isDesktop ? 550 : double.infinity,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isDesktop)
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpacing.l),
                    decoration: BoxDecoration(
                      color: AppColors.greyBorderDark,
                      borderRadius: BorderRadius.circular(AppRadii.small),
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Zdravotní údaje',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.greyIcon,
                    ),
                  ),
                  IconButton(
                    key: const Key('HealthDetailsModal_close_button'),
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Zavřít',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
              if (!hasAnyItems)
                Text(
                  'Nejsou zadány žádné údaje.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.greyText,
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final section in sections)
                          if (section.items.isNotEmpty) ...[
                            _HealthSectionHeader(
                              icon: section.icon,
                              iconColor: section.iconColor,
                              label: section.label,
                            ),
                            const SizedBox(height: AppSpacing.s),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: section.items
                                  .map((text) => buildChip(section, text, 9999))
                                  .toList(),
                            ),
                            const SizedBox(height: AppSpacing.m),
                          ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ),
      ),
    );

    if (isDesktop) {
      return content;
    }
    return SafeArea(child: content);
  }
}

class _HealthSectionHeader extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _HealthSectionHeader({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.greyIcon,
          ),
        ),
      ],
    );
  }
}
