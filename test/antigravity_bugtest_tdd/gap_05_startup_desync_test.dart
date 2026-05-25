import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Gap #5: App Startup Directory Desync', () {
    setUp(() async {
      await HardcodedTestSetup.setupTestData();
    });

    test(
        'Scenario G5a: Startup with a deleted event directory. Assert that startup fails or crashes.',
        () async {
      final dbInterface = DatabaseWrapper.getDatabase();
      final event = await dbInterface.getCurrentAction();

      // Simulate the directory being deleted/missing by setting a non-existent path
      event!.domovskyAdresarPath = 'Nonexistent_Directory_That_Was_Deleted';
      await dbInterface.updateEvent(action: event);

      final fm = FileManager();
      fm.setMode(FileManagerMode.production);

      // Act & Assert: We expect that startup does NOT throw any exceptions (recovers gracefully).
      // But because the current implementation crashes (throws FileSystemException),
      // this test will fail and be RED.
      expect(
        fm.changeEvent(),
        completes,
        reason: 'Expected changeEvent() to handle the missing directory gracefully, but it threw FileSystemException.',
      );
    });
  });
}
