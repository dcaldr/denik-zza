import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';
import 'dart:io';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/widgets/file_viewer_logic.dart';
import 'package:denik_zza/services/system/system_interface.dart';


import '../integration_test_helpers/fake_file_picker.dart';
import '../test_helpers/pump_helpers.dart';

void main() {
  late FakeFilePicker fakePicker;

  setUp(() {
    fakePicker = FakeFilePicker();
    SystemInterface.registerWith(fakePicker);
    FileManager().setTestMode();
  });

  tearDown(() {
    SystemInterface.registerWith(RealSystemInterface());
    ZzaAppConfig.testMaxUploadBytesForTests = null;
  });

  testWidgets('successful upload calls onFileUploaded callback', (tester) async {
    String? uploadedPath;
    fakePicker.setMockResult(
      FakePlatformFile(name: 'valid.pdf', path: 'memory://valid.pdf', size: 100),
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FileViewerLogic(
          onFileUploaded: (path) {
            uploadedPath = path;
          },
        ),
      ),
    ));

    final uploadButton = find.byKey(const Key('FileViewerLogic_uploadButton'));
    expect(uploadButton, findsOneWidget);
    await tester.tap(uploadButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(uploadedPath, contains('zpusobilosti'));
  });

  testWidgets('uploads a picker file when Android provides bytes without a path',
      (tester) async {
    String? uploadedPath;
    fakePicker.setMockResult(
      FakePlatformFile(
        name: 'android-document.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FileViewerLogic(
          onFileUploaded: (path) {
            uploadedPath = path;
          },
        ),
      ),
    ));

    await tester.tap(find.byKey(const Key('FileViewerLogic_uploadButton')));
    await tester.pump();

    expect(uploadedPath, 'memory://zpusobilosti/android-document.pdf');
  });

  test('FakePlatformFile reads bytes from a path-backed fixture', () async {
    final fixture = await File(
      '${Directory.systemTemp.path}/fake_picker_fixture.bin',
    ).writeAsBytes([4, 5, 6]);
    addTearDown(() async {
      if (await fixture.exists()) {
        await fixture.delete();
      }
    });

    final pickedFile = FakePlatformFile(
      name: 'fixture.bin',
      path: fixture.path,
    );

    expect(await pickedFile.readAsBytes(), <int>[4, 5, 6]);
  });

  testWidgets('cancelling file picker does not trigger callback or error', (tester) async {
    String? uploadedPath;
    fakePicker.setMockResult(null); // Simulated cancel

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FileViewerLogic(
          onFileUploaded: (path) {
            uploadedPath = path;
          },
        ),
      ),
    ));

    final uploadButton = find.byKey(const Key('FileViewerLogic_uploadButton'));
    await tester.tap(uploadButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(uploadedPath, isNull);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('generic FileOperationException shows generic error SnackBar', (tester) async {
    fakePicker.setMockResult(
      FakePlatformFile(name: 'a' * 205, path: 'memory://test.pdf', size: 100),
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FileViewerLogic(onFileUploaded: (_) {}),
      ),
    ));

    final uploadButton = find.byKey(const Key('FileViewerLogic_uploadButton'));
    await tester.tap(uploadButton);
    await pumpUntilFound(tester, find.text('Nepodařilo se nahrát soubor. Zkuste to znovu.'));

    expect(find.text('Nepodařilo se nahrát soubor. Zkuste to znovu.'), findsOneWidget);
  });
}
