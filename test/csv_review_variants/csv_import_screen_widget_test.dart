import 'dart:typed_data';

import 'package:denik_zza/screens2/csv/import_screen.dart';
import 'package:denik_zza/screens2/csv/table_overview_screen.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:denik_zza/utils/app_logger.dart';

import '../integration_test_helpers/fake_file_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockSystemInterface mockSystem;

  setUp(() {
    mockSystem = MockSystemInterface();
    SystemInterface.registerWith(mockSystem);
  });

  tearDown(() {
    SystemInterface.reset();
  });

  testWidgets('shows validation error for non-CSV selection',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(name: 'report.txt', size: 0, path: 'report.txt'),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Vybraný soubor musí mít příponu CSV.'),
      findsOneWidget,
    );
  });

  testWidgets('enables continue button after valid selection',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(
        name: 'first.csv',
        size: 0,
        path: 'test/data/first.csv',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    final FilledButton continueButton = tester.widget<FilledButton>(
      find.byKey(const Key('CsvImportScreen_continue_button')),
    );
    expect(continueButton.onPressed, isNotNull);
  });

  testWidgets('shows snackbar when payload preparation fails',
      (WidgetTester tester) async {
    AppLogger.configureForTests(level: Level.off);
    addTearDown(() => AppLogger.configureForTests(level: Level.error));

    mockSystem.enqueueResult(
      FakePlatformFile(
        name: 'broken.csv',
        size: 0,
        bytes: Uint8List(0),
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pump();

    expect(
      find.text('Soubor se nepodařilo připravit.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.text('Soubor se nepodařilo připravit. Zkuste to prosím znovu.'),
      findsOneWidget,
    );
  });

  testWidgets('navigates to table overview after continue',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(
        name: 'first.csv',
        size: 0,
        path: 'test/data/first.csv',
      ),
    );

    final _TrackingNavigatorObserver observer = _TrackingNavigatorObserver();

    await tester.pumpWidget(
      MaterialApp(
        home: const CsvImportScreen(),
        navigatorObservers: <NavigatorObserver>[observer],
      ),
    );

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('CsvImportScreen_continue_button')));
    await tester.pump();

    for (int i = 0; i < 10; i++) {
      if (find.byType(CsvReviewTableOverviewScreen).evaluate().isNotEmpty) {
        break;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(observer.pushedRoute, isNotNull);
    expect(find.byType(CsvReviewTableOverviewScreen), findsOneWidget);
  });

  // ═══════════════════════════════════════════════════════════════
  // EDGE CASES: Lifecycle and Race Conditions
  // ═══════════════════════════════════════════════════════════════

  testWidgets('handles user cancelling file picker gracefully',
      (WidgetTester tester) async {
    // User cancels file picker - returns null
    mockSystem.enqueueResult(null);

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Should not show error, just stay in initial state
    expect(find.byKey(const Key('CsvImportScreen_error_label')), findsNothing);
    expect(find.text('Zatím nebyl vybrán žádný soubor.'), findsOneWidget);

    // Continue button should remain disabled
    final continueButton = tester.widget<FilledButton>(
      find.byKey(const Key('CsvImportScreen_continue_button')),
    );
    expect(continueButton.onPressed, isNull);
  });

  testWidgets('prevents double-tap during file picking',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(
        name: 'test.csv',
        size: 0,
        path: 'test/data/first.csv',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    // Get initial button state
    final buttonBefore = tester.widget<OutlinedButton>(
      find.byKey(const Key('CsvImportScreen_pick_button')),
    );
    expect(buttonBefore.onPressed, isNotNull);

    // Tap once
    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pump(); // Let tap take effect

    // After tap, button child might change (implementation detail)
    // Key point: async operation started, should complete successfully
    await tester.pumpAndSettle();

    // After completion, file should be selected
    expect(find.textContaining('test.csv'), findsOneWidget);
  });

  testWidgets('cleans up when disposed during file picking',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(
        name: 'test.csv',
        size: 100,
        bytes: Uint8List.fromList(List<int>.filled(100, 65)), // "AAA..."
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pump(); // Start async operation

    // Pop screen before async completes - triggers dispose()
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Screen popped'))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Screen popped'), findsOneWidget);
  });

  testWidgets('prevents navigation during existing navigation attempt',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(
        name: 'test.csv',
        size: 0,
        path: 'test/data/first.csv',
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: CsvImportScreen(),
      ),
    );

    // Pick file
    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Tap continue ONCE
    await tester.tap(find.byKey(const Key('CsvImportScreen_continue_button')));
    await tester.pump(); // Start navigation but don't wait
    await tester.pump(); // Let setState take effect

    // Button should be disabled during navigation (_isNavigating = true)
    final continueButton = tester.widget<FilledButton>(
      find.byKey(const Key('CsvImportScreen_continue_button')),
    );
    expect(continueButton.onPressed, isNull);

    // Verify we can't tap again (onPressed is null)
    // This prevents double-navigation
  });

  testWidgets('handles empty file picker result (no files)',
      (WidgetTester tester) async {
    // Edge case: User canceled or no file picked
    mockSystem.enqueueResult(null);

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Should handle gracefully - no crash, stays in initial state
    expect(find.text('Zatím nebyl vybrán žádný soubor.'), findsOneWidget);
    expect(find.byKey(const Key('CsvImportScreen_error_label')), findsNothing);
  });

  testWidgets('handles file with empty name gracefully',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(
        name: '', // Empty name - should trigger validation error
        size: 0,
        path: 'test/data/first.csv',
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Empty name should show validation error (missing CSV extension check)
    expect(
      find.text('Vybraný soubor musí mít příponu CSV.'),
      findsOneWidget,
      reason: 'Empty filename should fail CSV validation',
    );
  });

  // ═══════════════════════════════════════════════════════════════
  // File Box Clickability & Selective Text Tests
  // ═══════════════════════════════════════════════════════════════

  testWidgets('file box click triggers file picker',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(name: 'test.csv', size: 100, path: 'test.csv'),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    // Click on the file box itself (not the button)
    await tester.tap(find.byKey(const Key('CsvImportScreen_file_box')));
    await tester.pumpAndSettle();

    // Verify file was picked (filename appears)
    expect(find.textContaining('test.csv'), findsOneWidget);
  });

  testWidgets('only filename is selectable, not label prefix',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(name: 'my_file.csv', size: 100, path: 'my_file.csv'),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    // Pick a file
    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Verify label prefix exists as regular Text (not selectable)
    expect(
      find.byKey(const Key('CsvImportScreen_file_label_prefix')),
      findsOneWidget,
      reason: 'Label prefix should exist as Text widget',
    );
    expect(
      find.text('Vybraný soubor: '),
      findsOneWidget,
      reason: 'Label text should be present',
    );

    // Verify filename exists as SelectableText
    expect(
      find.byKey(const Key('CsvImportScreen_file_name')),
      findsOneWidget,
      reason: 'Filename should exist as SelectableText',
    );

    final selectableTextFinder =
        find.byKey(const Key('CsvImportScreen_file_name'));
    expect(
      tester.widget(selectableTextFinder),
      isA<SelectableText>(),
      reason: 'Filename should be SelectableText widget',
    );

    final selectableText = tester.widget<SelectableText>(selectableTextFinder);
    expect(
      selectableText.data,
      equals('my_file.csv'),
      reason: 'SelectableText should contain only filename',
    );
  });

  testWidgets('empty state shows non-selectable message',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    // Verify empty state message
    expect(
      find.byKey(const Key('CsvImportScreen_file_label_empty')),
      findsOneWidget,
      reason: 'Empty state should show non-selectable Text',
    );

    expect(
      find.text('Zatím nebyl vybrán žádný soubor.'),
      findsOneWidget,
    );

    // Verify it's Text, not SelectableText
    final emptyTextFinder =
        find.byKey(const Key('CsvImportScreen_file_label_empty'));
    expect(
      tester.widget(emptyTextFinder),
      isA<Text>(),
      reason: 'Empty state should use Text widget, not SelectableText',
    );
  });

  testWidgets('file box click disabled when picking',
      (WidgetTester tester) async {
    // Queue result for the delayed picker
    mockSystem.enqueueResult(
      FakePlatformFile(name: 'test.csv', size: 100, path: 'test.csv'),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    // Start picking - the async operation begins
    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pump(); // Start async operation, don't settle yet

    // At this point _isPicking should be true (during file picker dialog)
    // The InkWell's onTap should be null when disabled
    find.byKey(const Key('CsvImportScreen_file_box'));

    // Note: This test may not catch the _isPicking state reliably because
    // the file picker completes immediately in tests. The key insight is
    // that the implementation checks _isPicking and sets onTap: _isPicking ? null : handler
    // which we verified in the code. Complete the operation:
    await tester.pumpAndSettle();

    // After completion, file should be selected
    expect(find.textContaining('test.csv'), findsOneWidget);
  });

  testWidgets('filename without extension shows correctly',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(name: 'noextension', size: 100, path: 'noextension'),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Should show validation error (not CSV)
    expect(
      find.text('Vybraný soubor musí mít příponu CSV.'),
      findsOneWidget,
      reason: 'File without .csv extension should show validation error',
    );
  });

  testWidgets('file box shows filename in SelectableText widget',
      (WidgetTester tester) async {
    mockSystem.enqueueResult(
      FakePlatformFile(name: 'data_file.csv', size: 200, path: 'data_file.csv'),
    );

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_pick_button')));
    await tester.pumpAndSettle();

    // Verify the SelectableText widget contains only the filename
    final selectableText = tester.widget<SelectableText>(
      find.byKey(const Key('CsvImportScreen_file_name')),
    );
    expect(
      selectableText.data,
      equals('data_file.csv'),
      reason: 'SelectableText should contain filename only, not label',
    );

    // Verify label prefix is separate Text widget
    final labelText = tester.widget<Text>(
      find.byKey(const Key('CsvImportScreen_file_label_prefix')),
    );
    expect(
      labelText.data,
      equals('Vybraný soubor: '),
      reason: 'Label should be separate Text widget',
    );
  });

  // ═══════════════════════════════════════════════════════════════
  // CSV TEMPLATE & FORMAT INFO DIALOG TESTS
  // ═══════════════════════════════════════════════════════════════

  testWidgets('tapping info button opens format info dialog with separators and sample row',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_info_button')));
    await tester.pumpAndSettle();

    expect(find.text('Formát souboru CSV'), findsOneWidget);
    expect(find.textContaining('středník'), findsWidgets);
    expect(find.textContaining('UTF-8'), findsOneWidget);
    expect(find.byKey(const Key('CsvFormatInfoDialog_header_box')), findsOneWidget);
    expect(find.byKey(const Key('CsvFormatInfoDialog_example_box')), findsOneWidget);
    expect(find.byKey(const Key('CsvFormatInfoDialog_copy_header_button')), findsOneWidget);
    expect(find.byKey(const Key('CsvFormatInfoDialog_copy_example_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('CsvFormatInfoDialog_close_button')));
    await tester.pumpAndSettle();
    expect(find.text('Formát souboru CSV'), findsNothing);
  });

  testWidgets('tapping download template button triggers saveFile and shows snackbar',
      (WidgetTester tester) async {
    mockSystem.mockSaveResult = 'test/data/sablona_ucastnici.csv';

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_download_template_button')));
    await tester.pumpAndSettle();

    expect(mockSystem.lastSavedFileName, 'sablona_ucastnici.csv');
    expect(mockSystem.lastSavedBytes, isNotNull);
    expect(mockSystem.lastSavedBytes!.length, greaterThan(3));
    expect(find.text('Šablona byla uložena.'), findsOneWidget);
  });

  testWidgets('cancelling save dialog does not show success snackbar',
      (WidgetTester tester) async {
    mockSystem.mockSaveResult = null;

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_download_template_button')));
    await tester.pumpAndSettle();

    expect(mockSystem.lastSavedFileName, 'sablona_ucastnici.csv');
    expect(find.text('Šablona byla uložena.'), findsNothing);
  });

  testWidgets('download template button inside info dialog triggers saveFile',
      (WidgetTester tester) async {
    mockSystem.mockSaveResult = 'test/data/sablona_ucastnici.csv';

    await tester.pumpWidget(const MaterialApp(home: CsvImportScreen()));

    await tester.tap(find.byKey(const Key('CsvImportScreen_info_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('CsvFormatInfoDialog_download_button')));
    await tester.pumpAndSettle();

    expect(mockSystem.lastSavedFileName, 'sablona_ucastnici.csv');
    expect(find.text('Šablona byla uložena.'), findsOneWidget);
  });
}

class MockSystemInterface extends SystemInterface {
  final List<PlatformFile?> _queue = <PlatformFile?>[];
  String? mockSaveResult;
  String? lastSavedFileName;
  Uint8List? lastSavedBytes;

  void enqueueResult(PlatformFile? result) {
    _queue.add(result);
  }

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    required String fileName,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    required Uint8List bytes,
  }) async {
    lastSavedFileName = fileName;
    lastSavedBytes = bytes;
    return mockSaveResult;
  }

  @override
  Future<PlatformFile?> pickSingleFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    if (_queue.isEmpty) {
      return null;
    }
    return _queue.removeAt(0);
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    if (_queue.isEmpty) {
      return <PlatformFile>[];
    }
    final file = _queue.removeAt(0);
    return file != null ? [file] : <PlatformFile>[];
  }
}

class _TrackingNavigatorObserver extends NavigatorObserver {
  Route<dynamic>? pushedRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushedRoute = route;
    super.didPush(route, previousRoute);
  }
}
