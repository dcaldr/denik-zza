import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  late PrintCenterService service;
  int participantId = -1;

  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    service = PrintCenterService();
    // Get the first participant from the test data
    final participants = await DatabaseWrapper.getDatabase().getParticipantsByCurrentEvent();
    if (participants.isNotEmpty) {
      participantId = participants.first.id;
    }
  });

  group('getParticipantPrintedFlag', () {
    test('returns false for new participant', () async {
      final result = await service.getParticipantPrintedFlag(participantId);
      expect(result, false);
    });
  });

  group('setParticipantPrintedFlag', () {
    test('sets and reads back true', () async {
      final set = await service.setParticipantPrintedFlag(participantId, true);
      expect(set, true);

      final get = await service.getParticipantPrintedFlag(participantId);
      expect(get, true);
    });

    test('sets and reads back false', () async {
      await service.setParticipantPrintedFlag(participantId, true);
      final set = await service.setParticipantPrintedFlag(participantId, false);
      expect(set, true);

      final get = await service.getParticipantPrintedFlag(participantId);
      expect(get, false);
    });
  });

  group('setRecordPrintedFlag', () {
    test('sets and reads back true', () async {
      final records = await service.getRecords(participantId);
      expect(records.isNotEmpty, true, reason: 'Test data must have records');

      final recordId = records.first.idZaznamu;
      final set = await service.setRecordPrintedFlag(recordId, true);
      expect(set, true);

      final flags = await service.getRecordPrintedFlags(participantId);
      expect(flags[recordId], true);
    });

    test('sets and reads back false', () async {
      final records = await service.getRecords(participantId);
      final recordId = records.first.idZaznamu;

      await service.setRecordPrintedFlag(recordId, true);
      final set = await service.setRecordPrintedFlag(recordId, false);
      expect(set, true);

      final flags = await service.getRecordPrintedFlags(participantId);
      expect(flags[recordId], false);
    });
  });

  group('setMultipleRecordPrintedFlags', () {
    test('sets all flags to true', () async {
      final records = await service.getRecords(participantId);
      expect(records.isNotEmpty, true, reason: 'Test data must have records');

      final ids = records.map((r) => r.idZaznamu).toList();
      final results = await service.setMultipleRecordPrintedFlags(ids, true);
      expect(results, everyElement(true));

      final flags = await service.getRecordPrintedFlags(participantId);
      for (final id in ids) {
        expect(flags[id], true, reason: 'Record $id should be printed');
      }
    });

    test('handles empty list', () async {
      final results = await service.setMultipleRecordPrintedFlags([], true);
      expect(results, isEmpty);
    });
  });

  group('countPrintedRecords', () {
    test('returns 0 when no records printed', () async {
      final count = await service.countPrintedRecords(participantId);
      expect(count, 0);
    });

    test('counts printed records correctly', () async {
      final records = await service.getRecords(participantId);
      expect(records.isNotEmpty, true, reason: 'Test data must have records');

      // Mark first record as printed
      await service.setRecordPrintedFlag(records.first.idZaznamu, true);

      final count = await service.countPrintedRecords(participantId);
      expect(count, 1);
    });
  });

  group('getRecordPrintedFlags', () {
    test('returns map with correct count', () async {
      final records = await service.getRecords(participantId);
      final flags = await service.getRecordPrintedFlags(participantId);
      expect(flags.length, records.length);
    });

    test('all values false initially', () async {
      final flags = await service.getRecordPrintedFlags(participantId);
      expect(flags.values, everyElement(false));
    });
  });

  group('getRecords', () {
    test('returns records for participant', () async {
      final records = await service.getRecords(participantId);
      expect(records, isNotEmpty);
    });

    test('returns empty list for nonexistent participant', () async {
      final records = await service.getRecords(99999);
      expect(records, isEmpty);
    });
  });

  group('getLeky', () {
    test('returns leky for participant', () async {
      final leky = await service.getLeky(participantId);
      expect(leky, isA<List>());
    });
  });

  group('getOmezeni', () {
    test('returns omezeni for participant', () async {
      final omezeni = await service.getOmezeni(participantId);
      expect(omezeni, isA<List>());
    });
  });

  group('edge case IDs', () {
    test('getParticipantPrintedFlag returns false for nonexistent participant',
        () async {
      final result = await service.getParticipantPrintedFlag(-999);
      expect(result, false);
    });

    test('getRecordPrintedFlags returns empty map for nonexistent participant',
        () async {
      final flags = await service.getRecordPrintedFlags(-999);
      expect(flags, isEmpty);
    });

    test('getRecords returns empty list for nonexistent participant', () async {
      final records = await service.getRecords(-999);
      expect(records, isEmpty);
    });
  });

  group('watchPersonPrintStates', () {
    test('emits at least one state with correct data', () async {
      final stream = service.watchPersonPrintStates();
      final states = await stream.first;
      expect(states, isNotEmpty);
      expect(states.first.person, isA<MemoryOsoba>());
      expect(states.first.records, isA<List<MemoryZaznam>>());
    });
  });
}
