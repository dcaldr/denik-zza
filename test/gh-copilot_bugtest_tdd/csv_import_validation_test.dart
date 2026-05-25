import 'package:denik_zza/services/csv_import_service.dart';
import 'package:denik_zza/services/models/csv_import_payload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

void main() {
  group('CSV Import Validation - T1: Required Fields Error Collection', () {
    late DefaultCsvImportService service;
    late Directory tempDir;

    setUp(() async {
      service = DefaultCsvImportService();
      // Create temp directory for CSV files
      tempDir = Directory.systemTemp.createTempSync('csv_test_');
    });

    tearDown(() async {
      // Clean up temp files
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'RED: CSV with blank required field (jmeno) should produce review with errors, not silent',
      () async {
        // Scenario: CSV row with blank jmeno (required) but present prijmeni
        final csvContent = 'jmeno,prijmeni,rc\n,Novak,9505151234\n';
        final csvFile = File('${tempDir.path}/test_blank_jmeno.csv');
        await csvFile.writeAsString(csvContent);

        // Load CSV via service (actual API)
        final payload =
            CsvImportPayload.fromPath(path: csvFile.path, displayName: 'test');
        final session = await service.loadCsvFromPayload(payload);

        // RED Assertion: The review should contain an error for blank required field
        // If errors list is empty, parser is silent (bug to fix in GREEN)
        expect(
          session.personResult.errors,
          isNotEmpty,
          reason:
              'CSV with blank jmeno should produce errors in personResult, but errors list is empty (parser is silent)',
        );

        // Verify error message indicates missing required field
        final errorMessages =
            session.personResult.errors.map((e) => e.errorMsg).join('; ');
        expect(
          errorMessages.toLowerCase(),
          anyOf(
            contains('jmeno'),
            contains('jméno'),
            contains('povinné'),
            contains('chybí'),
          ),
          reason:
              'Error should reference missing jmeno field. Got: $errorMessages',
        );
      },
    );

    test(
      'RED: CSV with blank required field (prijmeni) should produce review with errors',
      () async {
        // Scenario: CSV row with blank prijmeni (required) but present jmeno
        final csvContent = 'jmeno,prijmeni,rc\nJiri,,9505151234\n';
        final csvFile = File('${tempDir.path}/test_blank_prijmeni.csv');
        await csvFile.writeAsString(csvContent);

        final payload =
            CsvImportPayload.fromPath(path: csvFile.path, displayName: 'test');
        final session = await service.loadCsvFromPayload(payload);

        // RED Assertion: errors should NOT be empty
        expect(
          session.personResult.errors,
          isNotEmpty,
          reason:
              'CSV with blank prijmeni should produce errors, but errors list is empty',
        );

        final errorMessages =
            session.personResult.errors.map((e) => e.errorMsg).join('; ');
        expect(
          errorMessages.toLowerCase(),
          anyOf(
            contains('prijmeni'),
            contains('příjmení'),
            contains('povinné'),
            contains('chybí'),
          ),
          reason:
              'Error should reference missing prijmeni field. Got: $errorMessages',
        );
      },
    );

    test(
      'SANITY CHECK: Valid CSV row should have no errors',
      () async {
        // Baseline: valid row should not be in errors list
        final csvContent = 'jmeno,prijmeni,rc\nJiri,Novak,9505151234\n';
        final csvFile = File('${tempDir.path}/test_valid.csv');
        await csvFile.writeAsString(csvContent);

        final payload =
            CsvImportPayload.fromPath(path: csvFile.path, displayName: 'test');
        final session = await service.loadCsvFromPayload(payload);

        // This should PASS (sanity check)
        expect(
          session.personResult.errors,
          isEmpty,
          reason: 'Valid row with all required fields should have no errors',
        );
      },
    );
  });
}
