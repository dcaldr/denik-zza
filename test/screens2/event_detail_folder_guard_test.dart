import 'dart:io';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  group('EventDetail & EventRegistrationForm Folder Recovery', () {
    testWidgets('shows missing folder card when event folder does not exist on disk',
        (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final event = await db.getCurrentAction();
      // Set non-existent directory path
      event!.domovskyAdresarPath = 'non_existent_folder_path_xyz';
      await db.updateEvent(action: event);

      await tester.pumpWidget(
        MaterialApp(
          home: ActionDetail(action: event),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('EventDetail_missingFolderCard')), findsOneWidget);
      expect(find.byKey(const Key('EventDetail_pickFolderButton')), findsOneWidget);
      expect(find.byKey(const Key('EventDetail_recreateFolderButton')), findsOneWidget);
      expect(find.byKey(const Key('EventDetail_editButton')), findsOneWidget);
    });

    testWidgets('hides missing folder card when event folder exists on disk',
        (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final event = await db.getCurrentAction();

      // Use an existing directory on disk to simulate valid directory
      event!.domovskyAdresarPath = Directory.current.path;
      await db.updateEvent(action: event);

      await tester.pumpWidget(
        MaterialApp(
          home: ActionDetail(action: event),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('EventDetail_missingFolderCard')), findsNothing);
    });

    testWidgets('hides missing folder card when event has no custom folder (fresh event / default storage)',
        (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final event = await db.getCurrentAction();

      event!.domovskyAdresarPath = null;
      await db.updateEvent(action: event);

      await tester.pumpWidget(
        MaterialApp(
          home: ActionDetail(action: event),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('EventDetail_missingFolderCard')), findsNothing);
    });

    testWidgets('ActionDetail displays dual empty state action cues when no participants exist',
        (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final event = MemoryAction(
        idAkce: 9999,
        nadpis: 'Prazdny Tabor',
        odkdy: DateTime(2026, 7, 1),
        dokdy: DateTime(2026, 7, 10),
        domovskyAdresarPath: Directory.current.path,
      );
      await db.addEvent(event);

      await tester.pumpWidget(
        MaterialApp(
          home: ActionDetail(action: event),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('EventDetail_emptyParticipants')), findsOneWidget);
      expect(find.byKey(const Key('EventDetail_empty_csvImportButton')), findsOneWidget);
      expect(find.byKey(const Key('EventDetail_empty_addParticipantButton')), findsOneWidget);
      expect(find.text('Nahrát z CSV'), findsOneWidget);
      expect(find.text('Přidat ručně'), findsOneWidget);
    });
  });
}
