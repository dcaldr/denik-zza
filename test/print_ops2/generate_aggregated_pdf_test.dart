import 'dart:typed_data';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockAggregatedPrintService extends PrintCenterService {
  final Set<int> markedParticipants = {};
  final Set<int> markedRecords = {};

  final List<MemoryOsoba> _participants = [
    MemoryOsoba.fullNamed(
      id: 1,
      jmeno: 'Jan',
      prijmeni: 'Novak',
      pohlavi: 1,
      adresa: 'Praha 1',
      cisloPojisteni: '1111111111',
      datumNarozeni: DateTime(2010, 5, 12),
      jmenoRodice: 'Petr Novak',
      telefonRodice: '123456789',
      emailRodice: 'novak@example.com',
      zpusobilost: true,
      bezinfekcnost: true,
      zdravotniPojistovna: 'VZP',
      poznamka: 'Poznamka 1',
      wasPrinted: false,
      oddil: null,
      prisel: null,
      potvrzeniPath: null,
    ),
    MemoryOsoba.fullNamed(
      id: 2,
      jmeno: 'Eva',
      prijmeni: 'Svobodova',
      pohlavi: 2,
      adresa: 'Brno 2',
      cisloPojisteni: '2222222222',
      datumNarozeni: DateTime(2011, 8, 20),
      jmenoRodice: 'Marie Svobodova',
      telefonRodice: '987654321',
      emailRodice: 'svoboda@example.com',
      zpusobilost: true,
      bezinfekcnost: true,
      zdravotniPojistovna: 'OZP',
      poznamka: 'Poznamka 2',
      wasPrinted: false,
      oddil: null,
      prisel: null,
      potvrzeniPath: null,
    ),
  ];

  @override
  Stream<List<MemoryOsoba>> watchCurrentEventParticipants() {
    return Stream.value(_participants);
  }

  @override
  Future<List<MemoryZaznam>> getRecords(int id) async {
    if (id == 1) {
      return [
        MemoryZaznam.fullNamed(
          idZaznamu: 101,
          casZaznamu: DateTime(2025, 7, 10, 10, 0),
          nazev: 'Zraneni kolene',
          popis: 'Odrenina praveho kolene po padu.',
          lecba: 'Desinfekce, naplast',
          isPrinted: false,
          idAuthor: 1,
          idPacient: 1,
          poznamka: null,
          teplota: null,
          obrazekPath: null,
        ),
      ];
    } else if (id == 2) {
      return [
        MemoryZaznam.fullNamed(
          idZaznamu: 201,
          casZaznamu: DateTime(2025, 7, 11, 14, 30),
          nazev: 'Bolest hlavy',
          popis: 'Bolest hlavy po pobytu na slunci.',
          lecba: 'Klid na luzku, voda',
          isPrinted: false,
          idAuthor: 1,
          idPacient: 2,
          poznamka: null,
          teplota: null,
          obrazekPath: null,
        ),
      ];
    }
    return [];
  }

  @override
  Future<List<MemoryLek>> getLeky(int id) async {
    if (id == 1) {
      return [
        MemoryLek.fullNamed(
          id: 11,
          nazev: 'Paralen 500',
          popisDavkovani: '1 tableta pri teplote',
          idOsoby: 1,
        ),
      ];
    } else if (id == 2) {
      return [
        MemoryLek.fullNamed(
          id: 21,
          nazev: 'Zyrtec',
          popisDavkovani: '1 tableta rano',
          idOsoby: 2,
        ),
      ];
    }
    return [];
  }

  @override
  Future<List<MemoryOmezeni>> getOmezeni(int id) async {
    if (id == 1) {
      return [
        MemoryOmezeni.fullNamed(
          id: 12,
          idOsoby: 1,
          omezeni: 'Alergie na vosi bodnuti',
          typOmezeni: 2,
        ),
      ];
    } else if (id == 2) {
      return [
        MemoryOmezeni.fullNamed(
          id: 22,
          idOsoby: 2,
          omezeni: 'Plavani pouze s dozorem',
          typOmezeni: 1,
        ),
      ];
    }
    return [];
  }

  @override
  Future<bool> setParticipantPrintedFlag(int participantId, bool wasPrinted) async {
    if (wasPrinted) {
      markedParticipants.add(participantId);
    } else {
      markedParticipants.remove(participantId);
    }
    return true;
  }

  @override
  Future<List<bool>> setMultipleRecordPrintedFlags(List<int> recordIds, bool isPrinted) async {
    if (isPrinted) {
      markedRecords.addAll(recordIds);
    } else {
      markedRecords.removeAll(recordIds);
    }
    return List.filled(recordIds.length, true);
  }

  @override
  Future<bool> setRecordPrintedFlag(int recordId, bool isPrinted) async {
    if (isPrinted) {
      markedRecords.add(recordId);
    } else {
      markedRecords.remove(recordId);
    }
    return true;
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    DatabaseWrapper.setTestMode();
  });

  tearDown(() async {
    await DatabaseWrapper.dispose();
  });

  group('PrintCenterController - Aggregated PDF Generation & Confirm', () {
    late _MockAggregatedPrintService mockService;
    late PrintCenterController controller;

    setUp(() {
      mockService = _MockAggregatedPrintService();
      controller = PrintCenterController(mockService);
    });

    tearDown(() {
      controller.dispose();
    });

    test('generateAggregatedPdf([1, 2]) returns valid non-empty PDF bytes', () async {
      controller.init();
      await Future.delayed(Duration.zero);

      expect(controller.participants.length, 2);

      final Uint8List bytes = await controller.generateAggregatedPdf([1, 2]);

      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(100));

      // Validate standard PDF header magic bytes "%PDF-"
      final pdfHeader = String.fromCharCodes(bytes.take(5));
      expect(pdfHeader, equals('%PDF-'));

      expect(controller.generatingPdf, isFalse);
      expect(controller.pdfGenerationError, isNull);
    });

    test('confirmAggregatedPrint([1, 2]) marks participants and records as printed via service', () async {
      controller.init();
      await Future.delayed(Duration.zero);

      final failedIds = await controller.confirmAggregatedPrint([1, 2]);

      expect(failedIds, isEmpty);
      expect(mockService.markedParticipants, containsAll([1, 2]));
      expect(mockService.markedRecords, containsAll([101, 201]));
    });

    test('generateAggregatedPdf throws and sets pdfGenerationError for invalid participant ID', () async {
      controller.init();
      await Future.delayed(Duration.zero);

      await expectLater(
        controller.generateAggregatedPdf([999]),
        throwsA(isA<Exception>()),
      );

      expect(controller.pdfGenerationError, isNotNull);
      expect(controller.pdfGenerationError, contains('999'));
      expect(controller.generatingPdf, isFalse);
    });
  });
}
