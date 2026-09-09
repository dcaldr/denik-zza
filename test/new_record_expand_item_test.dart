import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import 'package:denik_zza/utils/app_logger.dart';

import 'setup_templates/hardcoded_setup.dart';

void main() {
  group('RecordListItem expand/collapse', () {
    late List<MemoryOsoba> participants;

    setUp(() async {
      AppLogger.configureForTests(level: Level.error);
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      participants = await db.getParticipantsByCurrentEvent();
    });

    testWidgets(
      'expanded record item is fully visible on desktop viewport',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;

        final participant = participants.first;
        await tester.pumpWidget(
          MaterialApp(home: NewRecordPage(participant: participant)),
        );
        await tester.pumpAndSettle();

        // RecordListItem uses InkWell. Find them inside RecordListWidget.
        final recordListWidgetFinder = find.byType(RecordListWidget);
        expect(recordListWidgetFinder, findsOneWidget);

        final inkWellsInHistory = find.descendant(
          of: recordListWidgetFinder,
          matching: find.byType(InkWell),
        );

        if (inkWellsInHistory.evaluate().isEmpty) {
          // No records for this participant — skip
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          return;
        }

        // Tap the first record item to expand it
        await tester.tap(inkWellsInHistory.first);
        await tester.pumpAndSettle();

        // After expansion the collapse indicator icon should be visible
        final collapseIcon = find.descendant(
          of: recordListWidgetFinder,
          matching: find.byIcon(Icons.expand_less),
        );
        expect(collapseIcon, findsOneWidget);

        // The expanded InkWell should be taller than compact (~36px).
        // This verifies the fix: expanded content is NOT clipped.
        final expandedSize = tester.getSize(inkWellsInHistory.first);
        expect(
          expandedSize.height,
          greaterThan(80.0),
          reason: 'Expanded record item should be >80px, was ${expandedSize.height}px. '
              'If clipped, the maxHeight constraint is still too tight.',
        );

        expect(tester.takeException(), isNull);

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'accordion: expanding second item collapses the first item and keeps single item expanded',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;

        final participant = participants.first;
        await tester.pumpWidget(
          MaterialApp(home: NewRecordPage(participant: participant)),
        );
        await tester.pumpAndSettle();

        final recordListWidgetFinder = find.byType(RecordListWidget);
        final inkWellsInHistory = find.descendant(
          of: recordListWidgetFinder,
          matching: find.byType(InkWell),
        );

        if (inkWellsInHistory.evaluate().length >= 2) {
          // Tap first record to expand it
          await tester.tap(inkWellsInHistory.at(0));
          await tester.pumpAndSettle();

          expect(find.byIcon(Icons.expand_less), findsOneWidget);

          // Tap second record: accordion collapses first and expands second
          await tester.tap(inkWellsInHistory.at(1));
          await tester.pumpAndSettle();

          // Exactly one item is expanded
          expect(find.byIcon(Icons.expand_less), findsOneWidget);
        }

        expect(tester.takeException(), isNull);

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  });
}

