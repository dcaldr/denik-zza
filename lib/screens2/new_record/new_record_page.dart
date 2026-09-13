import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_new_record_layout.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/input/temperature_input.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_action_buttons.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_body_layout.dart';
import 'package:denik_zza/screens2/new_record/new_record_scroll_strategy.dart';
import 'package:denik_zza/screens2/services/record_service.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/new_record/new_record_date_time.dart';
import 'package:denik_zza/screens2/new_record/new_record_page_dialogs.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/screens2/participant_edit_page.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';

/// Enhanced new record page that matches the old system functionality
/// but with improved architecture and validation
///
/// ## TODO: Features pending implementation
///
/// ### Printing (print_ops2/ integration)
/// **Status:** ✅ IMPLEMENTED
/// - [x] Print buttons enabled when participant selected
/// - [x] Navigate to PersonAndModeFlowPage with pre-selected participant
/// - [x] Support both full print and append print modes
/// - [x] PrintCenter handles all PDF generation and printing logic
///
/// ### File Viewer (způsobilost documents)
/// **Status:** ✅ IMPLEMENTED
/// - [x] Wired to FileViewerScreen
/// - [x] Uses potvrzeniPath field from MemoryOsoba
/// - [x] Opens JPG/PDF viewer for způsobilost documents
/// - [x] Handles missing file paths gracefully
///
/// ### Health Data Entry (real data workflow)
/// **Status:** Larger scope feature - requires new UI
/// - Current: Health data DISPLAY works (loads from database correctly)
/// - Missing: UI forms for adding/editing omezení, alergie, léky
/// - Note: DevMockDataBadge shown because dev environment uses mock data, not because UI uses mocks
/// - Requires: New screens/dialogs for health data CRUD operations
class NewRecordPage extends StatefulWidget {
  final MemoryOsoba? participant;

  const NewRecordPage({super.key, this.participant});

  @override
  NewRecordPageState createState() => NewRecordPageState();
}

class NewRecordPageState extends State<NewRecordPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _temperatureController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _poznamkaController = TextEditingController();
  final _recordService = RecordService();
  final _headerKey = GlobalKey();
  final _historyHeaderKey = GlobalKey();
  final _formContainerKey = GlobalKey();

  bool _isSaving = false;
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  int _refreshCounter = 0; // For forcing widget refresh
  MemoryOsoba? _selectedParticipant;
  bool _hasUnsavedChanges = false;
  bool _showBirthdateInline = false;
  List<MemoryOsoba> _availableParticipants = [];
  double? _headerHeight;
  double? _historyHeaderHeight;
  double? _formHeight;

  // Health info loaded separately
  List<MemoryOmezeni> _omezeniList = [];
  List<MemoryLek> _lekyList = [];
  int _recordCount = 0; // Count of participant's records for header badge

  @override
  void initState() {
    super.initState();
    _selectedParticipant = widget.participant;

    // Load participant's health data if participant was provided
    if (_selectedParticipant != null) {
      _poznamkaController.text = _selectedParticipant!.poznamka ?? '';
      _loadParticipantHealthData(_selectedParticipant!.id);
    }

    // Track unsaved changes
    _titleController.addListener(_trackChanges);
    _temperatureController.addListener(_trackChanges);
    _descriptionController.addListener(_trackChanges);
    _poznamkaController.addListener(_trackChanges);

    // Load available participants
    _loadAvailableParticipants();

    // If no participant provided, search interface will be shown automatically
  }

  void _trackChanges() {
    setState(() {
      _hasUnsavedChanges = _titleController.text.trim().isNotEmpty ||
          _temperatureController.text.trim().isNotEmpty ||
          _descriptionController.text.trim().isNotEmpty ||
          _poznamkaController.text.trim().isNotEmpty;
    });
  }

  Future<void> _loadAvailableParticipants() async {
    try {
      // Always resolve DB via the wrapper so tests/dev can inject memory DB
      final database = DatabaseWrapper.getDatabase();
      final participants =
          await database.watchParticipantsByCurrentEvent().first;
      if (!mounted) return;
      setState(() {
        _availableParticipants = participants;
      });
    } catch (e, st) {
      // Handle error but log for diagnostics
      AppLogger.l.e('Error loading participants', error: e, stackTrace: st);
    }
  }

  void _onParticipantSelected(MemoryOsoba participant) async {
    // Guard against accidental data override
    if (_selectedParticipant != null && _hasUnsavedChanges) {
      final confirmed =
          await NewRecordPageDialogs.confirmParticipantChange(context);
      if (confirmed != true) return; // User cancelled the change
    }

    setState(() {
      _selectedParticipant = participant;
      _refreshCounter++;

      // Clear form when switching participants
      _titleController.clear();
      _temperatureController.clear();
      _descriptionController.clear();

      // Load participant's poznámka into the field
      _poznamkaController.text = participant.poznamka ?? '';

      // Only clear timestamp if there were unsaved changes
      // Preserve manually set timestamps when no unsaved changes exist
      if (_hasUnsavedChanges) {
        _selectedDate = null;
        _selectedTime = null;
      }

      // Reset unsaved changes flag since we're starting fresh with new participant
      _hasUnsavedChanges = false;
      _showBirthdateInline = false;
    });

    // Load health data for new participant
    _loadParticipantHealthData(participant.id);
  }

  void _onRefresh() {
    _loadAvailableParticipants();
  }

  void _updateMeasuredHeights() {
    final headerBox =
        _headerKey.currentContext?.findRenderObject() as RenderBox?;
    final historyHeaderBox =
        _historyHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    final formBox =
        _formContainerKey.currentContext?.findRenderObject() as RenderBox?;

    final nextHeaderHeight = headerBox?.size.height;
    final nextHistoryHeaderHeight = historyHeaderBox?.size.height;
    final nextFormHeight = formBox?.size.height;

    if (nextHeaderHeight != _headerHeight ||
        nextHistoryHeaderHeight != _historyHeaderHeight ||
        nextFormHeight != _formHeight) {
      setState(() {
        _headerHeight = nextHeaderHeight;
        _historyHeaderHeight = nextHistoryHeaderHeight;
        _formHeight = nextFormHeight;
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _temperatureController.dispose();
    _descriptionController.dispose();
    _poznamkaController.dispose();
    super.dispose();
  }

  /// Loads health data for selected participant
  Future<void> _loadParticipantHealthData(int participantId) async {
    try {
      final database = DatabaseWrapper.getDatabase();
      final results = await Future.wait([
        database.getOmezeniByParticipantID(participantId),
        database.getLekyByParticipantID(participantId),
      ]);
      
      if (!mounted) return;

      setState(() {
        _omezeniList = results[0] as List<MemoryOmezeni>;
        _lekyList = results[1] as List<MemoryLek>;
      });
    } catch (e, st) {
      AppLogger.l.w(
        'Failed to load health data for participant $participantId',
        error: e,
        stackTrace: st,
      );
    }
  }

  /// Formats age display with hover/click for full birthdate
  String _formatAge() {
    final age = _selectedParticipant?.age;
    return age != null ? ', $age let' : '';
  }

  String _formatBirthdateInline() {
    final birthDate = _selectedParticipant?.datumNarozeni;
    if (birthDate == null || !_showBirthdateInline) return '';
    final dd = birthDate.day.toString().padLeft(2, '0');
    final mm = birthDate.month.toString().padLeft(2, '0');
    final yyyy = birthDate.year.toString();
    return ' ($dd.$mm.$yyyy)';
  }


  /// Check if způsobilost document is available
  bool _hasZpusobilostDocument() {
    return _selectedParticipant?.potvrzeniPath != null &&
        _selectedParticipant!.potvrzeniPath!.isNotEmpty;
  }

  /// Builds způsobilost document button
  Widget _buildZpusobilostButton() {
    final hasDocument = _hasZpusobilostDocument();
    final tooltip = hasDocument
        ? 'Zobrazit dokument způsobilosti'
        : 'Dokument způsobilosti nebyl nahrán';

    return Tooltip(
      message: tooltip,
      child: IconButton(
        key: const Key('NewRecordPage_zpusobilost_button'),
        icon: const Icon(Icons.description_outlined),
        iconSize: 20,
        onPressed: hasDocument
            ? () => NewRecordPageDialogs.showZpusobilostDocument(
                  context: context,
                  filePath: _selectedParticipant?.potvrzeniPath,
                )
            : null,
        color: hasDocument
            ? Theme.of(context).colorScheme.secondary
            : Theme.of(context).disabledColor,
        // Removed styleFrom override to use theme styling
      ),
    );
  }

  /// Check if printing is available (participant must be selected)
  bool _canPrint() {
    return _selectedParticipant != null;
  }

  /// Print full record (navigate to PrintCenter with full mode)
  Future<void> _printFullRecord() async {
    _openPrintFlow(PrintMode.full);
  }

  /// Print append mode (navigate to PrintCenter with append mode)
  Future<void> _printAppendRecord() async {
    _openPrintFlow(PrintMode.append);
  }

  Future<void> _openPrintFlow(PrintMode mode) async {
    if (_selectedParticipant == null || !mounted) return;

    if (_hasUnsavedChanges) {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Neuložený záznam'),
          content: const Text(
              'Máte rozepsaný záznam úrazu. Chcete jej před přechodem k tisku uložit?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Zrušit'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Zahodit a tisknout'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Uložit a tisknout'),
            ),
          ],
        ),
      );

      if (shouldSave == null || !mounted) return;

      if (shouldSave == true) {
        await _saveRecord();
        if (_hasUnsavedChanges || !mounted) return;
      } else {
        for (final c in [_titleController, _temperatureController, _descriptionController]) {
          c.clear();
        }
        _poznamkaController.text = _selectedParticipant?.poznamka ?? '';
        setState(() {
          _hasUnsavedChanges = false;
        });
      }
    }

    if (!mounted) return;

    Navigator.push(
      context,
      NamedPageRoute(
        routeName: 'PersonAndModeFlowPageScreen',
        builder: (_) => ChangeNotifierProvider(
          create: (_) {
            final ctrl = PrintCenterController(PrintCenterService());
            ctrl.init();
            return ctrl;
          },
          child: PersonAndModeFlowPage(
            initialParticipant: _selectedParticipant,
            initialMode: mode,
          ),
        ),
      ),
    );
  }

  /// Combined date and time picker (better UX than separate pickers)
  Future<void> _selectDateTime() async {
    final selection = await NewRecordDateTimeHelper.pickDateTime(
      context: context,
      initialDate: _selectedDate,
      initialTime: _selectedTime,
    );

    if (!mounted || selection == null) return;

    setState(() {
      _selectedTime = selection.time;
      _selectedDate = selection.date;
    });
  }

  /// Test-friendly method for setting date and time directly
  /// This should only be used in test environments
  void setCustomDateTimeForTesting(DateTime dateTime) {
    if (mounted) {
      setState(() {
        _selectedDate = dateTime;
        _selectedTime = TimeOfDay.fromDateTime(dateTime);
      });
    }
  }


  Future<void> _saveRecord() async {
    if (_isSaving) return;
    if (_selectedParticipant == null) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Nejprve vyberte účastníka'),
          backgroundColor: AppColors.orangeBackground,
        ),
      );
      return;
    }

    if (_formKey.currentState!.validate()) {
      setState(() {
        _isSaving = true;
      });

      // Use validation from service
      final validationError = RecordService.validateRecord(
        title: _titleController.text,
        description: _descriptionController.text,
      );

      if (validationError != null) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.removeCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(content: Text(validationError)),
        );
        setState(() {
          _isSaving = false;
        });
        return;
      }

      final newRecord = MemoryZaznam.fullNamed(
        nazev: _titleController.text.trim(),
        popis: _descriptionController.text.trim(),
        idPacient: _selectedParticipant!.id,
        idZaznamu: -1, // DB will assign ID
        casZaznamu: NewRecordDateTimeHelper.getFinalDateTime(
          selectedDate: _selectedDate,
          selectedTime: _selectedTime,
        ),
        isPrinted: false,
        idAuthor: 1, // Assuming a logged-in user with ID 1
        poznamka: null,
        teplota: TemperatureInput.parseOptional(_temperatureController.text),
        obrazekPath: null,
      );

      try {
        final db = DatabaseWrapper.getDatabase();
        await db.transaction(() async {
          await _recordService.addRecord(newRecord);

          // Update participant's poznámka if it changed
          if (_selectedParticipant!.poznamka != _poznamkaController.text.trim()) {
            _selectedParticipant!.poznamka = _poznamkaController.text.trim();
            final updateResult = await db.setNoteValue(
              _selectedParticipant!.id,
              _poznamkaController.text.trim(),
            );
            if (!updateResult) {
              throw Exception('Failed to update participant note in transaction');
            }
          }
        });

        if (!mounted) {
          return;
        }

        // Refresh the record list by triggering a rebuild
        setState(() {
          _refreshCounter++;
        });

        // Clear the form after successful save, but keep custom timestamp as tests expect it preserved
        _titleController.clear();
        _temperatureController.clear();
        _descriptionController.clear();
        // Don't clear poznámka - it stays with the participant
        setState(() {
          // Do not reset _selectedDate/_selectedTime to preserve manually set timestamp in UI
          _hasUnsavedChanges = false; // Reset unsaved changes flag
        });

        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          messenger.removeCurrentSnackBar();
          messenger.showSnackBar(
            const SnackBar(
                content: Text('Záznam úrazu byl úspěšně uložen do deníku!')),
          );
        }
      } catch (e, st) {
        AppLogger.l.e('Failed to save new record', error: e, stackTrace: st);
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          messenger.removeCurrentSnackBar();
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Nepodařilo se uložit záznam úrazu. Zkuste to znovu.'),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isSaving = false;
          });
        }
      }
    }
  }

  void _cancelAndReturn() async {
    if (_hasUnsavedChanges) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Neuložené změny'),
          content: const Text('Máte neuložené změny. Opravdu chcete odejít?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Zrušit'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orangeBackground,
              ),
              child: const Text('Odejít'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }


  @override
  Widget build(BuildContext context) {
    final isNarrow = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);
    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Neuložené změny'),
            content: const Text('Máte neuložené změny. Opravdu chcete odejít?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Zrušit'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.orangeBackground,
                ),
                child: const Text('Odejít'),
              ),
            ],
          ),
        );
        if (shouldPop == true && context.mounted) {
          Navigator.of(context).pop(false);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: const Text('Nový záznam úrazu'),
        // Removed disabled edit button and placeholder info button for cleaner interface
      ),
      drawer: const AppDrawer(),
      bottomNavigationBar: isNarrow
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.xl,
                  right: AppSpacing.xl,
                  bottom: AppSpacing.xl,
                ),
                child: NewRecordActionButtons(
                  isCompact: AppBreakpoints.isCompactHeight(
                    MediaQuery.sizeOf(context).height,
                  ),
                  isNarrow: false,
                  isSaving: _isSaving,
                  onSave: _selectedParticipant == null ? null : _saveRecord,
                  onCancel: _cancelAndReturn,
                ),
              ),
            ),

      body: LayoutBuilder(
        builder: (context, constraints) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _updateMeasuredHeights());

          // Use centralized breakpoint instead of magic number.
          // See AppBreakpoints for all responsive thresholds.
          final isCompact =
              AppBreakpoints.isCompactHeight(constraints.maxHeight);
          final isNarrow = AppBreakpoints.isMobile(constraints.maxWidth);
          final spacing = isCompact
              ? NewRecordLayoutConfig.spacingCompact
              : NewRecordLayoutConfig.spacingRegular;

          final estimatedHistoryHeaderHeight = isCompact
              ? (AppSpacing.m + AppSpacing.s)
              : (AppSpacing.l + AppSpacing.s);
          final historyHeaderHeight =
              _historyHeaderHeight ?? estimatedHistoryHeaderHeight;

          final scrollMetrics = NewRecordScrollStrategy.compute(
            context: context,
            constraints: constraints,
            spacing: spacing,
            historyHeaderHeight: historyHeaderHeight,
            recordCount: _recordCount,
            headerHeight: _headerHeight,
            formHeight: _formHeight,
            isNarrow: isNarrow,
            isCompactHeight: isCompact,
          );

          if (NewRecordLayoutConfig.enableLayoutDiagnostics) {
            AppLogger.l.i(
              'NewRecord layout: maxH=${constraints.maxHeight.toStringAsFixed(1)} '
              'header=${_headerHeight?.toStringAsFixed(1)} '
              'form=${_formHeight?.toStringAsFixed(1)} '
              'minHistory=${scrollMetrics.minHistoryHeight.toStringAsFixed(1)} '
              'usePageScroll=${scrollMetrics.shouldUsePageScroll}',
            );
          }

            final participantSubtitle = _selectedParticipant != null
              ? '${_selectedParticipant!.jmeno} ${_selectedParticipant!.prijmeni}${_formatAge()}${_formatBirthdateInline()}'
              : 'Vyberte účastníka...';
          return NewRecordBodyLayout(
            isCompact: isCompact,
            isNarrow: isNarrow,
            spacing: spacing,
            scrollMetrics: scrollMetrics,
            participantSubtitle: participantSubtitle,
            hasParticipant: _selectedParticipant != null,
            hasUnsavedChanges: _hasUnsavedChanges,
            showBirthdateInfo: _selectedParticipant?.datumNarozeni != null,
            isParticipantSelected: _selectedParticipant != null,
            availableParticipants: _availableParticipants,
            omezeniList: _omezeniList,
            lekyList: _lekyList,
            selectedParticipant: _selectedParticipant,
            recordCount: _recordCount,
            refreshCounter: _refreshCounter,
            headerKey: _headerKey,
            historyHeaderKey: _historyHeaderKey,
            formContainerKey: _formContainerKey,
            formKey: _formKey,
            titleController: _titleController,
            temperatureController: _temperatureController,
            descriptionController: _descriptionController,
            poznamkaController: _poznamkaController,
            dateTimeLabel: NewRecordDateTimeHelper.formatSelectedDateTime(
              selectedDate: _selectedDate,
              selectedTime: _selectedTime,
            ),
            onSelectDateTime:
                _selectedParticipant != null ? _selectDateTime : null,
            showDateTimeReset: _selectedDate != null || _selectedTime != null,
            onResetDateTime: () {
              setState(() {
                _selectedDate = null;
                _selectedTime = null;
              });
            },
            onPrintFull: _canPrint() ? _printFullRecord : null,
            onPrintAppend: _canPrint() ? _printAppendRecord : null,
            zpusobilostButton:
                _selectedParticipant != null ? _buildZpusobilostButton() : null,
            onShowPoznamka: () => NewRecordPageDialogs.showPoznamkaBottomSheet(
              context: context,
              poznamkaController: _poznamkaController,
            ),
            titleValidator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Prosím zadejte nadpis';
              }
              if (value.length > 200) {
                return 'Nadpis nesmí být delší než 200 znaků';
              }
              return null;
            },
            temperatureValidator: TemperatureInput.validateOptional,
            descriptionValidator: (value) {
              if (value != null && value.length > 1024) {
                return 'Popis nesmí být delší než 1024 znaků';
              }
              return null;
            },
            isSaving: _isSaving,
            onSave: _selectedParticipant == null ? null : _saveRecord,
            onCancel: _cancelAndReturn,
            onRefresh: _onRefresh,
            onParticipantSelected: _onParticipantSelected,
            onParticipantTapped: (MemoryOsoba p) async {
              // Navigate to participant edit page
              await Navigator.push(
                context,
                NamedPageRoute(
                  routeName: 'ParticipantEditPageScreen',
                  builder: (_) => ParticipantEditPage(participant: p),
                ),
              );
              _refreshParticipantData();
            },
            onBirthdateInfo: () {
              final birthDate = _selectedParticipant?.datumNarozeni;
              if (birthDate == null) return;
              setState(() {
                _showBirthdateInline = !_showBirthdateInline;
              });
              NewRecordPageDialogs.showBirthdateInfo(
                context: context,
                birthDate: birthDate,
              );
            },
            onRecordsLoaded: (count) {
              if (mounted && _recordCount != count) {
                setState(() => _recordCount = count);
              }
            },
          );
        },
      ), // Close LayoutBuilder
    ), // Close Scaffold
    ); // Close PopScope
  }

  Future<void> _refreshParticipantData() async {
    if (_selectedParticipant != null) {
      final db = DatabaseWrapper.getDatabase();
      final fresh = await db.getOsobaById(_selectedParticipant!.id);
      if (mounted) {
        setState(() {
          _selectedParticipant = fresh;
          _poznamkaController.text = fresh.poznamka ?? '';
          _refreshCounter++;
        });
      }
    }
  }

}
