import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:file_picker/file_picker.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';

import '../../infrastructure/data/datasets/jursky_park_data.dart';
import '../../infrastructure/robots/app_drawer_robot.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_editor_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/participant_editor_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/robots/new_record_robot.dart';
import '../../infrastructure/robots/print_center_robot.dart';
import '../../infrastructure/robots/first_print_robot.dart';
import '../../infrastructure/robots/person_mode_flow_robot.dart';
import '../../infrastructure/robots/print_state_robot.dart';
import '../../infrastructure/robots/aggregated_print_robot.dart';
import '../../infrastructure/robots/participant_detail_robot.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';
import '../../infrastructure/data/models/test_record.dart';
import '../../infrastructure/data/models/test_restriction.dart';
import '../../infrastructure/data/models/test_participant.dart';
import '../../infrastructure/data/expected_world_state.dart';
import '../../infrastructure/helpers/bounded_settle.dart';
import '../../infrastructure/helpers/test_step_logger.dart';
import '../../infrastructure/scenarios/event_setup_scenario.dart';
import '../../infrastructure/scenarios/participant_registration_scenario.dart';
import '../../infrastructure/scenarios/process_intake_scenario.dart';
import '../../infrastructure/scenarios/jursky_park_workflow.dart';
import '../../../test/setup_templates/hardcoded_setup.dart';
import '../../../test/utils/capturing_system_interface.dart';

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

      Future<void> createEvent(
        WidgetTester tester,
        EventListRobot dashboard,
        EventEditorRobot eventEditor,
        String title,
      ) async {
        await dashboard.tapCreateNewEvent();
        await eventEditor.enterEventName(title);
        await eventEditor.enterDescription('První použití – scénář E2E');
        await eventEditor.enterDates(
          DateTime.now().add(const Duration(days: 1)),
          DateTime.now().add(const Duration(days: 3)),
        );
        await eventEditor.submit();

        final created = await dashboard.waitForText(
          title,
          timeout: const Duration(seconds: 5),
        );
        expect(created, isTrue,
            reason: 'Created event "$title" should appear in list');
      }

      Future<void> createParticipantFromDataset(
        WidgetTester tester,
        EventListRobot dashboard,
        EventDetailRobot eventDetail,
        ParticipantEditorRobot participantEditor,
        DbVerificationHelpers dbHelpers,
        TestParticipant p,
        String eventTitle,
      ) async {
        await dashboard.tapEvent(eventTitle);
        await eventDetail.tapAddParticipant();
        await participantEditor.waitForFormReady();
        await participantEditor.fillFromTestData(p);
        await participantEditor.tapSubmit();
        await participantEditor.waitForFormReady();
        await dbHelpers.waitForParticipantPersisted(
          jmeno: p.jmeno,
          prijmeni: p.prijmeni,
        );
        final handled = await tester.binding.handlePopRoute();
        expect(handled, isTrue,
            reason:
                'Participant registration page should be closable via router pop');
        await boundedSettle(tester);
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

          await createEvent(tester, dashboard, eventEditor, eventName);
          await createParticipantFromDataset(
            tester,
            dashboard,
            eventDetail,
            participantEditor,
            dbHelpers,
            jurskyParkParticipants.first,
            eventName,
          );

          final backToDashboard = await tester.binding.handlePopRoute();
          expect(backToDashboard, isTrue,
              reason:
                  'Should navigate back to dashboard to refresh EventDetail participants');
          await boundedSettle(tester);
          await dashboard.tapEvent(eventName);
          await eventDetail.verifyPageShown();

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

          await createEvent(tester, dashboard, eventEditor, eventName);
          await createParticipantFromDataset(
            tester,
            dashboard,
            eventDetail,
            participantEditor,
            dbHelpers,
            p,
            eventName,
          );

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

          await createEvent(tester, dashboard, eventEditor, eventName);
          await dashboard.tapEvent(eventName);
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
          await createEvent(tester, dashboard, eventEditor, eventA);
          await createParticipantFromDataset(
            tester,
            dashboard,
            eventDetail,
            participantEditor,
            dbHelpers,
            pA,
            eventA,
          );

          final backToDashboard1 = await tester.binding.handlePopRoute();
          expect(backToDashboard1, isTrue);
          await boundedSettle(tester);
        });

        await logger.step('Event Isolation: Create Zimní tábor & Participant B',
            () async {
          await createEvent(tester, dashboard, eventEditor, eventB);
          await createParticipantFromDataset(
            tester,
            dashboard,
            eventDetail,
            participantEditor,
            dbHelpers,
            pB,
            eventB,
          );

          final backToDashboard2 = await tester.binding.handlePopRoute();
          expect(backToDashboard2, isTrue);
          await boundedSettle(tester);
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
          final backToDashboard3 = await tester.binding.handlePopRoute();
          expect(backToDashboard3, isTrue);
          await boundedSettle(tester);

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
