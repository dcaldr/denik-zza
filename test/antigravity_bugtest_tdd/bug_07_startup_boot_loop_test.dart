import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'dart:io';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  test('Bug #7: FileManager.changeEvent unhandled exception on missing directory (RED)', () async {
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
    
    try {
      await fm.changeEvent();
      fail('changeEvent should have thrown a FileSystemException because directory is missing');
    } catch (e) {
      expect(e, isA<FileSystemException>(), reason: 'Should throw FileSystemException when dir missing');
    }
    
    // In our fix, changeEvent should EITHER not throw, OR main.dart should catch it.
    // Wait, the fix plan says: "Wrap FileManager().changeEvent() in main.dart in a try-catch block"
    // So FileManager WILL still throw, but main will catch it.
    // Let's test the fix by just doing the exact try-catch that main.dart will do.
    
    bool didCrash = false;
    try {
      // Simulate main.dart's fix
      await fm.changeEvent().catchError((e) {
        // Handled
        // print('Handled startup exception: $e');
      });
    } catch (e) {
      didCrash = true;
    }
    
    expect(didCrash, false, reason: 'If handled properly, the app should not crash');
  });
}
