import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/shared/navigation/app_route_observer.dart';
import 'package:drift/drift.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  setUp(() async {
    FileManager(isTesting: true);
    await ZzaAppConfig.initialize();
  });

  Widget buildScaffoldWithDrawer() {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Test Screen')),
        drawer: const AppDrawer(),
        body: const Center(child: Text('Content')),
      ),
      navigatorObservers: [appRouteObserver],
    );
  }

  group('AppDrawer Gating & Navigation Workflow (Widget Test)', () {
    testWidgets('Gating when NO event is active: disables event-dependent items', (tester) async {
      final db = AppDatabase.testInMemory();
      DatabaseWrapper.useTestDriftDatabase(db);

      await tester.pumpWidget(buildScaffoldWithDrawer());
      await tester.pumpAndSettle();

      // Open the drawer
      final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      // Verify header
      expect(find.text('Deník ZZA'), findsOneWidget);

      // Verify disabled main workflow items and their gating warning subtitles
      expect(find.text('Nejprve vytvořte akci'), findsNWidgets(3)); // new record, participant list, print center

      final newRecordTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_new_record')));
      expect(newRecordTile.enabled, isFalse);

      final participantListTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_participant_list')));
      expect(participantListTile.enabled, isFalse);

      final printCenterTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_print_center')));
      expect(printCenterTile.enabled, isFalse);

      // Expand "PŘÍPRAVA AKCE" section
      await tester.tap(find.byKey(const Key('AppDrawer_priprava')));
      await tester.pumpAndSettle();

      // Check registration & CSV import require event
      expect(find.text('Vyžaduje akci'), findsNWidgets(2));
      final newParticipantTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_new_participant')));
      expect(newParticipantTile.enabled, isFalse);
      final csvImportTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_csv_import')));
      expect(csvImportTile.enabled, isFalse);

      // "Nová akce" is always enabled and navigates to EventRegistrationForm
      final addEventTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_add_event')));
      expect(addEventTile.enabled, isTrue);

      await tester.tap(find.byKey(const Key('AppDrawer_add_event')));
      await tester.pumpAndSettle();
      expect(find.text('Založit akci'), findsOneWidget);

      await db.close();
    });

    testWidgets('Gating when event IS active but has NO participants', (tester) async {
      final db = AppDatabase.testInMemory();
      DatabaseWrapper.useTestDriftDatabase(db);

      // Insert event and set current event
      final eventId = await db.addZzaAction(ZzaActionsCompanion(
        actionTitle: const Value('Prázdná akce bez lidí'),
        dateFrom: Value(DateTime.now()),
        dateTo: Value(DateTime.now().add(const Duration(days: 3))),
      ));
      await db.updateCache(CacheCompanion(
        id: const Value(1),
        currentActionID: Value(eventId),
      ));

      await tester.pumpWidget(buildScaffoldWithDrawer());
      await tester.pumpAndSettle();

      final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      // Participant list and print center are enabled because event exists
      final participantListTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_participant_list')));
      expect(participantListTile.enabled, isTrue);

      final printCenterTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_print_center')));
      expect(printCenterTile.enabled, isTrue);

      // New record is disabled because there are no participants
      final newRecordTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_new_record')));
      expect(newRecordTile.enabled, isFalse);
      expect(find.text('Nejprve přidejte účastníky'), findsOneWidget);

      // Expand "ZDRAVOTNICKÝ FILTR" section
      await tester.tap(find.byKey(const Key('AppDrawer_filtr')));
      await tester.pumpAndSettle();

      // Intake form is disabled because no participants
      final intakeTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_intake_form')));
      expect(intakeTile.enabled, isFalse);
      expect(find.text('Vyžaduje akci a účastníky'), findsOneWidget);

      await db.close();
    });

    testWidgets('Full navigation when event WITH participants is active', (tester) async {
      // Sets up test event with 10 participants
      final db = await HardcodedTestSetup.setupTestData();

      await tester.pumpWidget(buildScaffoldWithDrawer());
      await tester.pumpAndSettle();

      final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      // All main items are enabled
      final newRecordTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_new_record')));
      expect(newRecordTile.enabled, isTrue);

      final participantListTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_participant_list')));
      expect(participantListTile.enabled, isTrue);

      final printCenterTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_print_center')));
      expect(printCenterTile.enabled, isTrue);

      // Tapping "Nový záznam úrazu" navigates to NewRecordPage
      await tester.tap(find.byKey(const Key('AppDrawer_new_record')));
      await tester.pumpAndSettle();
      expect(find.text('Nový záznam úrazu'), findsOneWidget);

      // Return to drawer test by popping
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();

      // Reopen drawer to test medical filter
      final scaffoldState2 = tester.state<ScaffoldState>(find.byType(Scaffold));
      scaffoldState2.openDrawer();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('AppDrawer_filtr')));
      await tester.pumpAndSettle();

      final intakeTile = tester.widget<ListTile>(find.byKey(const Key('AppDrawer_intake_form')));
      expect(intakeTile.enabled, isTrue);

      await tester.tap(find.byKey(const Key('AppDrawer_intake_form')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('IntakeForm_title_text')), findsOneWidget);

      await db.close();
    });
  });
}
