import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/csv/import_screen.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/screens2/new_record/new_record_page_dialogs.dart';
import 'package:denik_zza/screens2/participant_detail.dart';
import 'package:denik_zza/utils/app_logger.dart';

import '../setup_templates/hardcoded_setup.dart';
import '../utils/widget_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    AppLogger.configureForTests(level: Level.error);
  });

  group('Responsive Viewport Boundary & Overflow Prevention Tests', () {
    late MemoryOsoba testParticipant;

    setUp(() async {
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      final participants = await db.getParticipantsByCurrentEvent();
      testParticipant = participants.first;
    });

    testWidgets('Bug A: ParticipantDetailPage renders with full-width stacked buttons on narrow mobile (360x640)', (tester) async {
      setTestViewport(tester, size: const Size(360, 640));

      await tester.pumpWidget(
        MaterialApp(
          home: ParticipantDetailPage(participant: testParticipant),
        ),
      );
      await tester.pumpAndSettle();

      // No overflow exception thrown during initial render
      expect(tester.takeException(), isNull);

      // Scroll down the ListView to bring bottom action buttons into viewport
      final listFinder = find.byKey(const Key('ParticipantDetail_scroll_list'));
      expect(listFinder, findsOneWidget);
      await tester.drag(listFinder, const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Verify buttons are rendered and stacked
      final newRecordFinder = find.byKey(const Key('ParticipantDetail_newRecord_button'));
      final printFinder = find.byKey(const Key('ParticipantDetail_print_button'));

      expect(newRecordFinder, findsOneWidget);
      expect(printFinder, findsOneWidget);

      final newRecordRect = tester.getRect(newRecordFinder);
      final printRect = tester.getRect(printFinder);

      // In narrow layout, buttons must be stacked vertically (print button below new record)
      expect(printRect.top, greaterThanOrEqualTo(newRecordRect.bottom));
      // Full width stretch: width of button should fill most of 360px viewport minus padding (360 - 40 = 320)
      expect(newRecordRect.width, greaterThan(280.0));
      expect(printRect.width, greaterThan(280.0));
    });

    testWidgets('Bug B: NewRecordPage renders in desktop dead-zone heights (1024x550 and 1024x650) without overflow', (tester) async {
      // Test height 550 (formerly triggered dead-zone overflow between 480 and 700px)
      setTestViewport(tester, size: const Size(1024, 550));

      await tester.pumpWidget(
        MaterialApp(
          home: NewRecordPage(participant: testParticipant),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Nový záznam úrazu'), findsOneWidget);

      // Test height 650 (standard compact split-screen height)
      setTestViewport(tester, size: const Size(1024, 650));
      await tester.pumpWidget(
        MaterialApp(
          home: NewRecordPage(participant: testParticipant),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('Bug C: CsvImportScreen renders in low-height mobile landscape (640x360) with scrollability and no overflow', (tester) async {
      setTestViewport(tester, size: const Size(640, 360));

      await tester.pumpWidget(
        const MaterialApp(
          home: CsvImportScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);

      final pickBtn = find.byKey(const Key('CsvImportScreen_pick_button'));
      expect(pickBtn, findsOneWidget);
    });

    testWidgets('Bug D: showPoznamkaBottomSheet renders above virtual keyboard (viewInsets.bottom=320) with no overflow', (tester) async {
      setTestViewport(tester, size: const Size(360, 640));

      final controller = TextEditingController(text: 'Původní poznámka');

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              viewInsets: EdgeInsets.only(bottom: 320),
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    NewRecordPageDialogs.showPoznamkaBottomSheet(
                      context: context,
                      poznamkaController: controller,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('NewRecordPage_poznamka_bottomsheet_input')), findsOneWidget);
      expect(find.byKey(const Key('NewRecordPage_poznamka_bottomsheet_save')), findsOneWidget);
    });
  });
}
