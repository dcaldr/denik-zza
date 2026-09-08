import 'dart:io';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:denik_zza/screens2/event_registration_form.dart';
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

    testWidgets('EventRegistrationForm exposes folder path and pick folder button',
        (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final event = await db.getCurrentAction();

      await tester.pumpWidget(
        MaterialApp(
          home: EventRegistrationForm(action: event),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('EventRegistrationForm_folderPath_text')), findsOneWidget);
      expect(find.byKey(const Key('EventRegistrationForm_pickFolder_button')), findsOneWidget);
    });
  });
}
