import 'dart:io';

import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/input/csv_review_models.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/input/input_parser.dart';
import 'package:denik_zza/services/csv_import_service.dart';
import 'package:denik_zza/services/models/csv_import_payload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CsvImportService', () {
    late DefaultCsvImportService service;

    setUp(() {
      service = DefaultCsvImportService();
    });

    test('loadCsv returns review and person result', () async {
      final CsvImportSession session =
          await service.loadCsv('test/data/first.csv');

      expect(session.review.rows, isNotEmpty);
      expect(session.personResult.goodPersons, isNotEmpty);
      expect(session.passingPersons, isNotEmpty);
      expect(session.passingCount, session.passingPersons.length);
      final CsvReviewRow row = session.review.rows.first;
      expect(row.status, CsvRowReviewStatus.ok);
      expect(row.fields.containsKey('jmeno'), isTrue);
      expect(row.fields['jmeno']?.status, CsvFieldReviewStatus.ok);
    });

    test('reparseRow infers values when rodné číslo present', () async {
      final CsvReviewRow row = await service.reparseRow(<String, String?>{
        'jmeno': 'Jan',
        'prijmeni': 'Novák',
        'rodne_cislo': '130610/2567',
      });

      expect(row.status, CsvRowReviewStatus.info);
      expect(row.messages.any(
        (CsvReviewMessage message) =>
            message.message == CsvReviewMessageCatalog.genderInferred,
      ), isTrue);
      expect(row.fields['pohlavi']?.inferred, isTrue);
      expect(row.fields['datum_narozeni']?.inferred, isTrue);
    });

    test('reparseRow rejects when mandatory field missing', () async {
      final CsvReviewRow row = await service.reparseRow(<String, String?>{
        'prijmeni': 'Novák',
        'rodne_cislo': '130610/2567',
      });

      expect(row.status, CsvRowReviewStatus.rejected);
      expect(row.messages.any(
        (CsvReviewMessage message) =>
            message.message == CsvReviewMessageCatalog.missingFirstNameValue,
      ), isTrue);
    });

    test('loadCsv preserves warn status for missing rodne cislo', () async {
      final tempDir = await Directory.systemTemp.createTemp('csv_warn_');
      try {
        final csvFile = File('${tempDir.path}/warn.csv');
        await csvFile.writeAsString(
          'jméno,příjmení,rodné číslo\nJan,Novák,\n',
        );

        final CsvImportSession session = await service.loadCsv(csvFile.path);
        expect(session.review.rows, hasLength(1));
        expect(session.review.rows.first.status, CsvRowReviewStatus.warn);
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    group('finalizeImport', () {
      late AppDatabase db;
      late DriftDatabaseConnector dbConnector;
      late DefaultCsvImportService customService;

      setUp(() async {
        db = AppDatabase.testInMemory();
        dbConnector = DriftDatabaseConnector.withDatabase(db);
        customService = DefaultCsvImportService(database: dbConnector);

        // We must create an event and set it as current, otherwise person inserts are skipped.
        final now = DateTime.now();
        final event = MemoryAction(
          idAkce: null,
          nadpis: 'Test Event',
          popis: 'Csv testing',
          odkdy: now,
          dokdy: now.add(const Duration(days: 7)),
        );
        await dbConnector.addEvent(event);
        final actions = await dbConnector.getAllZzaActions();
        expect(actions, isNotEmpty);
        await dbConnector.updateCurrentEvent(actions.first.idAkce);
      });

      tearDown(() async {
        await dbConnector.close();
        await db.close();
      });

      test('happy path inserts all approved rows successfully in single transaction', () async {
        final CsvImportSession session = await customService.loadCsv('test/data/first.csv');
        expect(session.review.rows, isNotEmpty);

        final decisions = <int, CsvRowDecision>{
          for (final row in session.review.rows)
            row.originalIndex: CsvRowDecision.approved,
        };

        final result = await customService.finalizeImport(
          session: session,
          decisions: decisions,
        );

        expect(result.savedCount, session.review.rows.length);
        expect(result.failures, isEmpty);

        final participants = await dbConnector.getParticipantsByCurrentEvent();
        expect(participants.length, session.review.rows.length);
      });

      test('rolls back entire transaction on any failure', () async {
        final tempDir = await Directory.systemTemp.createTemp('csv_rollback_');
        try {
          final csvFile = File('${tempDir.path}/rollback.csv');
          await csvFile.writeAsString(
            'jméno,příjmení,rodné číslo,způsobilost,pojišťovna\n'
            'Jan,Hus,1306102567,1,ozp\n'
            'Petr,Novotny,1405102567,1,vzp\n'
          );

          final CsvImportSession session = await customService.loadCsv(csvFile.path);
          expect(session.review.rows.length, 2);

          final decisions = <int, CsvRowDecision>{
            session.review.rows[0].originalIndex: CsvRowDecision.approved,
            session.review.rows[1].originalIndex: CsvRowDecision.approved,
          };

          final failingDb = FailingInsertDatabaseConnector(db, failOnIndex: 1);
          final serviceWithFailingDb = DefaultCsvImportService(database: failingDb);

          final result = await serviceWithFailingDb.finalizeImport(
            session: session,
            decisions: decisions,
          );

          expect(result.savedCount, 0);
          expect(result.failures, isNotEmpty);
          expect(result.failures.first.message, contains('selhalo'));

          final participants = await dbConnector.getParticipantsByCurrentEvent();
          expect(participants, isEmpty);
        } finally {
          await tempDir.delete(recursive: true);
        }
      });

      test('loadCsvFromPayload delegates to loadCsv when payload has path', () async {
        final payload = CsvImportPayload.fromPath(
          path: 'test/data/first.csv',
          displayName: 'first.csv',
        );
        final session = await service.loadCsvFromPayload(payload);
        expect(session.review.rows, isNotEmpty);
      });

      test('loadCsvFromPayload loads bytes correctly', () async {
        FileManager(testOutputPath: 'test/test_outputs');
        try {
          final bytes = await File('test/data/first.csv').readAsBytes();
          final payload = CsvImportPayload.fromBytes(
            bytes: bytes,
            displayName: 'test_bytes.csv',
          );

          final session = await service.loadCsvFromPayload(payload);
          expect(session.review.rows, isNotEmpty);
          expect(session.personResult.goodPersons, isNotEmpty);
        } finally {
          FileManager(isTesting: true);
        }
      });

      test('finalizeImport correctly respects rejected decisions', () async {
        final tempDir = await Directory.systemTemp.createTemp('csv_reject_');
        try {
          final csvFile = File('${tempDir.path}/reject.csv');
          await csvFile.writeAsString(
            'jméno,příjmení,rodné číslo,způsobilost,pojišťovna\n'
            'Jan,Hus,1306102567,1,ozp\n'
            'Petr,Novotny,1405102567,1,vzp\n'
          );

          final CsvImportSession session = await customService.loadCsv(csvFile.path);
          expect(session.review.rows.length, 2);

          // Approve first, reject second
          final decisions = <int, CsvRowDecision>{
            session.review.rows[0].originalIndex: CsvRowDecision.approved,
            session.review.rows[1].originalIndex: CsvRowDecision.rejected,
          };

          final result = await customService.finalizeImport(
            session: session,
            decisions: decisions,
          );

          expect(result.approvedCount, 1);
          expect(result.rejectedCount, 1);
          expect(result.savedCount, 1);
          expect(result.failedCount, 0);

          final participants = await dbConnector.getParticipantsByCurrentEvent();
          expect(participants.length, 1);
          expect(participants.first.jmeno, 'Jan');
        } finally {
          await tempDir.delete(recursive: true);
        }
      });

      test('findPotentialDuplicates returns empty map when database has no participants', () async {
        final CsvImportSession session = await customService.loadCsv('test/data/first.csv');
        final dupes = await customService.findPotentialDuplicates(session: session);
        expect(dupes, isEmpty);
      });
    });
  });
}

class FailingInsertDatabaseConnector extends DriftDatabaseConnector {
  FailingInsertDatabaseConnector(super.database, {required this.failOnIndex}) : super.withDatabase();

  final int failOnIndex;
  int _insertCount = 0;

  @override
  Future<bool> addOsoba(MemoryOsoba osoba) async {
    if (_insertCount == failOnIndex) {
      _insertCount++;
      throw Exception('Simulated database write failure');
    }
    _insertCount++;
    return super.addOsoba(osoba);
  }
}
