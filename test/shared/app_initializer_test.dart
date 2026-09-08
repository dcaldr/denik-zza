import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/shared/app_initializer.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/input/file_manager.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('BootstrapResult', () {
    group('success constructor', () {
      test('sets success to true', () {
        const result = BootstrapResult.success();
        expect(result.success, isTrue);
      });

      test('sets errorTitle to null', () {
        const result = BootstrapResult.success();
        expect(result.errorTitle, isNull);
      });

      test('sets errorMessage to null', () {
        const result = BootstrapResult.success();
        expect(result.errorMessage, isNull);
      });

      test('isFailure returns false', () {
        const result = BootstrapResult.success();
        expect(result.isFailure, isFalse);
      });
    });

    group('failure constructor', () {
      test('sets success to false', () {
        const result = BootstrapResult.failure('Title', 'Message');
        expect(result.success, isFalse);
      });

      test('sets errorTitle', () {
        const result = BootstrapResult.failure('Chyba', 'Detail');
        expect(result.errorTitle, equals('Chyba'));
      });

      test('sets errorMessage', () {
        const result = BootstrapResult.failure('Title', 'Something broke');
        expect(result.errorMessage, equals('Something broke'));
      });

      test('isFailure returns true', () {
        const result = BootstrapResult.failure('Title', 'Message');
        expect(result.isFailure, isTrue);
      });

      test('handles null errorTitle', () {
        const result = BootstrapResult.failure(null, 'Message');
        expect(result.errorTitle, isNull);
        expect(result.isFailure, isTrue);
      });

      test('handles null errorMessage', () {
        const result = BootstrapResult.failure('Title', null);
        expect(result.errorMessage, isNull);
        expect(result.isFailure, isTrue);
      });

      test('handles both null', () {
        const result = BootstrapResult.failure(null, null);
        expect(result.errorTitle, isNull);
        expect(result.errorMessage, isNull);
        expect(result.isFailure, isTrue);
      });
    });

    group('const correctness', () {
      test('success instances are const-equal', () {
        const a = BootstrapResult.success();
        const b = BootstrapResult.success();
        expect(a.success, equals(b.success));
        expect(a.errorTitle, equals(b.errorTitle));
        expect(a.errorMessage, equals(b.errorMessage));
      });

      test('failure instances with same args are equal', () {
        const a = BootstrapResult.failure('T', 'M');
        const b = BootstrapResult.failure('T', 'M');
        expect(a.success, equals(b.success));
        expect(a.errorTitle, equals(b.errorTitle));
        expect(a.errorMessage, equals(b.errorMessage));
      });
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

