import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:flutter_test/flutter_test.dart';

// Create MockService
class MockPrintCenterService extends PrintCenterService {
  @override
  Stream<List<MemoryOsoba>> watchCurrentEventParticipants() {
    return Stream.value([
      MemoryOsoba.fullNamed(
          id: 1,
          jmeno: 'Test',
          prijmeni: 'User',
          pohlavi: 1,
          adresa: 'A',
          cisloPojisteni: '1',
          datumNarozeni: DateTime(2000, 1, 1),
          jmenoRodice: 'R',
          telefonRodice: '1',
          emailRodice: 'e',
          zpusobilost: true,
          bezinfekcnost: true,
          zdravotniPojistovna: 'Z',
          poznamka: '',
          wasPrinted: false,
          oddil: null,
          prisel: null,
          potvrzeniPath: null)
    ]);
  }

  @override
  Future<List<MemoryZaznam>> getRecords(int id) async => id == 1
      ? [
          MemoryZaznam.fullNamed(
              idZaznamu: 10,
              casZaznamu: DateTime.now(),
              nazev: 'Z1',
              popis: 'Popis',
              lecba: null,
              isPrinted: false,
              idAuthor: 1,
              idPacient: 1,
              poznamka: null,
              teplota: null,
              obrazekPath: null)
        ]
      : [];

  @override
  Future<List<MemoryLek>> getLeky(int id) async => [];

  @override
  Future<List<MemoryOmezeni>> getOmezeni(int id) async => [];

  @override
  Future<bool> setParticipantPrintedFlag(
          int participantId, bool wasPrinted) async =>
      true;

  @override
  Future<List<bool>> setMultipleRecordPrintedFlags(
          List<int> recordIds, bool isPrinted) async =>
      [true];

  @override
  Future<bool> setRecordPrintedFlag(int recordId, bool isPrinted) async => true;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();
}

class FailingService extends MockPrintCenterService {
  @override
  Future<bool> setParticipantPrintedFlag(
          int participantId, bool wasPrinted) async =>
      false;

  @override
  Future<List<bool>> setMultipleRecordPrintedFlags(
          List<int> recordIds, bool isPrinted) async =>
      List.filled(recordIds.length, false);
}

class AppendEligibleService extends MockPrintCenterService {
  @override
  Stream<List<MemoryOsoba>> watchCurrentEventParticipants() {
    return Stream.value([
      MemoryOsoba.fullNamed(
        id: 2,
        jmeno: 'Append',
        prijmeni: 'Candidate',
        pohlavi: 1,
        adresa: 'Brno',
        cisloPojisteni: '2222222222',
        datumNarozeni: DateTime(2005, 5, 5),
        jmenoRodice: 'R2',
        telefonRodice: '2',
        emailRodice: 'e2',
        zpusobilost: true,
        bezinfekcnost: true,
        zdravotniPojistovna: 'OZP',
        poznamka: '',
        wasPrinted: true,
        oddil: null,
        prisel: null,
        potvrzeniPath: null,
      ),
    ]);
  }

  @override
  Future<List<MemoryZaznam>> getRecords(int id) async => [
        MemoryZaznam.fullNamed(
          idZaznamu: 20,
          casZaznamu: DateTime(2025, 1, 1, 10, 0),
          nazev: 'Z1 Printed',
          popis: 'P1',
          lecba: null,
          isPrinted: true,
          idAuthor: 1,
          idPacient: 2,
          poznamka: null,
          teplota: null,
          obrazekPath: null,
        ),
        MemoryZaznam.fullNamed(
          idZaznamu: 21,
          casZaznamu: DateTime(2025, 1, 2, 11, 0),
          nazev: 'Z2 Unprinted',
          popis: 'P2',
          lecba: null,
          isPrinted: false,
          idAuthor: 1,
          idPacient: 2,
          poznamka: null,
          teplota: null,
          obrazekPath: null,
        ),
      ];
}

void main() {
  late PrintCenterController controller;
  late MockPrintCenterService mockService;

  setUp(() {
    mockService = MockPrintCenterService();
    controller = PrintCenterController(mockService);
  });

  tearDown(() {
    controller.dispose();
  });

  test('Initial state is correct', () {
    expect(controller.participants, isEmpty);
    expect(controller.selected, isNull);
  });

  test('Select participant loads details', () async {
    controller.init();
    await Future.delayed(Duration.zero); // Wait for stream
    expect(controller.participants.length, 1);

    await controller.selectParticipant(controller.participants.first);
    expect(controller.selected!.id, 1);
    expect(controller.records.length, 1);
  });

  test('Generate PDF returns bytes in full mode', () async {
    controller.init();
    await Future.delayed(Duration.zero);
    await controller.selectParticipant(controller.participants.first);

    final bytes = await controller.generateCurrentPdf();
    expect(bytes, isNotEmpty);
    expect(controller.generatingPdf, false);
  });

  test('Confirm Print success calls DB updates (Full Mode)', () async {
    controller.init();
    await Future.delayed(Duration.zero);
    await controller.selectParticipant(controller.participants.first);

    await controller.confirmPrintResult(PrintSimulationResult.success);

    expect(controller.simulatedPrinted, true);
    expect(controller.lastResult, PrintSimulationResult.success);
  });

  test('generateCurrentPdf returns empty bytes when no selection', () async {
    final bytes = await controller.generateCurrentPdf();
    expect(bytes.isEmpty, true);
  });

  test('generateCurrentPdf returns valid bytes in append mode', () async {
    final appendController = PrintCenterController(AppendEligibleService());
    appendController.init();
    await Future.delayed(Duration.zero);
    await appendController.selectParticipant(appendController.participants.first);

    appendController.changeMode(PrintMode.append);
    final bytes = await appendController.generateCurrentPdf();
    expect(bytes, isNotEmpty);
    appendController.dispose();
  });

  test('confirmPrintResult reset clears all flags', () async {
    controller.init();
    await Future.delayed(Duration.zero);
    await controller.selectParticipant(controller.participants.first);
    await controller.confirmPrintResult(PrintSimulationResult.success);

    expect(controller.simulatedPrinted, true);

    await controller.confirmPrintResult(PrintSimulationResult.reset);

    expect(controller.simulatedPrinted, false);
    expect(controller.lastResult, PrintSimulationResult.reset);
  });

  test('changeMode updates mode and notifies', () async {
    controller.init();
    await Future.delayed(Duration.zero);

    controller.changeMode(PrintMode.append);
    // Mode change should not throw; verify via no-crash
    expect(controller.mode, PrintMode.append);
  });

  test('resetFlow clears all state', () async {
    controller.init();
    await Future.delayed(Duration.zero);
    await controller.selectParticipant(controller.participants.first);

    expect(controller.selected, isNotNull);

    controller.resetFlow();

    expect(controller.selected, isNull);
    expect(controller.appendPossible, isNull);
    expect(controller.appendAnalysis, isNull);
  });

  test('markSelectionAbandoned clears state but keeps selection', () async {
    controller.init();
    await Future.delayed(Duration.zero);
    await controller.selectParticipant(controller.participants.first);

    controller.markSelectionAbandoned();

    expect(controller.simulatedPrinted, false);
    expect(controller.lastResult, isNull);
    // Selection is kept for potential resume
    expect(controller.selected, isNotNull);
  });

  test('confirmAggregatedPrint returns empty on full success', () async {
    controller.init();
    await Future.delayed(Duration.zero);

    final failed = await controller.confirmAggregatedPrint([1]);
    expect(failed, isEmpty);
  });

  test('confirmAggregatedPrint returns failed IDs on partial failure', () async {
    final failingService = FailingService();
    final failingController = PrintCenterController(failingService);
    failingController.init();
    await Future.delayed(Duration.zero);

    final failed = await failingController.confirmAggregatedPrint([1]);
    expect(failed, contains(1));

    failingController.dispose();
  });

  test('fetchAggregatedRecords merges and sorts records', () async {
    controller.init();
    await Future.delayed(Duration.zero);

    final records = await controller.fetchAggregatedRecords([1]);
    expect(records, isNotEmpty);
  });

  test('checkParticipantsWithRecords returns correct map', () async {
    controller.init();
    await Future.delayed(Duration.zero);

    final result = await controller.checkParticipantsWithRecords([1]);
    expect(result, contains(1));
    expect(result[1], true);
  });

  test('checkParticipantsWithRecords returns false for nonexistent', () async {
    controller.init();
    await Future.delayed(Duration.zero);

    final result = await controller.checkParticipantsWithRecords([99999]);
    expect(result[99999], false);
  });

  test('pdfGenerationError starts null and stays null on safe paths', () {
    expect(controller.pdfGenerationError, isNull);
    // generateCurrentPdf with no selection returns empty and doesn't set error
    controller.generateCurrentPdf();
    expect(controller.pdfGenerationError, isNull);
  });

  test(
      'loadPreviewData with wasPrinted=true and unprinted records generates append preview',
      () async {
    final appendService = AppendEligibleService();
    final appendController = PrintCenterController(appendService);
    appendController.init();
    await Future.delayed(Duration.zero);

    final person = appendController.participants.first;
    expect(person.wasPrinted, isTrue);

    await appendController.selectParticipant(person);

    // Verify records have both isPrinted: true and isPrinted: false
    expect(appendController.records.any((r) => r.isPrinted), isTrue);
    expect(appendController.records.any((r) => !r.isPrinted), isTrue);

    // Verify appendPossible becomes true
    expect(appendController.appendPossible, isTrue);

    // Verify append analysis can run
    await appendController.analyzeAppendScenario();
    expect(appendController.appendAnalysis, isNotNull);
    expect(appendController.analysisError, isNull);

    // Verify append preview generation
    appendController.changeMode(PrintMode.append);
    final pdfBytes = await appendController.generateCurrentPdf();
    expect(pdfBytes, isNotEmpty);

    appendController.dispose();
  });
}
