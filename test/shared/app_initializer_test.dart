import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/shared/app_initializer.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/input/file_manager.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('BootstrapResult', () {
    test('success and failure factory contracts', () {
      const success = BootstrapResult.success();
      expect(success.success, isTrue);
      expect(success.isFailure, isFalse);
      expect(success.errorTitle, isNull);
      expect(success.errorMessage, isNull);

      const failure = BootstrapResult.failure('Chyba', 'Detail');
      expect(failure.success, isFalse);
      expect(failure.isFailure, isTrue);
      expect(failure.errorTitle, equals('Chyba'));
      expect(failure.errorMessage, equals('Detail'));
    });
  });

  group('AppInitializer.bootstrap', () {
    test('bootstrap() succeeds gracefully when active event directory is missing on disk', () async {
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      final event = await db.getCurrentAction();
      // Simulate active event whose directory on disk was deleted or moved
      event!.domovskyAdresarPath = 'Test_Missing_Dir_123';
      await db.updateEvent(action: event);

      final fm = FileManager()..setMode(FileManagerMode.production);

      final result = await AppInitializer.bootstrap();
      expect(result.success, isTrue,
          reason: 'Missing event folder on disk must not cause fatal app lockout');
      expect(fm.eventDir, isNull);
    });
  });
}

