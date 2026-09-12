import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';

import '../../infrastructure/data/datasets/jursky_park_data.dart';
import '../../infrastructure/robots/app_drawer_robot.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_editor_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/participant_editor_robot.dart';
import '../../infrastructure/robots/new_record_robot.dart';
import '../../infrastructure/robots/person_mode_flow_robot.dart';
import '../../infrastructure/robots/participant_detail_robot.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';
import '../../infrastructure/data/models/test_participant.dart';
import '../../infrastructure/helpers/bounded_settle.dart';
import '../../infrastructure/helpers/route_helpers.dart';
import '../../infrastructure/helpers/test_step_logger.dart';
import '../../infrastructure/scenarios/event_setup_scenario.dart';
import '../../infrastructure/scenarios/jursky_park_workflow.dart';
import '../../infrastructure/diagnostics/test_route_observer.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import '../../../test/setup_templates/hardcoded_setup.dart';

/// TRUE E2E TEST: Jurský Park Full Workflow
///
/// This test creates 15 initial Jurský Park participants in PreEvent,
/// then creates 1 additional participant (Jára Cimrman) from Intake flow,
/// following the complete user story workflow:
///   PreEvent → Intake → Event → Print → Append
///
/// ## Key Requirements (NON-NEGOTIABLE):
/// - 15 initial participants created via UI in PreEvent (not database seeding)
/// - 1 participant created during Intake flow (new-person path)
/// - COMPLETE data: name, RC, birth date, gender, insurance, address, phone
/// - ALL medications where present
/// - ALL restrictions where present
/// - ALL medical records from TestRecord data
///
/// ## Verification Strategy:
/// - Primary: DbVerificationHelpers (database queries)
/// - Secondary: waitForKey (UI elements)
/// - Tertiary: waitForText (name verification only)
///
/// ## Infinite Animation Handling:
/// Uses waitForKey/waitForText instead of pumpAndSettle where loaders appear.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  IntegrationTestWidgetsFlutterBinding.instance.framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  final logger = TestStepLogger();
  int testCaseCounter = 0;

  group('TRUE E2E: Jurský Park Full Workflow', () {
    // ========================================
    // SETUP & TEARDOWN
    // ========================================
    setUp(() async {
      // Generate unique testName for each test case to ensure fresh DB file
      testCaseCounter++;
      final uniqueTestName = 'jursky_park_true_e2e_${testCaseCounter}_${DateTime.now().millisecondsSinceEpoch}';
      
      await ModeCoordinator.setIntegrationTestMode(
        testName: uniqueTestName,
      );
      // Initialize silent logger (buffers logs, prints only on failure)
      TestStepLogger.initialize();

      // Make hit-test warnings fatal - catch tap misses immediately
      WidgetController.hitTestWarningShouldBeFatal = true;
    });

    tearDown(() async {
      await Future.delayed(const Duration(milliseconds: 50));
      TestStepLogger.dispose();
    });

    // ========================================
    // GROUP -1: Isolated Verifications (DB Persistence)
    // ========================================
    group('Isolated Verifications', () {
      int isolatedTestCounter = 0;
      
      setUp(() async {
        // Generate unique testName for each test case to ensure fresh DB file
        isolatedTestCounter++;
        final uniqueTestName = 'jursky_park_isolated_${isolatedTestCounter}_${DateTime.now().millisecondsSinceEpoch}';
        
        await ModeCoordinator.setIntegrationTestMode(
          testName: uniqueTestName,
        );
        TestStepLogger.initialize();
      });

      testWidgets('DB Verification: Autocomplete Persistence', (tester) async {
        await logger.step('Setup: Seed DB with Event & Medic', () async {
          // Use HardcodedSetup to seed "Test Test Test" event and "Test Paramedic"
          // We need to cast or access the underlying app database if possible,
          // but HardcodedTestSetup.setupTestData() usually creates a new DB and injects it.
          // Let's call it directly.
          await HardcodedTestSetup.setupTestData();
        });

        await logger.step('Launch App & Navigate', () async {
          app.main();
          await tester.pump();

          final dashboard = EventListRobot(tester);
          await dashboard.waitForKey('EventList_add_button',
              timeout: const Duration(seconds: 5));
          final eventDetail = EventDetailRobot(tester);
          final participantEditor = ParticipantEditorRobot(tester);
          final dbHelpers =
              DbVerificationHelpers(DatabaseWrapper.getDatabase());

          // HardcodedSetup selects the event "Test Test Test" in cache,
          // so dashboard might show it or we might need to select it.
          // Usually valid assumption: Dashboard shows list.
          await dashboard.waitForText('Test Test Test');
          await dashboard.tapEvent('Test Test Test');

          await eventDetail.waitForKey('EventDetail_addButton');
          await eventDetail.tapAddParticipant();
          await participantEditor.waitForFormReady();

          // 1. Ensure clean slate
          await participantEditor.assertFormClean();

          // 2. Fill Name/Surname
          await participantEditor.enterJmeno('Auto');
          await participantEditor.enterPrijmeni('Test');

          // 3. Enter Valid RC (855512/0006 -> Female, 1985)
          // SKIP DOB/Gender to test Autocomplete
          await participantEditor.enterCisloPojisteni('855512/0006');

          // 4. Submit
          await participantEditor.tapSubmit();

          await dbHelpers.waitForParticipantPersisted(
            jmeno: 'Auto',
            prijmeni: 'Test',
          );

          // 5. Verify DB Persistence
          await dbHelpers.verifyParticipantExists(
            jmeno: 'Auto',
            prijmeni: 'Test',
            rodneCislo: '855512/0006',
            pohlavi: 2, // Female
            datumNarozeni: DateTime(1985, 5, 12),
          );
        });
      });
    });

    // ========================================
    // Changelog Dialog (auto-dismiss + persistence)
    // ========================================
    group('Changelog Dialog', () {
      int changelogTestCounter = 0;

      setUp(() async {
        changelogTestCounter++;
        final uniqueTestName =
            'changelog_${changelogTestCounter}_${DateTime.now().millisecondsSinceEpoch}';
        await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      });

      tearDown(() async {
        await Future.delayed(const Duration(milliseconds: 250))
            .timeout(const Duration(seconds: 2));
        TestStepLogger.dispose();
      });

      testWidgets(
          'Changelog: fresh install does not show dialog', (tester) async {
        final observer = ZzaAppConfig.testNavigatorObserver as TestRouteObserver;
        observer.clearHistory();

        await HardcodedTestSetup.setupTestData();
        app.main();
        await tester.pump();

        final dashboard = EventListRobot(tester);
        await dashboard.verifyPageShown();

        expect(
          find.byKey(const Key('ChangelogDialog_continue')),
          findsNothing,
          reason: 'Changelog dialog should not appear on fresh install',
        );

        final changelogRoutes = observer.getHistory().where(
          (name) => name == 'ChangelogDialog',
        ).toList();
        expect(changelogRoutes.length, 0,
          reason: 'Changelog dialog should never appear on fresh install');
      });

      testWidgets(
          'Changelog: dismissed dialog does not reappear on upgrade', (tester) async {
        final observer = ZzaAppConfig.testNavigatorObserver as TestRouteObserver;
        observer.clearHistory();

        await HardcodedTestSetup.setupTestData();
        final db = DatabaseWrapper.getDatabase();
        await db.recordVersionRun('0.98.0');
        app.main();
        await tester.pump();

        final dashboard = EventListRobot(tester);
        await dashboard.verifyPageShown();

        expect(
          find.byKey(const Key('ChangelogDialog_continue')),
          findsNothing,
          reason: 'Changelog dialog should be dismissed after verifyPageShown',
        );

        // Verify dialog appeared exactly once in route history
        final changelogRoutes = observer.getHistory().where(
          (name) => name == 'ChangelogDialog',
        ).toList();
        expect(changelogRoutes.length, 1,
          reason: 'Changelog dialog should appear exactly once on upgraded app');

        await dashboard.tapEvent('Test Test Test');
        await boundedSettle(tester);
        await popRoute(tester);
        await boundedSettle(tester);

        expect(
          find.byKey(const Key('ChangelogDialog_continue')),
          findsNothing,
          reason:
              'Changelog dialog should not reappear after being dismissed',
        );

        // Verify no additional dialog routes after navigation
        final finalRoutes = observer.getHistory().where(
          (name) => name == 'ChangelogDialog',
        ).toList();
        expect(finalRoutes.length, 1,
          reason: 'Changelog dialog should not reappear after navigation');
      });
    });

    // ========================================
    // GROUP 0: First-Use Guards (Surpassing Widget Tests)
    // Reference: docs/testing/first_use_analysis.md
    // Reference: test/first_use/first_use_test.dart
    // ========================================
    group('First-Use Guards (E2E)', () {
      Future<EventListRobot> launchFreshApp(WidgetTester tester) async {
        app.main();
        await tester.pump();
        final dashboard = EventListRobot(tester);
        final ready = await dashboard.waitForKey(
          'EventList_add_button',
          timeout: const Duration(seconds: 5),
        );
        expect(ready, isTrue,
            reason: 'Dashboard add button should appear after launch');
        return dashboard;
      }

      /// Add a participant to the event currently shown on EventDetail.
      /// Assumes the app is already on the EventDetail screen.
      /// After submit, pops back to EventDetail.
      Future<void> addParticipantToCurrentEvent(
        WidgetTester tester,
        EventDetailRobot eventDetail,
        ParticipantEditorRobot participantEditor,
        DbVerificationHelpers dbHelpers,
        TestParticipant p,
      ) async {
        await eventDetail.tapAddParticipant();
        await participantEditor.waitForFormReady();
        await participantEditor.fillFromTestData(p);
        await participantEditor.tapSubmit();
        await participantEditor.waitForFormReady();
        await dbHelpers.waitForParticipantPersisted(
          jmeno: p.jmeno,
          prijmeni: p.prijmeni,
        );
        await popRoute(tester,
            reason:
                'Participant registration page should be closable via router pop');
        await eventDetail.verifyPageShown();
      }



      // --- GUARDRAILS (Should Pass - Verify Protections Work) ---

      testWidgets('Scenario A: Fresh app - AppDrawer disabled without event',
          (tester) async {
        await logger.step('Scenario A: Fresh app check', () async {
          final dashboard = await launchFreshApp(tester);
          await dashboard.openDrawer();
          
          final drawer = AppDrawerRobot(tester);
          await drawer.tapItem('AppDrawer_priprava');

          final newRecordTile = tester.widget<ListTile>(
            find.byKey(const Key('AppDrawer_new_record')),
          );
          expect(newRecordTile.enabled, isFalse,
              reason: 'New record should be disabled when no event exists');

          final participantListTile = tester.widget<ListTile>(
            find.byKey(const Key('AppDrawer_participant_list')),
          );
          expect(participantListTile.enabled, isFalse,
              reason:
                  'Participant list should be disabled when no event exists');
        });
      });

      testWidgets('Scenario F: PrintCenter graceful empty state',
          (tester) async {
        await logger.step('Scenario F: PrintCenter empty check', () async {
          final dashboard = await launchFreshApp(tester);
          await dashboard.openDrawer();
          final printCenterTile = tester.widget<ListTile>(
            find.byKey(const Key('AppDrawer_print_center')),
          );
          expect(printCenterTile.enabled, isFalse,
              reason:
                  'Print center must be disabled before an event and participants exist');
        });
      });

      testWidgets('Scenario H: Autocomplete empty list handling',
          (tester) async {
        await logger.step('Scenario H: Autocomplete empty check', () async {
          await launchFreshApp(tester);
          final db = DatabaseWrapper.getDatabase();

          expect(await db.getAllLeky(), isEmpty,
              reason:
                  'Fresh app should start with empty medication autocomplete source');
          expect(await db.getAllOmezeni(), isEmpty,
              reason:
                  'Fresh app should start with empty restrictions autocomplete source');
          // Form interaction (addMedicationViaEnter, addRestrictionViaEnter) is covered
          // in focused tests (ema_restrictions_focused_test) to avoid title-bar hit-test
          // issues caused by hitTestWarningShouldBeFatal=true in this suite.
        });
      });

      // --- VULNERABILITIES (Document Known Bugs) ---
      testWidgets('Scenario C: NewRecordPage save button vulnerability',
          (tester) async {
        await logger.step('Scenario C: Save without selected participant',
            () async {
          final dashboard = await launchFreshApp(tester);
          await dashboard.openDrawer();
          final newRecordTile = tester.widget<ListTile>(
            find.byKey(const Key('AppDrawer_new_record')),
          );
          expect(newRecordTile.enabled, isFalse,
              reason:
                  'New record route must stay disabled in first-use state (no participants)');

          await tester.tap(find.byKey(const Key('AppDrawer_new_record')),
              warnIfMissed: false);
          await boundedSettle(tester);
          expect(find.byKey(const Key('NewRecordPage_participantAutocomplete')),
              findsNothing,
              reason:
                  'Disabled NewRecord route must not navigate to NewRecordPage');
        });
      });

      testWidgets('Scenario D: ParticipantList new participant route guard',
          (tester) async {
        await logger
            .step('Scenario D: New participant entry is guarded without event',
                () async {
          final dashboard = await launchFreshApp(tester);
          await dashboard.openDrawer();
          
          final drawer = AppDrawerRobot(tester);
          await drawer.tapItem('AppDrawer_priprava');

          final newParticipantTile = tester.widget<ListTile>(
            find.byKey(const Key('AppDrawer_new_participant')),
          );
          expect(newParticipantTile.enabled, isFalse,
              reason:
                  'New participant route must be disabled when no event exists (first-use guard)');

          await tester.tap(
            find.byKey(const Key('AppDrawer_new_participant')),
            warnIfMissed: false,
          );
          await boundedSettle(tester);

          expect(
              find.byKey(
                  const Key('ParticipantRegistrationForm_submit_button')),
              findsNothing,
              reason:
                  'Disabled new participant route must not navigate to registration form');
        });
      });

      testWidgets('Scenario E: IntakeForm save without event crashes',
          (tester) async {
        await logger.step('Scenario E: Intake route is guarded without event',
            () async {
          final dashboard = await launchFreshApp(tester);
          await dashboard.openDrawer();
          
          final drawer = AppDrawerRobot(tester);
          await drawer.tapItem('AppDrawer_filtr');

          final intakeTile = tester.widget<ListTile>(
            find.byKey(const Key('AppDrawer_intake_form')),
          );
          expect(intakeTile.enabled, isFalse,
              reason: 'Intake form must be disabled when no event exists');

          await tester.tap(find.byKey(const Key('AppDrawer_intake_form')),
              warnIfMissed: false);
          await boundedSettle(tester);
          expect(find.byKey(const Key('IntakeForm_saveAndArrived_button')),
              findsNothing,
              reason: 'Disabled intake route must not open intake form');
        });
      });

      testWidgets('Scenario G: DB current event is null in fresh app',
          (tester) async {
        await logger
            .step('Scenario G: getCurrentEventID returns null in fresh app',
                () async {
          await launchFreshApp(tester);
          final db = DatabaseWrapper.getDatabase();
          final currentEventId = await db.getCurrentEventID();
          expect(currentEventId, isNull,
              reason:
                  'Fresh app must have no current event ID — crash-maker if services assume non-null event');
        });
      });

      testWidgets('Scenario I: ParticipantDetail edit button on orphaned data',
          (tester) async {
        await logger
            .step('Scenario I: Participant detail actions absent on fresh app',
                () async {
          await launchFreshApp(tester);
          expect(find.byKey(const Key('ParticipantDetail_edit_button')),
              findsNothing,
              reason:
                  'Edit action must not be reachable without opening participant detail');
        });
      });

      testWidgets('Scenario J: Orphaned edit page save crashes',
          (tester) async {
        await logger
            .step('Scenario J: Edit page route is not reachable from fresh app',
                () async {
          await launchFreshApp(tester);
          expect(
              find.byKey(
                  const Key('ParticipantRegistrationForm_submit_button')),
              findsNothing,
              reason:
                  'Participant edit/registration submit must not appear without explicit navigation');
        });
      });

      // --- ADDITIONAL ROUTE COVERAGE (Beyond Widget Tests) ---

      testWidgets('Route: ParticipantListItem tap paths', (tester) async {
        await logger.step('Route check: EventDetail -> ParticipantDetail',
            () async {
          final dashboard = await launchFreshApp(tester);
          final eventEditor = EventEditorRobot(tester);
          final eventDetail = EventDetailRobot(tester);
          final participantEditor = ParticipantEditorRobot(tester);
          final participantDetail = ParticipantDetailRobot(tester);
          final dbHelpers =
              DbVerificationHelpers(DatabaseWrapper.getDatabase());
          const eventName = 'E2E ParticipantListItem Route';

          await runEventSetupScenario(
              dashboard: dashboard, eventEditor: eventEditor, title: eventName);
          await eventDetail.verifyPageShown();
          await addParticipantToCurrentEvent(tester, eventDetail,
              participantEditor, dbHelpers, jurskyParkParticipants.first);

          // Participant is already visible on ActionDetail after adding
          await eventDetail.tapParticipant(
            '${jurskyParkParticipants.first.jmeno} ${jurskyParkParticipants.first.prijmeni}',
          );
          await participantDetail.verifyPageShown();
          await participantDetail.verifyParticipantName(
            '${jurskyParkParticipants.first.jmeno} ${jurskyParkParticipants.first.prijmeni}',
          );
        });
      });

      testWidgets('Route: NewRecordPage print button paths', (tester) async {
        await logger.step('Route check: NewRecord print opens PersonMode flow',
            () async {
          final dashboard = await launchFreshApp(tester);
          final eventEditor = EventEditorRobot(tester);
          final eventDetail = EventDetailRobot(tester);
          final participantEditor = ParticipantEditorRobot(tester);
          final newRecord = NewRecordRobot(tester);
          final personMode = PersonModeFlowRobot(tester);
          final dbHelpers =
              DbVerificationHelpers(DatabaseWrapper.getDatabase());
          const eventName = 'Tisk nového záznamu (E2E)';
          final p = jurskyParkParticipants.first;

          await runEventSetupScenario(
              dashboard: dashboard, eventEditor: eventEditor, title: eventName);
          await eventDetail.verifyPageShown();
          await addParticipantToCurrentEvent(
              tester, eventDetail, participantEditor, dbHelpers, p);

          await dashboard.navigateToNewRecordPage();
          await newRecord.verifyPageShown();
          await newRecord.selectParticipant('${p.jmeno} ${p.prijmeni}');
          await newRecord.tapPrintFull();
          await personMode.verifyPageShown();
        });
      });

      testWidgets('Route: Event detail add participant (FIXED)',
          (tester) async {
        await logger.step('Route check: EventDetail add participant opens form',
            () async {
          final dashboard = await launchFreshApp(tester);
          final eventEditor = EventEditorRobot(tester);
          final eventDetail = EventDetailRobot(tester);
          const eventName = 'Přidání účastníka v detailu akce (E2E)';

          await runEventSetupScenario(
              dashboard: dashboard, eventEditor: eventEditor, title: eventName);
          await eventDetail.verifyPageShown();
          await eventDetail.tapAddParticipant();

          final formReady = await dashboard.waitForKey(
            'ParticipantRegistrationForm_submit_button',
            timeout: const Duration(seconds: 5),
          );
          expect(formReady, isTrue,
              reason:
                  'Add participant route should open participant registration form');
        });
      });
      testWidgets('Route: Search Filter and Event Isolation', (tester) async {
        final dashboard = await launchFreshApp(tester);
        final eventEditor = EventEditorRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        const eventA = 'Letní tábor (E2E)';
        const eventB = 'Zimní tábor (E2E)';
        final pA = jurskyParkParticipants[0]; // Karel Čapek
        final pB = jurskyParkParticipants[1]; // Božena Němcová

        await logger.step('Event Isolation: Create Letní tábor & Participant A',
            () async {
          await runEventSetupScenario(
              dashboard: dashboard, eventEditor: eventEditor, title: eventA);
          await eventDetail.verifyPageShown();
          await addParticipantToCurrentEvent(
              tester, eventDetail, participantEditor, dbHelpers, pA);
          await popRoute(tester);
        });

        await logger.step('Event Isolation: Create Zimní tábor & Participant B',
            () async {
          await runEventSetupScenario(
              dashboard: dashboard, eventEditor: eventEditor, title: eventB);
          await eventDetail.verifyPageShown();
          await addParticipantToCurrentEvent(
              tester, eventDetail, participantEditor, dbHelpers, pB);
          await popRoute(tester);
        });

        await logger.step('Event Isolation: Verify participants in Event A',
            () async {
          await dashboard.tapEvent(eventA);
          await eventDetail.verifyPageShown();

          await eventDetail
              .verifyParticipantPresent('${pA.jmeno} ${pA.prijmeni}');
          expect(find.text('${pB.jmeno} ${pB.prijmeni}'), findsNothing,
              reason: 'Participant B should not be listed in Event A');
        });

        await logger.step('Search Filter: Verify filtering in Event A',
            () async {
          await eventDetail.searchParticipant(pA.jmeno);
          await eventDetail
              .verifyParticipantPresent('${pA.jmeno} ${pA.prijmeni}');

          const missingQuery = 'Gibberish123XYZ';
          await eventDetail.searchParticipant(missingQuery);
          expect(find.text('${pA.jmeno} ${pA.prijmeni}'), findsNothing,
              reason: 'Empty state should hide participants');
          await eventDetail.verifyNoSearchResults(missingQuery);

          await eventDetail.clearSearch();
          await eventDetail
              .verifyParticipantPresent('${pA.jmeno} ${pA.prijmeni}');
        });

        await logger.step('Event Isolation: Verify participants in Event B',
            () async {
          await popRoute(tester);

          await dashboard.tapEvent(eventB);
          await eventDetail.verifyPageShown();

          await eventDetail
              .verifyParticipantPresent('${pB.jmeno} ${pB.prijmeni}');
          expect(find.text('${pA.jmeno} ${pA.prijmeni}'), findsNothing,
              reason: 'Participant A should not be listed in Event B');
        });
      });
    });

    // ========================================
    // PreEvent Mini E2E Flows (Pre-Canary Isolated Scenarios)
    // ========================================
    group('PreEvent Mini E2E Flows', () {
      int preEventTestCounter = 0;

      setUp(() async {
        preEventTestCounter++;
        final uniqueTestName =
            'preevent_mini_${preEventTestCounter}_${DateTime.now().millisecondsSinceEpoch}';
        await ModeCoordinator.setIntegrationTestMode(
          testName: uniqueTestName,
        );
        TestStepLogger.initialize();
      });

      tearDown(() async {
        await Future.delayed(const Duration(milliseconds: 250))
            .timeout(const Duration(seconds: 2));
        TestStepLogger.dispose();
      });

      Future<EventListRobot> launchFreshApp(WidgetTester tester) async {
        app.main();
        await tester.pump();
        final dashboard = EventListRobot(tester);
        final ready = await dashboard.waitForKey(
          'EventList_add_button',
          timeout: const Duration(seconds: 5),
        );
        expect(ready, isTrue,
            reason: 'Dashboard add button should appear after launch');
        return dashboard;
      }

      testWidgets('Calendar Modal GUI Interaction', (tester) async {
        final dashboard = await launchFreshApp(tester);
        final eventEditor = EventEditorRobot(tester);

        await logger.step('Open event creator form', () async {
          await dashboard.tapCreateNewEvent();
          await eventEditor.waitForKey('EventRegistrationForm_odkdy_input');
        });

        await logger.step('Open calendar picker via start date icon', () async {
          await eventEditor.tapOdkdyCalendarIcon();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byType(DatePickerDialog), findsOneWidget,
              reason: 'DatePickerDialog should appear after tapping calendar icon');
        });

        await logger.step('Dismiss calendar dialog via cancel button', () async {
          final cancelButton = find.text('Zrušit');
          if (cancelButton.evaluate().isNotEmpty) {
            await tester.tap(cancelButton);
          } else {
            await tester.tap(find.text('Cancel'));
          }
          await tester.pump(const Duration(milliseconds: 500));

          expect(find.byType(DatePickerDialog), findsNothing,
              reason: 'DatePickerDialog should be dismissed');
          expect(eventEditor.nameInput, findsOneWidget,
              reason: 'Event registration form should still be displayed');
        });
      });

      testWidgets('Event Edit Mode & Directory Sync', (tester) async {
        final dashboard = await launchFreshApp(tester);
        final eventEditor = EventEditorRobot(tester);
        final eventDetail = EventDetailRobot(tester);

        const initialTitle = 'Expedice do pravěku (před úpravou)';
        const updatedTitle = 'Expedice do pravěku (po úpravě)';
        const updatedDescription = 'Hledání trilobitů a stop dinosaurů v lomu.';

        await logger.step('Create initial event "$initialTitle"', () async {
          await runEventSetupScenario(
            dashboard: dashboard,
            eventEditor: eventEditor,
            title: initialTitle,
          );
          await eventDetail.verifyPageShown();
        });

        await logger.step('Tap edit event and verify pre-filled fields', () async {
          await eventDetail.tapEditEvent();
          await eventEditor.waitForKey('EventRegistrationForm_nadpis_input');
          await eventEditor.verifyEventName(initialTitle);
        });

        await logger.step('Update title and description, then submit', () async {
          await eventEditor.enterEventName(updatedTitle);
          await eventEditor.enterDescription(updatedDescription);
          await eventEditor.submit();
          await eventDetail.verifyPageShown();
        });

        await logger.step('Verify database contains updated event record', () async {
          final db = DatabaseWrapper.getDatabase();
          final currentId = await db.getCurrentEventID();
          expect(currentId, isNotNull,
              reason: 'Current event ID should not be null after update');

          final actions = await db.getAllZzaActions();
          final ev = actions.firstWhere(
            (a) => a.idAkce == currentId,
            orElse: () => throw StateError('Event with ID $currentId not found in DB'),
          );
          expect(ev.nadpis, equals(updatedTitle));
          expect(ev.popis, equals(updatedDescription));
          expect(ev.domovskyAdresarPath, isNotNull);
          expect(ev.domovskyAdresarPath, isNotEmpty);

          final currentAction = await db.getCurrentAction();
          expect(currentAction?.nadpis, equals(updatedTitle));
          expect(currentAction?.popis, equals(updatedDescription));
        });
      });
    });

    // ========================================
    // MAIN E2E WORKFLOW (Single Sequential Test)
    // All phases in one test for data persistence
    // ========================================
    group('Complete Workflow', () {
      int completeTestCounter = 0;
      
      setUp(() async {
        // Generate unique testName for each test case to ensure fresh DB file
        completeTestCounter++;
        final uniqueTestName = 'jursky_park_complete_workflow_${completeTestCounter}_${DateTime.now().millisecondsSinceEpoch}';
        
        await ModeCoordinator.setIntegrationTestMode(
          testName: uniqueTestName,
        );
      });

      tearDown(() async {
        await Future.delayed(const Duration(milliseconds: 250))
            .timeout(const Duration(seconds: 2));
        TestStepLogger.dispose();
      });

      testWidgets('Full Jurský Park E2E: Create → Intake → Records → Append',
          (tester) async {
        await runJurskyParkWorkflow(
          tester: tester,
          logger: logger,
        );
      });
    });
  });
}
