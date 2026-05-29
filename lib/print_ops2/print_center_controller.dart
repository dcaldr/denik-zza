import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/utils/record_sort_utils.dart';
import 'package:denik_zza/print_ops2/models/append_analysis.dart';
import 'print_center_service.dart';
import 'generate_pdf_template.dart';
import 'pdf_fonts.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/shared/safe_change_notifier.dart';

/// Runs [work] on a background Isolate in production/integration modes
/// (keeps UI responsive), or synchronously in test mode (prevents
/// un-cancellable Isolate futures from blocking test teardown).
///
/// Integration tests still exercise the full Isolate path because they
/// use [DatabaseMode.integrationTest], not [DatabaseMode.testing].
///
/// For integration tests: registers/deregisters work with the test resource
/// manager so teardown can track pending PDF jobs and wait/timeout gracefully.
// Track active PDF isolate/count for diagnostics during teardown.
int _activePdfIsolates = 0;

Future<T> _runPdfWork<T>(
  Future<T> Function() work, {
  required String jobName,
  String? description,
}) async {
  if (DatabaseWrapper.getCurrentMode() == DatabaseMode.testing) {
    return await work();
  }

  _activePdfIsolates++;
  
  // Register with test resource manager if in integration test mode
  String? jobId;
  if (DatabaseWrapper.getCurrentMode() == DatabaseMode.integrationTest) {
    try {
      // Dynamically import to avoid dependency on integration_test in production
      // This is called only in test mode, so the import is safe
      jobId = _registerPdfJobWithTestManager(jobName, description);
    } catch (e) {
      // If resource manager isn't available, continue anyway
      AppLogger.l.d('Could not register PDF job with test manager: $e');
    }
  }

  AppLogger.l.d(
    'PrintCenterController: starting Isolate.run (active=$_activePdfIsolates, job=$jobName)',
  );
  try {
    return await Isolate.run(work);
  } finally {
    _activePdfIsolates--;
    if (jobId != null) {
      try {
        _deregisterPdfJobWithTestManager(jobId);
      } catch (e) {
        AppLogger.l.d('Could not deregister PDF job: $e');
      }
    }
    AppLogger.l.d(
      'PrintCenterController: finished Isolate.run (active=$_activePdfIsolates, job=$jobName)',
    );
  }
}

/// Production-visible minimal hooks for tests to register/deregister PDF jobs.
///
/// These are intentionally tiny nullable function slots. Tests (in
/// `integration_test/`) may call `installPrintCenterTestHooks` during
/// test harness setup to enable resource tracking. Keeping these as simple
/// function pointers avoids introducing test-only types into production APIs.
typedef RegisterPdfJobHook = String Function(String jobName, {String? description});
typedef DeregisterPdfJobHook = void Function(String jobId);

RegisterPdfJobHook? _testRegisterPdfJob;
DeregisterPdfJobHook? _testDeregisterPdfJob;

/// Install test hooks (called from integration test setup). Minimal surface.
void installPrintCenterTestHooks({required RegisterPdfJobHook register, required DeregisterPdfJobHook deregister}) {
  _testRegisterPdfJob = register;
  _testDeregisterPdfJob = deregister;
}

/// Uninstall test hooks (optional cleanup).
void uninstallPrintCenterTestHooks() {
  _testRegisterPdfJob = null;
  _testDeregisterPdfJob = null;
}

/// Dynamically register a PDF job with the test resource manager (integration test mode).
String _registerPdfJobWithTestManager(String jobName, String? description) {
  // This call must remain extremely small and stable. If you add new PDF
  // generation paths, always call the centralized `_runPdfWork` helper so
  // registration is automatic. DO NOT add bespoke registration calls.
  //
  // Production code only references these nullable hooks; test code sets
  // them during setup. This keeps test types out of `lib/` while still
  // allowing integration tests to observe background work.
  try {
    if (_testRegisterPdfJob != null) {
      return _testRegisterPdfJob!(jobName, description: description);
    }
  } catch (e) {
    // Return a sentinel job id; caller will handle missing deregistration.
    AppLogger.l.w('installPrintCenterTestHooks register callback threw: $e');
  }
  return 'unknown';
}

/// Dynamically deregister a PDF job with the test resource manager.
void _deregisterPdfJobWithTestManager(String jobId) {
  try {
    if (_testDeregisterPdfJob != null) {
      _testDeregisterPdfJob!(jobId);
    }
  } catch (e) {
    AppLogger.l.w('installPrintCenterTestHooks deregister callback threw: $e');
  }
}


/// Print mode (UI state).
enum PrintMode { full, append }

/// Print confirmation result.
enum PrintSimulationResult { success, repeat, noChange, reset, resetAndReprint }

/// Controller (ChangeNotifier) for Print Center state.
///
/// Manages the 4-step print workflow:
/// 1. **Select Person**: Choose participant (or abandon to reset)
/// 2. **Choose Mode**: Full print (all records) or Append (add new records)
/// 3. **Preview**: Review records before printing
/// 4. **Confirm**: Execute print simulation and show results
///
/// **Race Condition Safety**:
/// - Uses [_notifyIfNotDisposed()] before every notifyListeners() call
/// - State changes are atomic (all-or-nothing, no partial updates)
/// - Abandoned selections reset cleanly without orphaned records
/// - Append analysis runs isolated from UI updates
///
/// **Isolation Strategy**:
/// - PDF generation runs on background Isolate in production/integration modes
/// - Test mode runs synchronously to prevent un-cancellable Isolate futures
/// - Database access marshalled through [PrintCenterService] (not raw DB)
/// - Stream subscriptions auto-cleaned on dispose()
class PrintCenterController extends SafeChangeNotifier {
  final PrintCenterService _service;
  StreamSubscription<List<MemoryOsoba>>? _participantsSub;

  /// Number of active PDF isolates currently running (for diagnostics).
  static int get activePdfIsolates => _activePdfIsolates;

  PrintCenterController(this._service);

  // Printer calibration state
  /// Whether the printer is calibrated with page 1 on top.
  /// null = not yet calibrated; true/false = calibration state known
  bool? _printerPage1OnTop;


  // Participants state
  List<MemoryOsoba> _participants = [];
  bool _loadingParticipants = true;
  String? _participantError;

  // Selected participant detail
  MemoryOsoba? _selected;
  bool _selectionAbandoned = false; // whether user clicked "back to center"
  List<MemoryZaznam> _records = [];
  List<MemoryLek> _leky = [];
  List<MemoryOmezeni> _omezeni = [];
  bool _loadingDetail = false;
  String? _detailError;

  // Mode & simulation
  PrintMode _mode = PrintMode.full;
  bool _simulatedPrinted =
      false; // whether simulated print success already happened
  PrintSimulationResult? _lastResult;

  // Append validation state
  bool? _appendPossible; // null = not evaluated yet
  bool _appendChecking = false;
  String? _appendError;

  // Append analysis state (for multi-page)
  AppendAnalysis? _appendAnalysis;
  bool _analysisInProgress = false;
  String? _analysisError;

  // PDF Generation state
  bool _generatingPdf = false;
  String? _pdfGenerationError;

  // Gettery
  List<MemoryOsoba> get participants => _participants;
  bool get loadingParticipants => _loadingParticipants;
  String? get participantError => _participantError;
  MemoryOsoba? get selected => _selected;
  bool get selectionAbandoned => _selectionAbandoned;
  List<MemoryZaznam> get records => _records;
  List<MemoryLek> get leky => _leky;
  List<MemoryOmezeni> get omezeni => _omezeni;
  bool get loadingDetail => _loadingDetail;
  String? get detailError => _detailError;
  bool get generatingPdf => _generatingPdf;
  String? get pdfGenerationError => _pdfGenerationError;
  PrintMode get mode => _mode;
  bool get simulatedPrinted => _simulatedPrinted;
  PrintSimulationResult? get lastResult => _lastResult;
  bool? get appendPossible => _appendPossible;
  bool get appendChecking => _appendChecking;
  String? get appendError => _appendError;

  // Append analysis getters
  AppendAnalysis? get appendAnalysis => _appendAnalysis;
  bool get analysisInProgress => _analysisInProgress;
  String? get analysisError => _analysisError;
  bool? get printerPage1OnTop => _printerPage1OnTop;


  /// Initialization – subscribe to participants stream.
  void init() {
    _loadPrinterCalibration();

    _participantsSub = _service.watchCurrentEventParticipants().listen((data) {
      AppLogger.l.d('PrintCenterController: watchCurrentEventParticipants emitted ${data.length} participants');
      for (var p in data) {
        AppLogger.l.d('Participant: ${p.jmeno} ${p.prijmeni} (wasPrinted: ${p.wasPrinted})');
      }
      _participants = data;
      _loadingParticipants = false;
      _participantError = null;
      Future.microtask(() {
        if (!isDisposed) notifyListeners();
      });
    }, onError: (e) {
      if (isDisposed) return;
      AppLogger.l.d('PrintCenterController: Error loading participants: $e');
      _participantError = 'Chyba při načítání účastníků: $e';
      _loadingParticipants = false;
      Future.microtask(() {
        if (!isDisposed) notifyListeners();
      });
    });
    // Register subscription so global teardown can cancel it if needed.
    DatabaseWrapper.registerStreamSubscription(_participantsSub!);
  }

  /// Mark current selection as abandoned (user clicked "back to center").
  /// Clears print state but allows re-entry to show list or resume with same person.
  void markSelectionAbandoned() {
    AppLogger.l.d('CONTROLLER: markSelectionAbandoned - resetting print state for "${_selected?.jmeno}"');
    _selectionAbandoned = true;
    _simulatedPrinted = false;
    _lastResult = null;
    _mode = PrintMode.full;
    // NOTE: Keep _selected for potential resume; PersonMode will detect abandoned state
    Future.microtask(() {
      if (!isDisposed) notifyListeners();
    });
  }

  /// Select a participant and load its details (records, meds, restrictions).
  Future<void> selectParticipant(MemoryOsoba osoba) async {
    AppLogger.l.d('CONTROLLER: selectParticipant called for "${osoba.jmeno} ${osoba.prijmeni}" (ID: ${osoba.id})');
    await _loadPrinterCalibration();
    _selected = osoba;
    _selectionAbandoned = false; // mark selection as active again
    // Reset flow state only on new selection
    _mode = PrintMode.full;
    _simulatedPrinted = false;
    _lastResult = null;
    // Reset append analysis state
    _appendAnalysis = null;
    _analysisInProgress = false;
    _analysisError = null;

    AppLogger.l.d('CONTROLLER: selectParticipant calling _loadParticipantDetails');
    try {
      await _loadParticipantDetails(osoba);
      AppLogger.l.d('CONTROLLER: selectParticipant FINISHED evaluating append for "${osoba.jmeno}"');
    } catch (e, st) {
      AppLogger.l.d('CONTROLLER: selectParticipant CAUGHT ERROR: $e');
      AppLogger.l.e('selectParticipant error', error: e, stackTrace: st);
    }
  }

  Future<void> _loadParticipantDetails(MemoryOsoba osoba) async {
    AppLogger.l.d('CONTROLLER: _loadParticipantDetails START');
    _loadingDetail = true;
    _detailError = null;
    _records = [];
    _leky = [];
    _omezeni = [];
    Future.microtask(() {
      if (!isDisposed) notifyListeners();
    });

    try {
      AppLogger.l.d('CONTROLLER: _loadParticipantDetails fetching from service...');
      final results = await Future.wait([
        _service.getRecords(osoba.id),
        _service.getLeky(osoba.id),
        _service.getOmezeni(osoba.id),
      ]);
      
      if (isDisposed) return; // Prevent updating state if unmounted

      _records = (results[0] as List<MemoryZaznam>)
        ..sort(compareRecordsByTime);
      _leky = results[1] as List<MemoryLek>;
      _omezeni = results[2] as List<MemoryOmezeni>;

      AppLogger.l.d('CONTROLLER: _loadParticipantDetails triggering _evaluateAppend...');
      // Trigger append validation
      await _evaluateAppend();
      AppLogger.l.d('CONTROLLER: _loadParticipantDetails FINISHED _evaluateAppend...');
    } catch (e, st) {
      AppLogger.l.d('CONTROLLER: _loadParticipantDetails ERROR: $e');
      AppLogger.l.e('_loadParticipantDetails error', error: e, stackTrace: st);
      _detailError = 'Chyba načítání detailu: $e';
    } finally {
      AppLogger.l.d('CONTROLLER: _loadParticipantDetails FINALLY (setting loadingDetail = false)');
      _loadingDetail = false;
      notifyListeners();
    }
  }

  void changeMode(PrintMode newMode) {
    _mode = newMode;
    notifyListeners();
  }

  Future<Uint8List> generateCurrentPdf() async {
    if (_selected == null) {
      AppLogger.l.d('generateCurrentPdf: no selected person, returning empty bytes');
      return Uint8List(0);
    }
    // Note: We intentionally avoid notifyListeners() here to prevent
    // infinite rebuild loops when this is called from PdfPreview.build()

    try {
      final fontData = await PdfFonts.loadFontData();
      final osoba = _selected!;
      final omezeni = _omezeni;
      final leky = _leky;
      final records = _records;
      final isAppend = _mode == PrintMode.append;

      return await _runPdfWork(
        () async {
          final theme = PdfFonts.buildTheme(fontData);
          final template = GeneratePdfTemplate();

          final canAppendCheck = GeneratePdfTemplate.named(
            osoba: osoba,
            zaznamList: records,
          );
          final actuallyCanAppend = isAppend && canAppendCheck.canAppend();

          if (actuallyCanAppend) {
            // Append mode: strict usage of the 3-pass algorithm
            final result = await template.analyzeAndBuildAppend(
              theme: theme,
              osoba: osoba,
              omezeniList: omezeni,
              lekList: leky,
              zaznamList: records,
            );
            return Uint8List.fromList(result.pdfBytes);
          } else {
            // Full mode: Standard generation logic
            final pages = await template.getPdfPages(
              theme: theme,
              osoba: osoba,
              omezeniList: omezeni,
              lekList: leky,
              zaznamList: records,
            );

            final doc = pw.Document();
            for (final p in pages) {
              doc.addPage(p);
            }
            return await doc.save();
          }
        },
        jobName: _mode == PrintMode.append ? 'pdf_append' : 'pdf_full',
        description: '${_selected?.jmeno} - ${_mode.toString()}',
      );
    } catch (e) {
      _pdfGenerationError = "Chyba generování PDF: $e";
      // We notify on error so UI can show it, but only on error
      if (!isDisposed) notifyListeners();
      rethrow;
    }
  }

  /// Generates aggregated PDF for multiple participants (Full Mode for each).
  Future<Uint8List> generateAggregatedPdf(List<int> ids) async {
    _generatingPdf = true;
    _pdfGenerationError = null;
    notifyListeners();

    try {
      final fontData = await PdfFonts.loadFontData();
      final payloadData = <Map<String, dynamic>>[];

      for (final pid in ids) {
        final person = _participants.firstWhere((p) => p.id == pid,
            orElse: () => throw Exception('Person $pid not found'));

        // Load details for this person safely on the main thread in parallel
        final results = await Future.wait([
          _service.getRecords(pid),
          _service.getLeky(pid),
          _service.getOmezeni(pid),
        ]);
        
        final records = results[0] as List<MemoryZaznam>;
        final meds = results[1] as List<MemoryLek>;
        final restr = results[2] as List<MemoryOmezeni>;

        // Sort records standard way
        records.sort(compareRecordsByTime);
        
        payloadData.add({
          'osoba': person,
          'records': records,
          'meds': meds,
          'restr': restr,
        });
      }

      return await _runPdfWork(
        () async {
          final doc = pw.Document();
          final template = GeneratePdfTemplate();
          final theme = PdfFonts.buildTheme(fontData);

          for (final data in payloadData) {
          final pages = await template.getPdfPages(
            theme: theme,
            osoba: data['osoba'] as MemoryOsoba,
            omezeniList: data['restr'] as List<MemoryOmezeni>?,
            lekList: data['meds'] as List<MemoryLek>?,
            zaznamList: data['records'] as List<MemoryZaznam>?,
          );

          for (final p in pages) {
            doc.addPage(p);
          }
        }

          return await doc.save();
        },
        jobName: 'pdf_aggregated',
        description: '${ids.length} participants',
      );
    } catch (e) {
      _pdfGenerationError = "Chyba generování hromadného PDF: $e";
      if (!isDisposed) notifyListeners();
      rethrow;
    } finally {
      _generatingPdf = false;
      if (!isDisposed) notifyListeners();
    }
  }

  /// Confirm aggregated print success.
  /// Marks selected participants and their records as printed.
  ///
  /// Returns IDs of participants that could not be fully persisted.
  Future<List<int>> confirmAggregatedPrint(List<int> ids) async {
    final failedParticipantIds = <int>[];

    for (final pid in ids) {
      try {
        // 1. Mark person and verify write result.
        final personUpdated = await _service.setParticipantPrintedFlag(pid, true);
        if (!personUpdated) {
          AppLogger.l.w('confirmAggregatedPrint: participant write returned false for id=$pid');
          failedParticipantIds.add(pid);
          continue;
        }

        // 2. Mark all records for this person and verify per-record results.
        final records = await _service.getRecords(pid);
        final recIds = records.map((r) => r.idZaznamu).toList();
        if (recIds.isNotEmpty) {
          final recordResults =
              await _service.setMultipleRecordPrintedFlags(recIds, true);
          final hasRecordFailure = recordResults.any((ok) => !ok);
          if (hasRecordFailure) {
            AppLogger.l.w(
              'confirmAggregatedPrint: record update failures for participant id=$pid',
            );
            failedParticipantIds.add(pid);
          }
        }
      } catch (e, st) {
        AppLogger.l.e('Error confirming print for person $pid', error: e, stackTrace: st);
        failedParticipantIds.add(pid);
      }
    }

    if (failedParticipantIds.isNotEmpty) {
      AppLogger.l.e(
        'confirmAggregatedPrint partial failure: failed participants=${failedParticipantIds.join(',')}',
      );
    }

    return failedParticipantIds;
  }

  /// Confirm result of actual printing.
  /// Calls DB service to persist changes.
  ///
  /// Note: Captures [_selected] in a local variable before any async operations
  /// to prevent null-dereference if [resetFlow] is called concurrently.
  Future<void> confirmPrintResult(PrintSimulationResult result) async {
    _lastResult = result;
    // Capture current selection before any awaits — resetFlow() could null it.
    final selectedPerson = _selected;

    // UI state update
    if (result == PrintSimulationResult.success) {
      _simulatedPrinted = true;

      // DB persistence update
      if (selectedPerson != null) {
        // 1. Mark Person as printed
        await _service.setParticipantPrintedFlag(selectedPerson.id, true);

        // 2. Mark records
        List<int> recordsToMark = [];
        if (_mode == PrintMode.full) {
          // Mark ALL records
          recordsToMark = _records.map((e) => e.idZaznamu).toList();
        } else {
          // Append: Mark only currently unprinted records
          recordsToMark = _records
              .where((e) => !e.isPrinted)
              .map((e) => e.idZaznamu)
              .toList();
        }

        if (recordsToMark.isNotEmpty) {
          await _service.setMultipleRecordPrintedFlags(recordsToMark, true);
        }

        if (isDisposed) return; // Prevent useless load/PDF check if unmounted

        // Refresh data to reflect changes WITHOUT resetting UI state
        await _loadParticipantDetails(selectedPerson);
      }
    } else if (result == PrintSimulationResult.reset ||
        result == PrintSimulationResult.resetAndReprint) {
      _simulatedPrinted = false;

      if (selectedPerson != null) {
        await _service.setParticipantPrintedFlag(selectedPerson.id, false);
        final allIds = _records.map((e) => e.idZaznamu).toList();
        if (allIds.isNotEmpty) {
          await _service.setMultipleRecordPrintedFlags(allIds, false);
        }

        if (isDisposed) return; // Prevent useless load/PDF check if unmounted

        await _loadParticipantDetails(selectedPerson);
      }
    }

    notifyListeners();
  }

  // Placeholder logic removed. UI must rely on _appendPossible (validated) or wait.

  void resetFlow() {
    _selected = null;
    _mode = PrintMode.full;
    _simulatedPrinted = false;
    _lastResult = null;
    _appendPossible = null;
    _appendChecking = false;
    _appendError = null;
    // Reset append analysis state
    _appendAnalysis = null;
    _analysisInProgress = false;
    _analysisError = null;
    notifyListeners();
  }

  /// Load all records for given participant IDs, aggregate them and sort ascending by time.
  Future<List<MemoryZaznam>> fetchAggregatedRecords(
      List<int> participantIds) async {
    List<MemoryZaznam> all = [];
    for (final id in participantIds) {
      try {
        final r = await _service.getRecords(id);
        all.addAll(r);
      } catch (e) {
        AppLogger.l.e('Error fetching records for aggregated print', error: e);
      }
    }
    all.sort(compareRecordsByTime);
    return all;
  }

  /// Check which participants have records to print
  Future<Map<int, bool>> checkParticipantsWithRecords(
      List<int> participantIds) async {
    final Map<int, bool> result = {};
    for (final id in participantIds) {
      try {
        final records = await _service.getRecords(id);
        result[id] = records.isNotEmpty;
      } catch (e, st) {
        AppLogger.l.w(
          'checkParticipantsWithRecords failed for participantId=$id; defaulting to false',
          error: e,
          stackTrace: st,
        );
        result[id] = false; // Error occurred, consider as no records
      }
    }
    return result;
  }

  /// Fetch medications for a specific participant
  Future<List<MemoryLek>> fetchMedicationsForParticipant(
      int participantId) async {
    try {
      return await _service.getLeky(participantId);
    } catch (e, st) {
      AppLogger.l.w(
        'fetchMedicationsForParticipant failed for participantId=$participantId; returning empty list',
        error: e,
        stackTrace: st,
      );
      return []; // Return empty list on error
    }
  }

  /// Fetch restrictions for a specific participant
  Future<List<MemoryOmezeni>> fetchRestrictionsForParticipant(
      int participantId) async {
    try {
      return await _service.getOmezeni(participantId);
    } catch (e, st) {
      AppLogger.l.w(
        'fetchRestrictionsForParticipant failed for participantId=$participantId; returning empty list',
        error: e,
        stackTrace: st,
      );
      return []; // Return empty list on error
    }
  }

  /// Fetch all data needed for generating PDF for a specific participant
  Future<Map<String, dynamic>> fetchParticipantPdfData(
      int participantId) async {
    try {
      final results = await Future.wait([
        _service.getRecords(participantId),
        _service.getLeky(participantId),
        _service.getOmezeni(participantId),
      ]);

      return {
        'records': results[0],
        'medications': results[1],
        'restrictions': results[2],
      };
    } catch (e, st) {
      AppLogger.l.e(
        'fetchParticipantPdfData failed for participantId=$participantId',
        error: e,
        stackTrace: st,
      );
      return {
        'records': <MemoryZaznam>[],
        'medications': <MemoryLek>[],
        'restrictions': <MemoryOmezeni>[],
        'error': e.toString(),
      };
    }
  }

  Future<void> _evaluateAppend() async {
    if (_selected == null) return;
    _appendChecking = true;
    _appendPossible = null;
    _appendError = null;
    notifyListeners();
    try {
      final template = GeneratePdfTemplate.named(
        osoba: _selected!,
        zaznamList: List.of(_records), // copy to avoid mutation side-effects
      );
      final result = template.canAppend();
      _appendPossible = result;
    } catch (e) {
      _appendError = 'Nepodařilo se ověřit append: $e';
    } finally {
      _appendChecking = false;
      // Defer to avoid setState during build crash
      Future.microtask(() {
        if (!isDisposed) notifyListeners();
      });
    }
  }

  /// Analyze append scenario using three-pass algorithm
  Future<void> analyzeAppendScenario() async {
    if (_selected == null) return;

    _analysisInProgress = true;
    _appendAnalysis = null;
    _analysisError = null;
    
    // Defer to avoid setState during build crash
    Future.microtask(() {
      if (!isDisposed) notifyListeners();
    });

    try {
      final template = GeneratePdfTemplate();
      final theme = await PdfFonts.loadTheme();

      final result = await template.analyzeAndBuildAppend(
        theme: theme,
        osoba: _selected!,
        omezeniList: _omezeni,
        lekList: _leky,
        zaznamList: _records,
        validate: false,
      );

      _appendAnalysis = result.analysis;
    } catch (e) {
      _analysisError = 'Nepodařilo se analyzovat: $e';
    } finally {
      _analysisInProgress = false;
      // Defer to avoid setState during build crash
      Future.microtask(() {
        if (!isDisposed) notifyListeners();
      });
    }
  }

  /// Load printer calibration setting
  Future<void> _loadPrinterCalibration() async {
    try {
      final db = DatabaseWrapper.getDatabase();
      _printerPage1OnTop = await db.getPrinterPage1OnTop();
      notifyListeners();
    } catch (e) {
      AppLogger.l.w('Failed to load printer calibration: $e');
    }
  }


  @override
  void dispose() {
    if (_participantsSub != null) {
      DatabaseWrapper.unregisterStreamSubscription(_participantsSub!);
      _participantsSub?.cancel();
    }
    super.dispose();
  }
}

// End of file - test hooks are installed via `installPrintCenterTestHooks` from tests.
