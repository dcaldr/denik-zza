import 'package:flutter/material.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/input/temperature_input.dart';
import 'package:denik_zza/screens2/services/participant_service.dart';
import 'package:denik_zza/screens2/widgets/zza_scrollable.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_new_record_layout.dart';

/// A reusable widget for displaying a list of medical records
/// Replaces the old FullZraneniList from /screens folder
class RecordListWidget extends StatefulWidget {
  final MemoryOsoba participant;
  final double? height; // Optional height constraint
  final bool showRefreshButton; // Whether to show refresh button
  final VoidCallback? onRecordAdded; // Callback when a record is added
  final void Function(int count)? onRecordsLoaded; // Callback with record count
  final ScrollPhysics? physics;

  const RecordListWidget({
    super.key,
    required this.participant,
    this.height,
    this.showRefreshButton = false,
    this.onRecordAdded,
    this.onRecordsLoaded,
    this.physics,
  });

  @override
  State<RecordListWidget> createState() => _RecordListWidgetState();
}

class _RecordListWidgetState extends State<RecordListWidget> {
  final ParticipantService _participantService = ParticipantService();
  final ScrollController _scrollController = ScrollController();
  List<MemoryZaznam> _records = [];
  bool _isLoading = false;
  int? _expandedRecordId;
  final Map<int, GlobalKey> _itemKeys = {};

  void _handleItemToggle(int? id) {
    if (id == null) return;
    setState(() {
      if (_expandedRecordId == id) {
        _expandedRecordId = null;
      } else {
        _expandedRecordId = id;
      }
    });

    if (_expandedRecordId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final itemContext = _itemKeys[id]?.currentContext;
        if (itemContext != null) {
          Scrollable.ensureVisible(
            itemContext,
            alignment: NewRecordLayoutConfig.historyCenterAlignment,
            duration: NewRecordLayoutConfig.historyExpandDuration,
            curve: NewRecordLayoutConfig.historyExpandCurve,
          );
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchRecords();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchRecords() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = true;
    });

    try {
      final records = await _participantService
          .getParticipantRecords(widget.participant.id);
      records.sort((a, b) {
        final aTime = a.casZaznamu;
        final bTime = b.casZaznamu;
        if (aTime != null && bTime != null) {
          final cmp = bTime.compareTo(aTime);
          if (cmp != 0) return cmp;
        } else if (aTime == null && bTime != null) {
          return 1;
        } else if (aTime != null && bTime == null) {
          return -1;
        }
        return b.idZaznamu.compareTo(a.idZaznamu);
      });
      if (!mounted) {
        return;
      }
      setState(() {
        _records = records;
        _isLoading = false;
      });
      // Notify parent of record count for header badge
      widget.onRecordsLoaded?.call(_records.length);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nepodařilo se načíst záznamy. Zkuste to znovu.')),
        );
      }
    }
  }

  /// Public method to refresh records from external widgets
  void refreshRecords() {
    _fetchRecords();
    widget.onRecordAdded?.call();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = _buildRecordsList();

    if (!widget.showRefreshButton) {
      if (widget.height != null) {
        return SizedBox(
          height: widget.height,
          width: double.infinity,
          child: content,
        );
      }
      return content;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, // Full width
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showRefreshButton)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Zdravotní záznamy',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: _fetchRecords,
                  tooltip: 'Obnovit záznamy',
                ),
              ],
            ),
          ),
        if (widget.height != null)
          SizedBox(
            height: widget.height,
            width: double.infinity,
            child: content,
          )
        else
          content,
      ],
    );
  }

  Widget _buildRecordsList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_records.isEmpty) {
      final isMobile = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);
      if (isMobile) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
          child: Text(
            'Zatím žádné zdravotní záznamy.',
            style: TextStyle(
              fontStyle: FontStyle.italic,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        );
      }
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            'Zatím žádné zdravotní záznamy.',
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ),
      );
    }

    // Use ZzaScrollable for consistent scroll indicators across the app
    return LayoutBuilder(
      builder: (context, constraints) {
        final compactThreshold = AppBreakpoints.getListHeight(
          context,
          itemCount: 4,
          peekRatio: 0.0,
          dense: true,
        );

        final isCompactHeight = constraints.maxHeight.isFinite &&
            constraints.maxHeight <= compactThreshold;

        return ZzaScrollable(
          controller: _scrollController,
          compactMode: isCompactHeight,
          child: ListView.builder(
            controller: _scrollController,
            // ponytail: shrinkWrap measures all items (O(n)), fine for 1–5 records.
            // Switch to Expanded + drop shrinkWrap if lists grow past ~20.
            shrinkWrap: true, // Important: Allow ListView to size itself
            physics: widget.physics ?? const ClampingScrollPhysics(), // Prevent scrolling conflicts
            itemCount: _records.length,
            itemBuilder: (context, index) {
              final record = _records[index];
              final keyId = record.idZaznamu;
              final itemKey = _itemKeys.putIfAbsent(keyId, () => GlobalKey());
              return RecordListItem(
                key: itemKey,
                record: record,
                isExpanded: _expandedRecordId == record.idZaznamu,
                onToggle: () => _handleItemToggle(record.idZaznamu),
              );
            },
          ),
        );
      },
    );
  }
}

/// Compact, flexible record item - defaults to single line, expands on tap
class RecordListItem extends StatefulWidget {
  final MemoryZaznam record;
  final bool? isExpanded;
  final VoidCallback? onToggle;

  const RecordListItem({
    super.key,
    required this.record,
    this.isExpanded,
    this.onToggle,
  });

  @override
  State<RecordListItem> createState() => _RecordListItemState();
}

class _RecordListItemState extends State<RecordListItem> {
  bool _localExpanded = false;
  bool get _effectiveExpanded => widget.isExpanded ?? _localExpanded;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('NewRecordHistory_toggle_${widget.record.idZaznamu}'),
      onTap: () {
        if (widget.onToggle != null) {
          widget.onToggle!();
        } else {
          if (!mounted) {
            return;
          }
          setState(() {
            _localExpanded = !_localExpanded;
          });
        }
      },
      child: Container(
        key: Key('NewRecordHistory_item_${widget.record.idZaznamu}'),
        margin: const EdgeInsets.symmetric(vertical: 1.0, horizontal: 2.0),
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(color: AppColors.greyBorder, width: 1),
          ),
        ),
        child: _effectiveExpanded ? _buildExpandedView() : _buildCompactView(),
      ),
    );
  }

  /// Compact single-line view: [Time] [Temp] Title - Description...
  Widget _buildCompactView() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Time badge (compact)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.blueBackground,
            borderRadius: BorderRadius.circular(AppRadii.small),
          ),
          child: Text(
            _formatTime(widget.record.casZaznamu),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.blueDark,
            ),
          ),
        ),

        // Temperature badge (compact, conditional)
        if (widget.record.teplota != null) ...[
          const SizedBox(width: 6),
          Container(
            key: Key('RecordListItem_temperatureBadge_${widget.record.idZaznamu}'),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.blueBackground,
              borderRadius: BorderRadius.circular(AppRadii.small),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.thermostat,
                  size: 11,
                  color: AppColors.blueDark,
                ),
                const SizedBox(width: 2),
                Text(
                  TemperatureInput.format(widget.record.teplota),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blueDark,
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(width: 8),

        // Title
        Flexible(
          flex: 2,
          child: Text(
            widget.record.nazev ?? 'Bez nadpisu',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),

        // Separator
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '—',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.greyIcon,
            ),
          ),
        ),

        // Description preview (flex takes remaining space)
        Flexible(
          flex: 3,
          child: Text(
            widget.record.popis ?? '--',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.greyText,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),

        // Print indicator (minimal)
        if (widget.record.isPrinted)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Icon(
              Icons.print,
              size: 14,
              color: AppColors.greenIcon,
            ),
          ),

        // Expand indicator
        Icon(
          Icons.chevron_right,
          size: 16,
          color: AppColors.greyIcon,
        ),
      ],
    );
  }

  /// Expanded multi-line view with full details
  Widget _buildExpandedView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Date and time
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.blueBackground,
                      borderRadius: BorderRadius.circular(AppRadii.medium),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 12,
                          color: AppColors.blueDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_formatDate(widget.record.casZaznamu)} ${_formatTime(widget.record.casZaznamu)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.blueDark,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Temperature badge (expanded, conditional)
                  if (widget.record.teplota != null)
                    Container(
                      key: Key('RecordListItem_expandedTemperatureBadge_${widget.record.idZaznamu}'),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.blueBackground,
                        borderRadius: BorderRadius.circular(AppRadii.medium),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.thermostat,
                            size: 12,
                            color: AppColors.blueDark,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            TemperatureInput.format(widget.record.teplota),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.blueDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 4),

            // Print status
            if (widget.record.isPrinted)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.greenBackground,
                  borderRadius: BorderRadius.circular(AppRadii.small),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.print,
                      size: 12,
                      color: AppColors.greenIcon,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'Vytištěno',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.greenText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            // Collapse indicator
            Icon(
              Icons.expand_less,
              size: 18,
              color: AppColors.greyIcon,
            ),
          ],
        ),

        const SizedBox(height: 8),

        // Title
        Text(
          widget.record.nazev ?? 'Bez nadpisu',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Colors.black87,
          ),
        ),

        const SizedBox(height: 6),

        // Full description
        Text(
          widget.record.popis ?? '--',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.greyText,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) return '--';
    return '${dateTime.day.toString().padLeft(2, '0')}.${dateTime.month.toString().padLeft(2, '0')}.${dateTime.year}';
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return '--:--';
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
