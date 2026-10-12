import 'dart:io';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';
import '../utils/widget_test_helpers.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('event_sync_test_');
    FileManager(isTesting: true);
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  tearDown(() async {
    FileManager(isTesting: true);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Case 1: Event Pin & FileManager Sync Drift Guard', () {
    testWidgets('Toggling event pin in EventList synchronizes SQLite cache and FileManager directory', (tester) async {
      final dir1 = Directory('${tempDir.path}/action_1')..createSync();
      final dir2 = Directory('${tempDir.path}/action_2')..createSync();

      final db = DatabaseWrapper.getDatabase();

      await db.addEvent(MemoryAction(
        idAkce: 101,
        nadpis: 'Letní Tábor 2026',
        odkdy: DateTime(2026, 7, 1),
        dokdy: DateTime(2026, 7, 15),
        domovskyAdresarPath: dir1.path,
      ));
      await db.addEvent(MemoryAction(
        idAkce: 102,
        nadpis: 'Zimní Soustředění 2026',
        odkdy: DateTime(2026, 12, 1),
        dokdy: DateTime(2026, 12, 10),
        domovskyAdresarPath: dir2.path,
      ));

      final allActions = await db.getAllZzaActions();
      final action1 = allActions.firstWhere((a) => a.nadpis == 'Letní Tábor 2026');
      final action2 = allActions.firstWhere((a) => a.nadpis == 'Zimní Soustředění 2026');

      await tester.pumpWidget(const MaterialApp(home: EventList()));
      await tester.pumpAndSettle();

      final action1Item = find.byKey(Key('EventList_select_action_${action1.idAkce}'));
      final pinButton1 = find.descendant(of: action1Item, matching: find.byType(IconButton));

      // 1. Pin Action 1
      await tester.tap(pinButton1);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump();

      expect(await db.getCurrentEventID(), action1.idAkce);
      expect(FileManager().eventDir?.path, dir1.path);

      // 2. Pin Action 2
      final action2Item = find.byKey(Key('EventList_select_action_${action2.idAkce}'));
      final pinButton2 = find.descendant(of: action2Item, matching: find.byType(IconButton));
      await pumpUntilFound(tester, pinButton2);

      await tester.tap(pinButton2);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump();

      expect(await db.getCurrentEventID(), action2.idAkce);
      expect(FileManager().eventDir?.path, dir2.path);

      // 3. Unpin Action 2
      await pumpUntilFound(tester, pinButton2);
      await tester.tap(pinButton2);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump();

      expect(await db.getCurrentEventID(), isNull);
      expect(FileManager().eventDir, isNull);
    });
  });
}
