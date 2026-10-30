import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/screens2/participant_edit_page.dart';
import 'package:denik_zza/screens2/services/participant_service.dart';
import 'package:denik_zza/screens2/widgets/birthday_badge.dart';
import 'package:denik_zza/screens2/widgets/participant_detail_health_card.dart';
import 'package:denik_zza/screens2/widgets/participant_detail_info_card.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';

class ParticipantDetailPage extends StatefulWidget {
  final MemoryOsoba participant;

  const ParticipantDetailPage({super.key, required this.participant});

  @override
  State<ParticipantDetailPage> createState() => _ParticipantDetailPageState();
}

class _ParticipantDetailPageState extends State<ParticipantDetailPage> {
  final ParticipantService _participantService = ParticipantService();
  bool _isParticipantValid = true;
  late MemoryOsoba _currentParticipant;
  List<MemoryOmezeni> _omezeniList = [];
  List<MemoryLek> _lekyList = [];
  Key _recordsKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    _currentParticipant = widget.participant;
    _validateAndLoad();
  }

  Future<void> _validateAndLoad() async {
    try {
      final participants = await _participantService.getParticipantsByCurrentEvent();
      final isValid = participants.any((p) => p.id == _currentParticipant.id);
      if (!mounted) return;
      setState(() => _isParticipantValid = isValid);
      if (isValid) {
        await _fetchDetails();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isParticipantValid = false);
    }
  }

  Future<void> _fetchDetails() async {
    try {
      final fresh = await _participantService.getParticipantById(_currentParticipant.id);
      final omezeni = await _participantService.getParticipantOmezeni(_currentParticipant.id);
      final leky = await _participantService.getParticipantLeky(_currentParticipant.id);
      if (!mounted) return;
      setState(() {
        _currentParticipant = fresh;
        _omezeniList = omezeni;
        _lekyList = leky;
        _recordsKey = UniqueKey();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nepodařilo se načíst podrobnosti účastníka.')),
      );
    }
  }

  Future<void> _toggleArrival() async {
    final updated = _currentParticipant;
    final newStatus = !updated.prisel;
    updated.prisel = newStatus;

    try {
      await _participantService.updateParticipant(updated);
      if (!mounted) return;
      setState(() {
        _currentParticipant = updated;
      });

      final isFemale = updated.pohlavi == MemoryOsoba.POHLAVI_ZENA;
      final String message;
      final IconData icon;
      final Color iconColor;

      if (newStatus) {
        message = '${updated.jmeno} ${updated.prijmeni} ${isFemale ? 'přišla' : 'přišel'}';
        icon = Icons.check_circle;
        iconColor = Colors.green.shade600;
      } else {
        message = '${updated.jmeno} ${updated.prijmeni} ${isFemale ? 'označena jako nepřišla' : 'označen jako nepřišel'}';
        icon = Icons.info_outline;
        iconColor = Colors.orange.shade600;
      }

      CenterToast.show(context, message, icon: icon, iconColor: iconColor);
    } catch (_) {
      if (!mounted) return;
      CenterToast.show(
        context,
        'Nepodařilo se změnit stav docházky',
        icon: Icons.error_outline,
        iconColor: Colors.red.shade600,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '${_currentParticipant.jmeno} ${_currentParticipant.prijmeni}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_currentParticipant.hasBirthdayToday) ...[
              const SizedBox(width: AppSpacing.s),
              const BirthdayBadge(),
            ],
          ],
        ),
        actions: [
          if (_isParticipantValid)
            IconButton(
              key: const Key('ParticipantDetail_edit_button'),
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final result = await Navigator.of(context).push(
                  NamedPageRoute(
                    routeName: 'ParticipantEditPageScreen',
                    builder: (context) => ParticipantEditPage(participant: _currentParticipant),
                  ),
                );
                if (result == true && context.mounted) {
                  _fetchDetails();
                }
              },
            ),
        ],
      ),
      body: Padding(
        padding: AppSpacing.screenPadding,
        child: ListView(
          key: const Key('ParticipantDetail_scroll_list'),
          children: [
            ParticipantDetailInfoCard(
              participant: _currentParticipant,
              onToggleArrival: _isParticipantValid ? _toggleArrival : null,
            ),
            const SizedBox(height: AppSpacing.s),
            ParticipantDetailHealthCard(omezeniList: _omezeniList, lekyList: _lekyList),
            const SizedBox(height: AppSpacing.m),
            Text(
              'Zdravotní záznamy',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.s),
            RecordListWidget(
              key: _recordsKey,
              participant: _currentParticipant,
              physics: const NeverScrollableScrollPhysics(),
            ),
            const SizedBox(height: AppSpacing.m),
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = AppBreakpoints.isMobile(constraints.maxWidth);
                final newRecordButton = FilledButton.icon(
                  key: const Key('ParticipantDetail_newRecord_button'),
                  onPressed: _isParticipantValid
                      ? () async {
                          final result = await Navigator.of(context).push(
                            NamedPageRoute(
                              routeName: 'NewRecordPageScreen',
                              builder: (context) => NewRecordPage(participant: _currentParticipant),
                            ),
                          );
                          if (result == true && context.mounted) {
                            _fetchDetails();
                          }
                        }
                      : null,
                  icon: const Icon(Icons.add),
                  label: const Text('Nový záznam'),
                );

                final printButton = FilledButton.icon(
                  key: const Key('ParticipantDetail_print_button'),
                  onPressed: _isParticipantValid
                      ? () {
                          final service = PrintCenterService();
                          final controller = PrintCenterController(service);
                          controller.init();
                          Navigator.push(
                            context,
                            NamedPageRoute(
                              routeName: 'PersonAndModeFlowPageScreen',
                              builder: (_) => ChangeNotifierProvider.value(
                                value: controller,
                                child: PersonAndModeFlowPage(initialParticipant: _currentParticipant),
                              ),
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.print),
                  label: const Text('Tisknout záznamy'),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      newRecordButton,
                      const SizedBox(height: AppSpacing.s),
                      printButton,
                    ],
                  );
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    newRecordButton,
                    printButton,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
