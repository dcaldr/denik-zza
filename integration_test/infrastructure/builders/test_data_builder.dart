import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:drift/drift.dart';

import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/utils/app_logger.dart';

import '../data/shared_infrastructure.dart';
import '../data/models/test_participant.dart';
import '../data/models/test_medication.dart';
import '../data/models/test_restriction.dart';
import 'test_setup_state.dart';

/// Fluent builder for seeding test data to file-based database.
///
/// Usage:
/// ```dart
/// final setup = await TestDataBuilder.forTest('participant_edit')
///   .withEvent('Test Event')
///   .withParticipant('Karel Čapek', pojistovna: 'VZP')
///   .withMedication('Paralen 500mg', 'dosage', 'when')
///   .seed(db);
///
/// // Then navigate using:
/// // - setup.eventTitle
/// // - setup.getParticipantId('Karel Čapek')
/// ```
///
/// **Key Features:**
/// - Uses real file-based database (via ModeCoordinator)
/// - Creates event directory structure automatically
/// - Handles insurance company lookups
/// - Returns TestSetupState for navigation
/// - Logs all operations for debugging
class TestDataBuilder {
  final String _testName;
  final log = AppLogger.l;

  String? _eventTitle;
  DateTime? _eventDateFrom;
  DateTime? _eventDateTo;
  String? _eventDescription;

  final Map<String, TestParticipant> _participants = {};
  final Map<String, List<TestMedication>> _medications = {};
  final Map<String, List<TestRestriction>> _restrictions = {};

  TestDataBuilder._({required String testName}) : _testName = testName;

  /// Create a new builder for a test.
  factory TestDataBuilder.forTest(String testName) {
    return TestDataBuilder._(testName: testName);
  }

  /// Add event to setup (default: standard test event if not called).
  TestDataBuilder withEvent(
    String title, {
    String? description,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) {
    _eventTitle = title;
    _eventDescription = description;
    final now = DateTime.now();
    _eventDateFrom = dateFrom ?? now.subtract(const Duration(days: 2));
    _eventDateTo = dateTo ?? now.add(const Duration(days: 12));
    return this;
  }

  /// Add a single participant.
  TestDataBuilder withParticipant(
    String jmeno,
    String prijmeni, {
    String pojistovna = 'VZP',
    String? rc,
    int pohlavi = 1,
    DateTime? datumNarozeni,
    String? adresa,
    String? telefonRodice,
    String? poznamka,
    bool bezinfekcnost = true,
    bool zpusobilost = true,
  }) {
    final key = '$jmeno $prijmeni';
    _participants[key] = TestParticipant(
      jmeno: jmeno,
      prijmeni: prijmeni,
      pohlavi: pohlavi,
      datumNarozeni:
          (datumNarozeni ?? DateTime(2010, 1, 1)).toIso8601String().split('T').first,
      rodneCislo: rc ?? '0000000000',
      pojistovna: pojistovna,
      adresa: adresa ?? 'Test Address',
      telefonRodice: telefonRodice,
      poznamka: poznamka,
      bezinfekcnost: bezinfekcnost,
      zpusobilost: zpusobilost,
      leky: [],
      omezeni: [],
      zaznamy: [],
    );
    return this;
  }

  /// Add medication to last participant.
  TestDataBuilder withMedication(
    String nazev,
    String davkovani,
    String kdy,
  ) {
    if (_participants.isEmpty) {
      throw StateError(
        'Cannot add medication: no participant added yet. '
        'Call withParticipant() first.',
      );
    }
    final lastKey = _participants.keys.last;
    _medications.putIfAbsent(lastKey, () => []);
    _medications[lastKey]!.add(
      TestMedication(nazev: nazev, davkovani: davkovani, kdy: kdy),
    );
    return this;
  }

  /// Add restriction (omezení type) to last participant.
  TestDataBuilder withRestriction(String popis) {
    if (_participants.isEmpty) {
      throw StateError(
        'Cannot add restriction: no participant added yet. '
        'Call withParticipant() first.',
      );
    }
    final lastKey = _participants.keys.last;
    _restrictions.putIfAbsent(lastKey, () => []);
    _restrictions[lastKey]!.add(
      TestRestriction.omezeni(popis),
    );
    return this;
  }

  /// Add allergy (alergie type) to last participant.
  TestDataBuilder withAllergy(String popis) {
    if (_participants.isEmpty) {
      throw StateError(
        'Cannot add allergy: no participant added yet. '
        'Call withParticipant() first.',
      );
    }
    final lastKey = _participants.keys.last;
    _restrictions.putIfAbsent(lastKey, () => []);
    _restrictions[lastKey]!.add(
      TestRestriction.alergie(popis),
    );
    return this;
  }

  /// Seed all configured data to database.
  ///
  /// Mirrors the proven pattern from print_flow_focused_test.dart:
  /// 1. Create insurance companies first (shared across all)
  /// 2. Create paramedics (needed for records)
  /// 3. Create event directory structure with subdirectories
  /// 4. Create event in DB with full path
  /// 5. Create participants with all related data (meds, restrictions)
  /// 6. Set currentActionID in cache LAST
  /// 7. Return TestSetupState for navigation
  Future<TestSetupState> seed(AppDatabase database) async {
    log.i('[TestDataBuilder/$_testName] Starting seed operation');

    // Default event if not set
    _eventTitle ??= 'Test Event $_testName';
    _eventDateFrom ??= DateTime.now().subtract(const Duration(days: 2));
    _eventDateTo ??= DateTime.now().add(const Duration(days: 12));

    try {
      // MIRROR print_flow_focused_test.dart pattern exactly
      
      // Step 1: Create insurance companies
      log.i('[TestDataBuilder/$_testName] Step 1: Creating insurance companies');
      final insuranceMap = await createTestInsuranceCompanies(database);
      log.i('[TestDataBuilder/$_testName] Insurance companies created: ${insuranceMap.length}');

      // Step 2: Create paramedics
      log.i('[TestDataBuilder/$_testName] Step 2: Creating paramedics');
      final paramedicIds = await createTestParamedics(database);
      final paramedicId = paramedicIds.first;
      log.i('[TestDataBuilder/$_testName] Primary paramedic ID: $paramedicId');

      // Step 3: Create event directory structure (critical for file-based tests)
      log.i('[TestDataBuilder/$_testName] Step 3: Creating event directory structure');
      final fmConfig = FileManager().getConfigSummary();
      final testOutputPath = fmConfig['testOutputPath'] as String?;
      final basePath = testOutputPath ?? '';
      final homeDir = 'test_event_${_testName.replaceAll(RegExp(r'[^a-z0-9]'), '_')}';
      final eventPath = basePath.isNotEmpty
          ? path.join(basePath, homeDir)
          : homeDir;

      if (basePath.isNotEmpty) {
        final eventDir = Directory(eventPath);
        await eventDir.create(recursive: true);
        // Create standard subdirectories (from print_flow pattern)
        for (final sub in const ['backup', 'zpusobilosti', 'vysetreni']) {
          await Directory(path.join(eventDir.path, sub)).create(recursive: true);
        }
        log.i('[TestDataBuilder/$_testName] Event directory created: $eventPath');
        log.i('[TestDataBuilder/$_testName]   with subdirs: backup, zpusobilosti, vysetreni');
      }

      // Step 4: Create event in DB
      log.i('[TestDataBuilder/$_testName] Step 4: Creating event: $_eventTitle');
      final eventId = await createTestEvent(
        database,
        title: _eventTitle!,
        description: _eventDescription,
        dateFrom: _eventDateFrom!,
        dateTo: _eventDateTo!,
        homeDirectory: eventPath,
      );
      log.i('[TestDataBuilder/$_testName] Event ID: $eventId');

      // Step 5: Create participants with related data
      log.i('[TestDataBuilder/$_testName] Step 5: Creating ${_participants.length} participant(s)');
      final participantIds = <String, int>{};
      for (final entry in _participants.entries) {
        final fullName = entry.key;
        final participant = entry.value;

        // Resolve insurance ID (mirrors print_flow pattern)
        final insuranceId = insuranceMap[participant.pojistovna] ??
            insuranceMap[insuranceShortNames[participant.pojistovna]];

        if (insuranceId == null) {
          log.w('[TestDataBuilder/$_testName] Warning: Insurance not found for ${participant.pojistovna}');
        }

        // Create participant
        final pid = await database.addParticipant(
          participant.toCompanion(eventId, insuranceId),
        );
        participantIds[fullName] = pid;
        log.i('[TestDataBuilder/$_testName]   $fullName → ID $pid');

        // Add medications (mirrors pattern)
        final meds = _medications[fullName] ?? [];
        for (final med in meds) {
          await database.addMedication(med.toCompanion(pid));
        }
        if (meds.isNotEmpty) {
          log.i('[TestDataBuilder/$_testName]     + ${meds.length} medication(s)');
        }

        // Add restrictions (mirrors pattern)
        final rests = _restrictions[fullName] ?? [];
        for (final rest in rests) {
          await database.addAllergiesLimitations(rest.toCompanion(pid));
        }
        if (rests.isNotEmpty) {
          log.i('[TestDataBuilder/$_testName]     + ${rests.length} restriction(s)');
        }
      }

      // Step 6: Set current event LAST (mirrors print_flow pattern)
      log.i('[TestDataBuilder/$_testName] Step 6: Setting current event');
      await database.updateCache(CacheCompanion(
        id: const Value(1),
        currentActionID: Value(eventId),
      ));
      log.i('[TestDataBuilder/$_testName] Cache updated: currentActionID = $eventId');

      log.i('[TestDataBuilder/$_testName] ✓ Seed complete');

      return TestSetupState(
        eventId: eventId,
        eventTitle: _eventTitle!,
        participantIds: participantIds,
        participantNames: _participants.keys.toList(),
        paramedicId: paramedicId,
        insuranceIds: insuranceMap,
        eventDirectoryPath: eventPath,
      );
    } catch (e) {
      log.e('[TestDataBuilder/$_testName] ✗ Seed failed', error: e);
      rethrow;
    }
  }
}
