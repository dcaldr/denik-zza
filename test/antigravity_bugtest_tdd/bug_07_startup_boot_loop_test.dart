import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  test('Bug #7: FileManager.changeEvent gracefully handles missing directory (GREEN)', () async {
    // 1. Setup shared preferences and FileManager
    await HardcodedTestSetup.setupTestData();
    final dbInterface = DatabaseWrapper.getDatabase();
    final event = await dbInterface.getCurrentAction();
    
    // Force a fake directory path in the database to simulate a missing folder on disk
    event!.domovskyAdresarPath = 'Test_Missing_Dir_123';
    await dbInterface.updateEvent(action: event);
    
    final fm = FileManager();
    // We intentionally force production mode to trigger real IO checks
    fm.setMode(FileManagerMode.production);
    
    // Verify changeEvent handles missing directory gracefully without crashing
    await fm.changeEvent();
    expect(fm.eventDir, isNull, reason: 'eventDir should be null when directory is missing');
  });
}
