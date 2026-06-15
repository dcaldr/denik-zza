import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/widgets/file_viewer_logic.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/utils/file_exceptions.dart';

import '../integration_test_helpers/fake_file_picker.dart';
import '../test_helpers/pump_helpers.dart';

void main() {
  testWidgets('shows size-specific SnackBar when file too large', (tester) async {
    // Arrange: override config to a tiny limit
    ZzaAppConfig.testMaxUploadBytesForTests = 1; // 1 byte limit
    // Use in-memory FileManager to avoid real disk IO in this widget test
    FileManager().setTestMode();

    // Install a test hook that simulates upload failing with "File too large".
    FileManager().setTestCopyToEventFolderHook((_, __) async {
      throw FileOperationException('File too large');
    });

    // Use a synthetic picked file to avoid writing to system temp (Windows/AV flakiness)
    final fake = FakeFilePicker();
    fake.setMockResult(FilePickerResult([
      PlatformFile(name: 'bigfile.pdf', path: 'memory://bigfile.pdf', size: 3),
    ]));
    SystemInterface.registerWith(fake);

    // Build UI with a Scaffold so SnackBar can be shown
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FileViewerLogic(onFileUploaded: (_) {}),
      ),
    ));
    // Act: tap upload button
    final uploadButton = find.text('nahrát soubor');
    expect(uploadButton, findsOneWidget);
    await tester.tap(uploadButton);
    // Wait for SnackBar using robust polling helper instead of fixed sleeps
    await pumpUntilFound(tester, find.textContaining('Soubor je příliš velký'));

    // Assert: SnackBar with Czech size message appears
    expect(find.textContaining('Soubor je příliš velký'), findsOneWidget);

    // Cleanup
    ZzaAppConfig.testMaxUploadBytesForTests = null;
    FileManager().setTestCopyToEventFolderHook(null);
  });
}
