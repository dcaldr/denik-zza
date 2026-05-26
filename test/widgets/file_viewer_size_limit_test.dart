import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/widgets/file_viewer_logic.dart';
import 'package:denik_zza/services/system/system_interface.dart';

import '../integration_test_helpers/fake_file_picker.dart';

void main() {
  testWidgets('shows size-specific SnackBar when file too large', (tester) async {
    // Arrange: override config to a tiny limit
    ZzaAppConfig.testMaxUploadBytesForTests = 1; // 1 byte limit

    // Create temp event dir and assign to FileManager so putZpusobilost doesn't early-exit
    final tempEventDir = Directory.systemTemp.createTempSync('zza-event-');
    FileManager().eventDir = tempEventDir;

    // Create a picked file larger than 1 byte
    final tmp = File('${tempEventDir.path}/bigfile.pdf');
    await tmp.writeAsBytes([0, 1, 2]);

    // Prepare fake file picker to return the picked file
    final fake = FakeFilePicker();
    fake.setMockResult(FilePickerResult([
      PlatformFile(name: 'bigfile.pdf', path: tmp.path, size: await tmp.length()),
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
    await tester.pumpAndSettle();

    // Assert: SnackBar with Czech size message appears
    expect(find.textContaining('Soubor je příliš velký'), findsOneWidget);

    // Cleanup
    ZzaAppConfig.testMaxUploadBytesForTests = null;
    try {
      await tmp.delete();
      await tempEventDir.delete(recursive: true);
    } catch (_) {}
  });
}
