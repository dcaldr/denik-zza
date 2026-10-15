

import 'package:flutter/material.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/widgets/count_badge.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';

class NewRecordHistorySection extends StatelessWidget {
  final bool isCompact;
  final bool isExpanded;
  final int recordCount;
  final GlobalKey historyHeaderKey;
  final MemoryOsoba? selectedParticipant;
  final ScrollPhysics? physics;
  final int refreshCounter;
  final void Function(int count)? onRecordsLoaded;

  const NewRecordHistorySection({
    super.key,
    required this.isCompact,
    this.isExpanded = false,
    required this.recordCount,
    required this.historyHeaderKey,
    required this.selectedParticipant,
    required this.refreshCounter,
    required this.onRecordsLoaded,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    final Widget historyList = selectedParticipant != null
        ? RecordListWidget(
            key: ValueKey(refreshCounter),
            participant: selectedParticipant!,
            onRecordsLoaded: onRecordsLoaded,
            physics: physics,
          )
        : Padding(
            padding: EdgeInsets.symmetric(
              vertical: isCompact ? 8.0 : 12.0,
              horizontal: 16.0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.history,
                  size: isCompact ? 14 : 16,
                  color: AppColors.greyTextLight,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Historie úrazů se zobrazí po výběru účastníka',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isCompact ? 11 : 12,
                      color: AppColors.greyText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );

    final Widget historyContent = isExpanded
        ? Flexible(
            fit: FlexFit.loose,
            child: historyList,
          )
        : historyList;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.greyBackground,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: AppColors.greyBorder, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            key: historyHeaderKey,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 8.0 : 12.0,
              vertical: isCompact ? 6.0 : 8.0,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.history,
                  color: AppColors.greyText,
                  size: isCompact ? 12 : 14,
                ),
                SizedBox(width: isCompact ? 4 : 6),
                Text(
                  'Historie úrazů',
                  style: TextStyle(
                    fontSize: isCompact ? 10 : 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.greyIcon,
                  ),
                ),
                if (recordCount > 0) ...[
                  const SizedBox(width: 6),
                  CountBadge(
                    count: recordCount,
                    isCompact: isCompact,
                  ),
                ],
              ],
            ),
          ),
          historyContent,
          if (selectedParticipant == null) const SizedBox(height: 8),
        ],
      ),
    );
  }
}
