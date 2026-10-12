import 'dart:io';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:denik_zza/screens2/event_registration_form.dart';
import 'package:denik_zza/shared/navigation/app_route_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../utils/widget_test_helpers.dart';

void main() {
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('widget_event_test_');
    FileManager(testOutputPath: tempDir.path);
    db = AppDatabase.testInMemory();
    DatabaseWrapper.useTestDriftDatabase(db);
    await ZzaAppConfig.initialize();
  });

  tearDown(() async {
    FileManager(isTesting: true);
    await db.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Event Creation Workflow (Widget Test)', () {
    testWidgets('full flow: empty state -> create form -> action detail -> back to list', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: const EventList(),
          navigatorObservers: [appRouteObserver],
        ),
      );
      await tester.pumpAndSettle();

      // 1. Initial empty state
      expect(find.byKey(const Key('EventList_empty')), findsOneWidget);
      expect(find.text('Žádné akce'), findsOneWidget);

      // 2. Tap Add Event button in AppBar
      final addBtn = find.byKey(const Key('EventList_add_button'));
      expect(addBtn, findsOneWidget);
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      // 3. We are on EventRegistrationForm
      expect(find.text('Založit akci'), findsOneWidget);
      expect(find.byKey(const Key('EventRegistrationForm_submit_button')), findsOneWidget);

      // 4. Fill form fields
      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_nadpis_input')),
        'Letní Tábor 2026',
      );
      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_popis_input')),
        'Tábor u rybníka v jižních Čechách',
      );
      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_odkdy_input')),
        '01.07.2026',
      );
      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_dokdy_input')),
        '15.07.2026',
      );
      await tester.pumpAndSettle();

      // 5. Submit form
      final submitBtn = find.byKey(const Key('EventRegistrationForm_submit_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await pumpUntilFound(tester, find.byKey(const Key('EventDetail_emptyParticipants')));
      await tester.pumpAndSettle();

      // 6. ActionDetail is pushed as replacement
      expect(find.text('Letní Tábor 2026'), findsWidgets);
      expect(find.byKey(const Key('EventDetail_emptyParticipants')), findsOneWidget);
      expect(find.text('Počet účastníků: 0'), findsOneWidget);

      // 7. Verify SQLite DB state
      final allEvents = await db.getAllZzaActions();
      expect(allEvents.length, equals(1));
      expect(allEvents.first.actionTitle, equals('Letní Tábor 2026'));
      expect(allEvents.first.actionDescription, equals('Tábor u rybníka v jižních Čechách'));

      // 8. Navigate back to EventList
      final backButton = find.byType(BackButton);
      if (backButton.evaluate().isNotEmpty) {
        await tester.tap(backButton);
      } else {
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pop();
      }
      await tester.pumpAndSettle();

      // 9. EventList now displays the newly created event
      expect(find.text('Letní Tábor 2026'), findsOneWidget);
      expect(find.byKey(const Key('EventList_empty')), findsNothing);
    });

    testWidgets('validation: fails when required title is empty', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: const EventRegistrationForm(),
          navigatorObservers: [appRouteObserver],
        ),
      );
      await tester.pumpAndSettle();

      // Submit without filling title
      await tester.tap(find.byKey(const Key('EventRegistrationForm_submit_button')));
      await tester.pumpAndSettle();

      // Verify validation message shown
      expect(find.text('Prosím zadejte nadpis'), findsOneWidget);

      // DB remains empty
      final allEvents = await db.getAllZzaActions();
      expect(allEvents, isEmpty);
    });

    testWidgets('validation: fails when end date is before start date', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: const EventRegistrationForm(),
          navigatorObservers: [appRouteObserver],
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_nadpis_input')),
        'Neplatná akce',
      );
      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_odkdy_input')),
        '20.07.2026',
      );
      await tester.enterText(
        find.byKey(const Key('EventRegistrationForm_dokdy_input')),
        '10.07.2026',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('EventRegistrationForm_submit_button')));
      await tester.pumpAndSettle();

      // Verify date error snackbar
      expect(find.text('Datum konce nesmí být dříve než datum začátku.'), findsOneWidget);

      // DB remains empty
      final allEvents = await db.getAllZzaActions();
      expect(allEvents, isEmpty);
    });
  });
}
