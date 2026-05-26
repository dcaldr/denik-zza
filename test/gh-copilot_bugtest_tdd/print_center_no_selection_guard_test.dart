import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group(
    'PrintCenterController No Selection Guards - T4: Methods Throw When No Participant',
    () {
      late AppDatabase testDb;
      late PrintCenterController controller;

      setUp(() async {
        // Create in-memory test database
        testDb = AppDatabase.testInMemory();
        DatabaseWrapper.useTestDriftDatabase(testDb);

        // Create controller with database interface
        final dbInterface = DatabaseWrapper.getDatabase();
        final service = PrintCenterService(database: dbInterface);
        controller = PrintCenterController(service);
      });

      tearDown(() async {
        await testDb.close();
        DatabaseWrapper.dispose();
      });

      test(
        'GREEN: generateCurrentPdf() without participant selection should return empty bytes',
        () async {
          // Setup: No participant selected (controller state has no selected ID)
          // controller has default state with no participant selected

          final result = await controller.generateCurrentPdf();

          // Green Assertion: Should return empty bytes safely instead of throwing
          expect(
            result,
            isEmpty,
            reason:
                'generateCurrentPdf should return empty bytes when no participant is selected',
          );
        },
      );

      test(
        'GREEN: analyzeAppendScenario() without participant selection should return normally',
        () async {
          // Setup: No participant selected
          // controller has default state with no participant selected

          // Green Assertion: Should return normally instead of throwing
          expect(
            () async => await controller.analyzeAppendScenario(),
            returnsNormally,
            reason:
                'analyzeAppendScenario should return normally when no participant is selected',
          );
        },
      );

      test(
        'SANITY CHECK: Controller stable state with no selection should not crash on state check',
        () async {
          // Baseline: Controller should be in stable state even with no selection
          // Accessing controller properties should not crash

          expect(
            () => controller.selected,
            returnsNormally,
            reason: 'Controller state check should not crash with no selection',
          );
        },
      );
    },
  );
}
