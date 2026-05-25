import 'package:denik_zza/input/csv_review_models.dart';
import 'package:denik_zza/input/input_parser.dart';
import 'package:denik_zza/screens2/csv/csv_review_shared.dart';
import 'package:denik_zza/services/csv_import_service.dart';
import 'package:denik_zza/services/models/csv_import_payload.dart';
import 'package:flutter_test/flutter_test.dart';

class MockCsvImportService implements CsvImportService {
  @override
  Future<CsvImportSession> loadCsv(String path) {
    throw UnimplementedError();
  }

  @override
  Future<CsvImportSession> loadCsvFromPayload(CsvImportPayload payload) async {
    final rows = List.generate(
      10,
      (index) => CsvReviewRow(
        originalIndex: index, // 0 to 9
        status: CsvRowReviewStatus.ok,
        messages: [],
        fields: {},
        derived: {},
      ),
    );
    final review = CsvImportReview(unparsedColumns: [], rows: rows);
    final personResult = PersonResult([]);
    return CsvImportSession(review: review, personResult: personResult);
  }

  int totalSavedParticipants = 0;
  bool fixFailures = false;

  @override
  Future<CsvFinalizeResult> finalizeImport({
    required CsvImportSession session,
    required Map<int, CsvRowDecision> decisions,
  }) async {
    final approved = decisions.keys.toList();
    // Simulate rows 0-7 succeeding, rows 8-9 failing unless fixFailures is true
    final saved = approved.where((index) => index < 8 || fixFailures).toList();
    final failures = approved
        .where((index) => index >= 8 && !fixFailures)
        .map((index) =>
            CsvFinalizeFailure(originalIndex: index, message: 'Error'))
        .toList();

    totalSavedParticipants += saved.length;

    return CsvFinalizeResult(
      approvedCount: approved.length,
      rejectedCount: 0,
      savedRowIndices: saved,
      failures: failures,
    );
  }

  @override
  Future<Map<int, List<CsvDuplicateCandidate>>> findPotentialDuplicates({
    required CsvImportSession session,
  }) async {
    return {};
  }

  @override
  Future<CsvReviewRow> reparseRow(Map<String, String?> updatedFields) async {
    throw UnimplementedError();
  }
}

void main() {
  group('Bug #3: CSV Import finalize Method Edge Case', () {
    test('Successfully saved rows remain in selection after partial failure', () async {
      final service = MockCsvImportService();
      final controller = CsvReviewPrototypeController(
        payload: CsvImportPayload.fromPath(path: 'test.csv', displayName: 'test'),
        service: service,
      );

      // 1. Load data
      await controller.load();
      expect(controller.rows.length, 10, reason: 'Should load 10 rows');

      // 2. Select all valid rows
      controller.selectAllValid();
      expect(controller.selectedRowCount, 10, reason: 'All 10 rows should be selected initially');

      // 3. Finalize import (partial success)
      await controller.finalizeImport();

      // 4. Assert (RED)
      // We expect the selected row count to be 2 (only the failed ones remain selected).
      // However, the bug leaves all 10 selected.
      expect(
        controller.selectedRowCount,
        2,
        reason: 'Only the 2 failed rows should remain selected. '
                'Instead, all rows remain selected because the success clearing is missing, '
                'leading to duplicate retries.',
      );
    });

    test('Second finalization after fixing failed rows does not re-import successes', () async {
      final service = MockCsvImportService();
      final controller = CsvReviewPrototypeController(
        payload: CsvImportPayload.fromPath(path: 'test.csv', displayName: 'test'),
        service: service,
      );

      await controller.load();
      controller.selectAllValid();
      
      // First attempt: 8 succeed, 2 fail
      await controller.finalizeImport();
      expect(service.totalSavedParticipants, 8);

      // Fix the failures for the second attempt
      service.fixFailures = true;
      
      // Second attempt
      await controller.finalizeImport();

      // Assert (RED)
      // We expect the total saved to be 10 (8 from first attempt, 2 from second).
      // But because the first 8 were never deselected, they get saved again (8 + 10 = 18).
      expect(
        service.totalSavedParticipants,
        10,
        reason: 'Total saved participants should be 10. '
                'Instead, it is 18 because the 8 successes were re-imported.',
      );
    });

    test('Full success clears all selected rows', () async {
      final service = MockCsvImportService();
      service.fixFailures = true; // All 10 will succeed
      final controller = CsvReviewPrototypeController(
        payload: CsvImportPayload.fromPath(path: 'test.csv', displayName: 'test'),
        service: service,
      );

      await controller.load();
      controller.selectAllValid();
      expect(controller.selectedRowCount, 10);
      
      // All 10 succeed
      await controller.finalizeImport();

      // Assert
      expect(
        controller.selectedRowCount,
        0,
        reason: 'All rows succeeded, so none should remain selected.',
      );
    });
  });
}
