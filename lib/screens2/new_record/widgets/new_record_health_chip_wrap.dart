import 'package:flutter/material.dart';

import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_bottom_sheet.dart';

class NewRecordHealthChipWrap extends StatelessWidget {
  final List<NewRecordHealthSectionData> sections;
  final List<Widget> Function(
    NewRecordHealthSectionData section,
    int maxChars,
  ) buildChips;
  final VoidCallback onShowDetails;
  final int maxVisibleItems;

  const NewRecordHealthChipWrap({
    super.key,
    required this.sections,
    required this.buildChips,
    required this.onShowDetails,
    this.maxVisibleItems = 3,
  });

  @override
  Widget build(BuildContext context) {
    final allHealthChips = <Widget>[
      for (final section in sections) ...buildChips(section, 25),
    ];

    final totalItems = allHealthChips.length;
    final shouldShowMoreButton = totalItems > maxVisibleItems;
    final visibleChips = shouldShowMoreButton
        ? allHealthChips.take(maxVisibleItems).toList()
        : allHealthChips;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final chip in visibleChips) ...[
          Flexible(child: chip),
          const SizedBox(width: AppSpacing.xs),
        ],
        if (shouldShowMoreButton)
          _buildMoreButton(
            hiddenCount: totalItems - maxVisibleItems,
          ),
      ],
    );
  }

  Widget _buildMoreButton({required int hiddenCount}) {
    return InkWell(
      key: const Key('NewRecordPage_health_info_toggle'),
      onTap: onShowDetails,
      borderRadius: BorderRadius.circular(AppRadii.small),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.greyBackgroundMedium,
          borderRadius: BorderRadius.circular(AppRadii.small),
          border: Border.all(color: AppColors.greyBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.more_horiz,
              size: 14,
              color: AppColors.greyText,
            ),
            const SizedBox(width: 2),
            Text(
              '+$hiddenCount dalších',
              style: TextStyle(
                fontSize: 10,
                color: AppColors.greyText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
