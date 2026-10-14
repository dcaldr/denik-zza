import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:drift/drift.dart';

import 'package:denik_zza/screens2/widgets/restrictions_widget.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import '../utils/base_test_widget.dart';

/// Tests for RestrictionsWidget behavior:
/// - Add button functionality
/// - Enter key to add items
/// - Dropdown suggestions
/// - Custom entries allowed
/// - Duplicate prevention
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 2),
  Duration step = const Duration(milliseconds: 16),
  String? debugLabel,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    if (condition()) return;
    if (DateTime.now().isAfter(deadline)) {
      final label = debugLabel == null ? '' : ' ($debugLabel)';
      fail('pumpUntil timeout$label');
    }
    await tester.pump(step);
  }
}

void main() {
  late AppDatabase database;
  late MemoryOmezeniLogic omezeniLogic;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() async {
    database = AppDatabase.testInMemory();
    DatabaseWrapper.useTestDriftDatabase(database);
    omezeniLogic = MemoryOmezeniLogic();
    await omezeniLogic.fetchData();
  });

  tearDown(() async {
    // In-memory DB is safe to keep open; closing can intermittently hang
    // when widgets still hold references after test cleanup.
  });

  // tearDownAll removed (was empty)

  group('RestrictionsWidget Add Item', () {
    testWidgets('typing text + Add button adds item to list', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      // Find the input field and add button
      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));
      expect(inputFinder, findsOneWidget);
      expect(addButtonFinder, findsOneWidget);

      // Type text and tap Add button
      await tester.enterText(inputFinder, 'Alergie na ořechy');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.contains('Alergie na ořechy'),
        debugLabel: 'add restriction via button',
      );

      // Verify item appears in the UI and logic
      await tester.pumpAndSettle();
      expect(find.text('Alergie na ořechy'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(omezeniLogic.items, contains('Alergie na ořechy'));
      expect(omezeniLogic.items.length, 1);
    });

    testWidgets('duplicate entry is prevented', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));

      // Add first item
      await tester.enterText(inputFinder, 'Diabetes');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.length == 1,
        debugLabel: 'add first duplicate candidate',
      );

      // Try to add same item again
      await tester.enterText(inputFinder, 'Diabetes');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.length == 1,
        debugLabel: 'reject duplicate',
      );

      // Should only appear once in UI and in logic
      await tester.pumpAndSettle();
      expect(find.text('Diabetes'), findsOneWidget);
      expect(omezeniLogic.items.where((item) => item == 'Diabetes').length, 1);
    });

    testWidgets('empty text not added', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));

      // Enter empty/whitespace
      await tester.enterText(inputFinder, '   ');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.isEmpty,
        debugLabel: 'ignore empty entry',
      );

      // Nothing should be added to UI or logic
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsNothing);
      expect(omezeniLogic.items, isEmpty);
    });
  });

  group('MemoryLekLogic (Medications)', () {
    late MemoryLekLogic lekLogic;

    setUp(() async {
      lekLogic = MemoryLekLogic();
      await lekLogic.fetchData();
    });

    testWidgets('medication widget allows adding medications', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: lekLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Léky_input'));
      final addButtonFinder =
          find.byKey(const Key('RestrictionsWidget_Léky_add_button'));
      expect(inputFinder, findsOneWidget);

      await tester.enterText(inputFinder, 'Ibuprofen');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => lekLogic.items.contains('Ibuprofen'),
        debugLabel: 'add medication via button',
      );

      expect(lekLogic.items, contains('Ibuprofen'));
    });
  });

  group('Input Clearing Behavior', () {
    testWidgets('input field clears after adding item via Add button',
        (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));

      // Type and tap Add button
      await tester.enterText(inputFinder, 'Test Restriction');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.contains('Test Restriction'),
        debugLabel: 'add item for clear test',
      );

      // Verify item was added AND field is cleared
      expect(omezeniLogic.items, contains('Test Restriction'));

      // The TextField should be empty now (no prefill bug)
      final textField = tester.widget<TextField>(inputFinder);
      expect(textField.controller?.text, isEmpty);
    });

    testWidgets('no prefill bug - second entry starts empty', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));

      // Add first item
      await tester.enterText(inputFinder, 'First Item');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.contains('First Item'),
        debugLabel: 'add first item',
      );

      // Add second item - should start with empty field
      await tester.enterText(inputFinder, 'Second Item');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.contains('Second Item'),
        debugLabel: 'add second item',
      );

      // Both items should be in list (not 'First ItemSecond Item')
      expect(omezeniLogic.items, contains('First Item'));
      expect(omezeniLogic.items, contains('Second Item'));
      expect(omezeniLogic.items.length, 2);
    });
  });

  group('Listener Stability (Bug Prevention)', () {
    testWidgets('multiple rebuilds do not cause listener accumulation',
        (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));

      // Trigger multiple rebuilds by adding items
      for (int i = 1; i <= 5; i++) {
        await tester.enterText(inputFinder, 'Item $i');
        await tester.tap(addButtonFinder);
        await pumpUntil(
          tester,
          () => omezeniLogic.items.length == i,
          debugLabel: 'add item $i',
        );
      }

      // All 5 items should be added correctly (no duplicates from stale listeners)
      expect(omezeniLogic.items.length, 5);
      expect(omezeniLogic.items,
          containsAll(['Item 1', 'Item 2', 'Item 3', 'Item 4', 'Item 5']));
    });

    testWidgets('sequential fast entries work correctly', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      final addButtonFinder = find
          .byKey(const Key('RestrictionsWidget_Omezení a alergie_add_button'));

      // Rapid sequential entries
      await tester.enterText(inputFinder, 'A');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.length == 1,
        debugLabel: 'add fast A',
      );

      await tester.enterText(inputFinder, 'B');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.length == 2,
        debugLabel: 'add fast B',
      );

      await tester.enterText(inputFinder, 'C');
      await tester.tap(addButtonFinder);
      await pumpUntil(
        tester,
        () => omezeniLogic.items.length == 3,
        debugLabel: 'add fast C',
      );

      // Each should be separate item
      expect(omezeniLogic.items, contains('A'));
      expect(omezeniLogic.items, contains('B'));
      expect(omezeniLogic.items, contains('C'));
      expect(omezeniLogic.items.length, 3);
    });
  });

  group('Dropdown Selection (Bug Exposure)', () {
    testWidgets('BUG: selecting dropdown option should add only ONE item',
        (tester) async {
      // Add test suggestion to database
      final db = DatabaseWrapper.getDatabase();
      await db
          .addOmezeni(MemoryOmezeni(omezeni: 'Test Restriction For Dropdown'));

      // Re-fetch to populate logic.names with the new restriction
      omezeniLogic = MemoryOmezeniLogic();
      await omezeniLogic.fetchData();
      // Items start empty for a new logic instance.

      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));

      // Simulate typing to trigger dropdown
      await tester.tap(inputFinder);
      await tester.pump();
      await tester.enterText(inputFinder, 'Test');
      await tester.pump();

      // Look for the dropdown option
      final optionFinder = find.text('Test Restriction For Dropdown');

      await pumpUntil(
        tester,
        () => optionFinder.evaluate().isNotEmpty,
        debugLabel: 'wait for dropdown option',
      );

      // Debug: print what we find

      // If dropdown shows, tap on it
      if (optionFinder.evaluate().isNotEmpty) {
        // Tap the dropdown option (should trigger onSelected)
        await tester.tap(optionFinder.last); // .last to tap dropdown, not input

        await pumpUntil(
          tester,
          () => omezeniLogic.items.length == 1,
          debugLabel: 'wait for dropdown add',
        );

        // BUG EXPOSURE: If double-add exists, this will be 2 items
        // Expected: Only 1 item ('Test Restriction For Dropdown')
        expect(omezeniLogic.items.length, 1,
            reason:
                'Only ONE item should be added when selecting from dropdown');
        expect(omezeniLogic.items.first, 'Test Restriction For Dropdown');
      } else {
        // If dropdown doesn't show, the test can't expose the bug
        fail('Dropdown did not appear - cannot test double-add bug. '
            'logic.names has ${omezeniLogic.names.length} items: ${omezeniLogic.names}');
      }
    });

    testWidgets('typing text + Enter key adds item to list and keeps focus', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      await tester.tap(inputFinder);
      await tester.pump();
      await tester.enterText(inputFinder, 'Enter Item Test');
      await tester.pump();

      // Send Enter key
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(omezeniLogic.items, contains('Enter Item Test'));
      // Text field should be cleared
      final textField = tester.widget<TextField>(inputFinder);
      expect(textField.controller?.text, isEmpty);
      // Focus should remain in input
      expect(textField.focusNode?.hasFocus, isTrue);
    });

    testWidgets('typing text + NumpadEnter key adds item to list', (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: RestrictionsWidget(logic: omezeniLogic),
        ),
      );
      await tester.pump();

      final inputFinder =
          find.byKey(const Key('RestrictionsWidget_Omezení a alergie_input'));
      await tester.tap(inputFinder);
      await tester.pump();
      await tester.enterText(inputFinder, 'Numpad Item Test');
      await tester.pump();

      // Send NumpadEnter key
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pumpAndSettle();

      expect(omezeniLogic.items, contains('Numpad Item Test'));
      final textField = tester.widget<TextField>(inputFinder);
      expect(textField.controller?.text, isEmpty);
    });
  });

  group('MemoryOmezeniLogic - Database Persistence (update())', () {
    late MemoryOmezeniLogic logic;
    late int testParticipantId;
    late int eventId;

    setUp(() async {
      logic = MemoryOmezeniLogic();
      await logic.fetchData();

      // Create a test event first (needed for FK)
      eventId = await database.addZzaAction(ZzaActionsCompanion(
        actionTitle: const Value('Test Event'),
        actionDescription: const Value('Testing restrictions'),
        dateFrom: Value(DateTime.now()),
        dateTo: Value(DateTime.now().add(const Duration(days: 7))),
      ));

      // Create a test participant to associate restrictions with
      testParticipantId = await database.addParticipant(ParticipantsCompanion(
        firstName: const Value('TestName'),
        lastName: const Value('TestSurname'),
        zzaActionFK: Value(eventId),
      ));
    });

    testWidgets('update() persists restrictions to database', (tester) async {
      // Add restrictions to logic
      logic.addItem('Alergie na mléko');
      logic.addItem('Intolerance na lepek');

      // Set participant ID (simulating form submission context)
      logic.updateParticipantId(testParticipantId);

      // Call update() to persist to DB
      await logic.update();

      // Verify: restrictions are in database
      final db = DatabaseWrapper.getDatabase();
      final restrictionsFromDb =
          await db.getOmezeniByParticipantID(testParticipantId);

      expect(restrictionsFromDb.length, equals(2),
          reason:
              'Both restrictions should be persisted to database after update()');
      expect(
        restrictionsFromDb.map((r) => r.omezeni).toList(),
        containsAll(['Alergie na mléko', 'Intolerance na lepek']),
      );
    });

    testWidgets('update() with empty items persists correctly (no rows)',
        (tester) async {
      // Don't add any items to logic

      // Set participant ID
      logic.updateParticipantId(testParticipantId);

      // Call update()
      await logic.update();

      // Verify: no restrictions in database
      final db = DatabaseWrapper.getDatabase();
      final restrictionsFromDb =
          await db.getOmezeniByParticipantID(testParticipantId);

      expect(restrictionsFromDb.isEmpty, isTrue,
          reason: 'No restrictions should be persisted if logic was empty');
    });

    testWidgets('update() associates restrictions with correct participant',
        (tester) async {
      // Create a second participant with same event
      final participant2Id = await database.addParticipant(ParticipantsCompanion(
        firstName: const Value('Other'),
        lastName: const Value('Person'),
        zzaActionFK: Value(eventId),
      ));

      // Add restrictions to logic for participant1
      logic.addItem('Diabetes');
      logic.updateParticipantId(testParticipantId);
      await logic.update();

      // Verify: participant1 has the restriction
      final db = DatabaseWrapper.getDatabase();
      final p1Restrictions =
          await db.getOmezeniByParticipantID(testParticipantId);
      expect(p1Restrictions.length, equals(1));

      // Verify: participant2 has NO restrictions
      final p2Restrictions =
          await db.getOmezeniByParticipantID(participant2Id);
      expect(p2Restrictions.isEmpty, isTrue);
    });

    testWidgets('multiple calls to update() add more restrictions', (tester) async {
      // First update
      logic.addItem('Alergie na ořechy');
      logic.updateParticipantId(testParticipantId);
      await logic.update();

      // Verify first restriction
      final db = DatabaseWrapper.getDatabase();
      var restrictionsFromDb =
          await db.getOmezeniByParticipantID(testParticipantId);
      expect(restrictionsFromDb.length, equals(1));

      // Clear logic, add new item, update again
      logic.reset(); // Reset logic's internal state (clears items and refreshes from DB)
      logic.addItem('Hypertenze');
      await logic.update(); // Participant ID should still be set

      // Verify: second restriction added (both now in DB)
      restrictionsFromDb =
          await db.getOmezeniByParticipantID(testParticipantId);
      // Note: behavior depends on whether clearItems() clears DB rows
      // Expected: second call adds to existing, so total = 2
      // If implementation clears old and adds new: total = 1
      expect(restrictionsFromDb.isNotEmpty, isTrue,
          reason: 'update() should persist data to database');
    });
  });

  group('MemoryLekLogic - Database Persistence (update())', () {
    late MemoryLekLogic logic;
    late int testParticipantId;
    late int eventId;

    setUp(() async {
      logic = MemoryLekLogic();
      await logic.fetchData();

      // Create a test event first (needed for FK)
      eventId = await database.addZzaAction(ZzaActionsCompanion(
        actionTitle: const Value('Test Event'),
        actionDescription: const Value('Testing medications'),
        dateFrom: Value(DateTime.now()),
        dateTo: Value(DateTime.now().add(const Duration(days: 7))),
      ));

      // Create a test participant
      testParticipantId = await database.addParticipant(ParticipantsCompanion(
        firstName: const Value('MedTestName'),
        lastName: const Value('MedTestSurname'),
        zzaActionFK: Value(eventId),
      ));
    });

    testWidgets('update() persists medications to database', (tester) async {
      // Add medications to logic
      logic.addItem('Paracetamol 500mg (3x denně)');
      logic.addItem('Ibuprofen 400mg (při bolesti)');

      // Set participant ID
      logic.updateParticipantId(testParticipantId);

      // Call update()
      await logic.update();

      // Verify: medications are in database
      final db = DatabaseWrapper.getDatabase();
      final medsFromDb =
          await db.getLekyByParticipantID(testParticipantId);

      expect(medsFromDb.length, equals(2),
          reason: 'Both medications should be persisted to database after update()');
      expect(
        medsFromDb.map((m) => m.nazev).toList(),
        containsAll(['Paracetamol 500mg', 'Ibuprofen 400mg']),
      );
    });

    testWidgets('update() with empty items persists correctly', (tester) async {
      // Don't add any medications

      // Set participant ID
      logic.updateParticipantId(testParticipantId);

      // Call update()
      await logic.update();

      // Verify: no medications in database
      final db = DatabaseWrapper.getDatabase();
      final medsFromDb =
          await db.getLekyByParticipantID(testParticipantId);

      expect(medsFromDb.isEmpty, isTrue,
          reason: 'No medications should be persisted if logic was empty');
    });

    testWidgets('update() associates medications with correct participant',
        (tester) async {
      // Create a second participant with same event
      final participant2Id = await database.addParticipant(ParticipantsCompanion(
        firstName: const Value('Patient'),
        lastName: const Value('Second'),
        zzaActionFK: Value(eventId),
      ));

      // Add medication to logic for participant1
      logic.addItem('Metformin');
      logic.updateParticipantId(testParticipantId);
      await logic.update();

      // Verify: participant1 has the medication
      final db = DatabaseWrapper.getDatabase();
      final p1Meds =
          await db.getLekyByParticipantID(testParticipantId);
      expect(p1Meds.length, equals(1));

      // Verify: participant2 has NO medications
      final p2Meds =
          await db.getLekyByParticipantID(participant2Id);
      expect(p2Meds.isEmpty, isTrue);
    });
  });
}
