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
        // Initialize all robots and helpers (lazy-loaded by step usually, but defined here for scope)
        final dashboard = EventListRobot(tester);
        final eventEditor = EventEditorRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final intake = IntakeRobot(tester);
        final newRecord = NewRecordRobot(tester);
        final printCenter = PrintCenterRobot(tester);
        final firstPrint = FirstPrintRobot(tester);
        final personMode = PersonModeFlowRobot(tester);
        final printState = PrintStateRobot(tester);
        final aggregatedPrint = AggregatedPrintRobot(tester);
        final db = DatabaseWrapper.getDatabase();
        final dbHelpers = DbVerificationHelpers(db);
        final capture = CapturingSystemInterface.forCurrentTest();
        SystemInterface.registerWith(capture);
        final world = ExpectedWorldState(jurskyParkParticipants.sublist(0, 15));
        int? jaraWorldIndex;
        const int jaraDatasetIndex = 15;
        const int jaraIntakePosition =
            8; // Not first/last in intake processing order

        // Soft mode disabled: fail-fast on first issue for diagnosis.
        // logger.enableSoftMode();

        // ============================================================
        // PHASE 1: PreEvent - Create Event & Participants
        // ============================================================
        logger.section('PHASE 1: PreEvent - Create Event & Participants');

        await logger.step('Launch App', () async {
          app.main();
          await tester.pump();
          await dashboard.waitForKey('EventList_add_button',
              timeout: const Duration(seconds: 5));
        });

        await logger.step('Verify Clean DB State', () async {
          await dbHelpers.verifyDatabaseEmpty();
        });

        await logger.step('Create Event: ${jurskyParkEvent.title}', () async {
          await runEventSetupScenario(
            dashboard: dashboard,
            eventEditor: eventEditor,
            title: jurskyParkEvent.title,
            description: jurskyParkEvent.description,
            dateFrom: DateTime.parse(jurskyParkEvent.dateFrom),
            dateTo: DateTime.parse(jurskyParkEvent.dateTo),
          );

          // Wait for event to appear
          final eventFound = await dashboard.waitForText(jurskyParkEvent.title,
              timeout: const Duration(seconds: 15));
          expect(eventFound, isTrue,
              reason: 'Event should appear in dashboard');

          // ✅ DB VERIFICATION
          await dbHelpers.verifyEventExists(jurskyParkEvent.title);
        });

        await logger.step('Navigate to Add Participant', () async {
          await dashboard.tapEvent(jurskyParkEvent.title);
          await eventDetail.waitForKey('EventDetail_addButton');
          await eventDetail.tapAddParticipant();
          await participantEditor.waitForFormReady();
        });

        // CREATE ALL 15 INITIAL PARTICIPANTS (Skip the 16th, Jára Cimrman, who is created in Intake)
        for (int i = 0; i < jurskyParkParticipants.length - 1; i++) {
          final p = jurskyParkParticipants[i];

          await logger
              .step('Add Participant ${i + 1}/15: ${p.jmeno} ${p.prijmeni}',
                  () async {
            // Ensure form is clean (checkboxes reset) before starting
            // This catches bugs where previous participant's flags persist
            // Fill basic form data
            // STRATEGY: Skip manual DOB/Gender entry for most to verify Autocomplete
            // EXCEPTION: Explicitly enter for P3 and P7 to verify manual override works
            final bool manualEntry =
                (i == 2 || i == 6); // P3 (Jan Hus), P7 (Karel IV)

            await runParticipantRegistrationScenario(
              participantEditor: participantEditor,
              participant: p,
              manualEntry: manualEntry,
              index: i,
            );

            await dbHelpers.waitForParticipantPersisted(
              jmeno: p.jmeno,
              prijmeni: p.prijmeni,
            );

            // ✅ DB VERIFICATION (Immediate)
            // Use world.participants[i] — not the const dataset — to stay consistent
            // with the tracker pattern. (At Phase 1 both are identical; this ensures
            // we don’t silently diverge if a Phase 1 mutation is ever added.)
            final verified = await dbHelpers
                .verifyCompleteParticipant(world.participants[i]);

            // Explicit sanity checks for our new test cases
            if (i == 2) {
              // P3 Jan Hus
              expect(verified.zpusobilost, isTrue,
                  reason: 'P3 should be Eligible');
              expect(verified.bezinfekcnost, isFalse,
                  reason: 'P3 should NOT be Non-Infectious');
            }
            if (i == 4) {
              // P5 Alfons Mucha
              expect(verified.bezinfekcnost, isTrue,
                  reason: 'P5 should be Non-Infectious');
              expect(verified.zpusobilost, isFalse,
                  reason: 'P5 should NOT be Eligible');
            }
          });
        }

        await logger.step('Verify Total Participant Count', () async {
          await dbHelpers.verifyParticipantCount(15);
        });

        // ── Phase 1 Boundary: world.verifyAll() ensures no data leakage after registration ──
        await logger.step('Phase 1 Integrity Check (ExpectedWorldState)',
            () async {
          await world.verifyAll(dbHelpers);
        });

        // ============================================================
        // PHASE 2: Intake - Process Arrivals (16 participants total)
        // ============================================================
        logger.section('PHASE 2: Intake - Process Arrivals');

        await logger.step('Navigate to Intake', () async {
          // Phase 1 ends on ParticipantRegistrationPage (form clears in-place after each
          // tapSubmit, never pops). A real user would press Back before switching to Intake.
          // Pop back to EventDetail so ensureDrawerAvailable() finds the right drawer.
          final popped = await tester.binding.handlePopRoute();
          expect(popped, isTrue,
              reason:
                  'Should be able to pop back from ParticipantRegistrationPage to EventDetail');
          await boundedSettle(tester);
          await eventDetail.verifyPageShown();

          await dashboard.navigateToIntakeForm();
          await intake.waitForKey('IntakeForm_saveAndArrived_button');
        });

        // Local helper: post-save verification common to all intake scenarios.
        // Avoids duplicating the same 3-line wait+assert+ready block in every case.
        Future<void> verifyIntakeSave(
            TestParticipant p, bool expectedArrived) async {
          await dbHelpers.waitForArrivalStatusPersisted(
            jmeno: p.jmeno,
            prijmeni: p.prijmeni,
            expectedArrived: expectedArrived,
          );
          await dbHelpers.verifyArrivalStatus(
            jmeno: p.jmeno,
            prijmeni: p.prijmeni,
            expectedArrived: expectedArrived,
          );
          await intake.waitForFormReady();
        }

        final intakeOrder = List<int>.generate(
          jurskyParkParticipants.length,
          (idx) => idx,
        )
          ..remove(jaraDatasetIndex)
          ..insert(jaraIntakePosition, jaraDatasetIndex);

        // Process all 16 participants via the scenario.
        // DB assertions and world-state mutations are kept here (test runner responsibility).
        await logger.step(
            'Intake: Process all ${jurskyParkParticipants.length} participants',
            () async {
          await runProcessIntakeScenario(
            intake: intake,
            participantEditor: participantEditor,
            participants: jurskyParkParticipants,
            intakeOrder: intakeOrder,
            jaraDatasetIndex: jaraDatasetIndex,
            onJaraCancelVerify: (p) async {
              // Verify DB didn't save anything on cancel
              await dbHelpers.verifyParticipantDoesNotExist(
                  jmeno: p.jmeno, prijmeni: p.prijmeni);
            },
            onJaraCreated: (p) async {
              // After the real save:
              await dbHelpers.waitForParticipantPersisted(
                  jmeno: p.jmeno, prijmeni: p.prijmeni);
              await dbHelpers
                  .verifyCompleteParticipant(p.copyWith(prisel: true));
              await verifyIntakeSave(p, true);

              // Verify document path persistence for Jára Cimrman
              final participantId = await dbHelpers.getParticipantId(p.jmeno, p.prijmeni);
              final saved = await db.getOsobaById(participantId);
              expect(saved.potvrzeniPath, isNotNull,
                  reason: 'Jára Cimrman document path should be saved in DB');
              expect(saved.potvrzeniPath!.isNotEmpty, isTrue,
                  reason: 'Jára Cimrman document path should not be empty');

              // Update ExpectedWorldState so subsequent checks pass
              world.addNewParticipant(p);
              jaraWorldIndex = world.participants.length - 1;
              world.markArrived(jaraWorldIndex!);
            },
            onParticipantSaved: (p, arrived) async {
              if (p.jmeno == jurskyParkParticipants[1].jmeno &&
                  p.prijmeni == jurskyParkParticipants[1].prijmeni) {
                // P2 Božena - verify note persisted
                await dbHelpers.waitForNotePersisted(
                  jmeno: p.jmeno,
                  prijmeni: p.prijmeni,
                  expectedNote: 'Poznámka intake:',
                );
                await dbHelpers.verifyNote(
                    jmeno: p.jmeno,
                    prijmeni: p.prijmeni,
                    expectedNote: 'Poznámka intake:');
              }

              // Verify document path persistence for Karel, Božena, Alfons, Milada, Věra, Bedřich
              final listWithDocs = [
                'Karel Čapek',
                'Božena Němcová',
                'Alfons Mucha',
                'Milada Horáková',
                'Věra Čáslavská',
                'Bedřich Smetana'
              ];
              final fullName = '${p.jmeno} ${p.prijmeni}';
              if (listWithDocs.contains(fullName)) {
                final participantId = await dbHelpers.getParticipantId(p.jmeno, p.prijmeni);
                final saved = await db.getOsobaById(participantId);
                expect(saved.potvrzeniPath, isNotNull,
                    reason: '$fullName document path should be saved in DB');
                expect(saved.potvrzeniPath!.isNotEmpty, isTrue,
                    reason: '$fullName document path should not be empty');
              }

              await verifyIntakeSave(p, arrived);
            },
            onParticipantLoaded: (p, intake) async {
              const fixturesDir = 'integration_test/infrastructure/data/fixtures';
              String? fileToUpload;
              String? nameToUpload;

              if (p.jmeno == 'Karel' && p.prijmeni == 'Čapek') {
                fileToUpload = '$fixturesDir/1.pdf';
                nameToUpload = '1.pdf';
              } else if (p.jmeno == 'Božena' && p.prijmeni == 'Němcová') {
                fileToUpload = '$fixturesDir/2.pdf';
                nameToUpload = '2.pdf';
              } else if (p.jmeno == 'Alfons' && p.prijmeni == 'Mucha') {
                fileToUpload = '$fixturesDir/vysoká-široká.pdf';
                nameToUpload = 'vysoká-široká.pdf';
              } else if (p.jmeno == 'Milada' && p.prijmeni == 'Horáková') {
                fileToUpload = '$fixturesDir/4.pdf';
                nameToUpload = '4.pdf';
              } else if (p.jmeno == 'Věra' && p.prijmeni == 'Čáslavská') {
                fileToUpload = '$fixturesDir/6-siroka.pdf';
                nameToUpload = '6-siroka.pdf';
              } else if (p.jmeno == 'Bedřich' && p.prijmeni == 'Smetana') {
                fileToUpload = '$fixturesDir/IMG_20260509_172808_066.webp';
                nameToUpload = 'IMG_20260509_172808_066.webp';
              } else if (p.jmeno == 'Jára' && p.prijmeni == 'Cimrman') {
                fileToUpload = '$fixturesDir/Projekt - Drawing 12107600539814452944.png';
                nameToUpload = 'Projekt - Drawing 12107600539814452944.png';
              }

              if (fileToUpload != null && nameToUpload != null) {
                capture.setMockResult(
                  FilePickerResult([
                    PlatformFile(
                      name: nameToUpload,
                      size: 0,
                      path: fileToUpload,
                    ),
                  ]),
                );
                await intake.tapUploadDocument();
                await intake.verifyDocumentUploaded();
              }
            },
          );
        });

        await logger.step('Verify Arrived Count', () async {
          // 15 arrived (P4 Tomáš used save-only, all others arrived incl. Jára)
          await dbHelpers.verifyArrivedCount(15);
        });

        // ── Phase 2 Boundary: declare expected mutations ──
        // Decoupled from robot actions — independent truth declaration.
        await logger.step('Phase 2 Integrity Check (ExpectedWorldState)',
            () async {
          // All participants arrived except P4 Tomáš (index 3)
          for (int i = 0; i < jurskyParkParticipants.length; i++) {
            if (i == 3) continue; // Tomáš: save-only
            world.markArrived(i);
          }
          // P2 Božena (index 1): note added during intake
          world.setNote(1, 'Poznámka intake: Dorazil včas');
          // P3 Jan Hus (index 2): restriction added during intake
          world.addRestriction(
            2,
            TestRestriction.omezeni('Kontrola slunečního krému provedena'),
          );

          // Phase 2 document uploads automatically check ways of eligibility to true:
          world.setZpusobilost(0, true);  // Karel Čapek
          world.setZpusobilost(1, true);  // Božena Němcová
          world.setZpusobilost(4, true);  // Alfons Mucha
          world.setZpusobilost(6, true);  // Milada Horáková
          world.setZpusobilost(8, true);  // Věra Čáslavská
          world.setZpusobilost(14, true); // Bedřich Smetana

          await world.verifyAll(dbHelpers);
        });

        // ============================================================
        // PHASE 2.5: JÁRA CIMRMAN EDIT FLOW
        // ============================================================
        logger.section('PHASE 2.5: JÁRA CIMRMAN EDIT FLOW');

        await logger.step('Navigate to Jára Cimrman Detail and Edit', () async {
          final jara = jurskyParkParticipants[15];
          expect(jaraWorldIndex, isNotNull,
              reason:
                  'Jára should be added to ExpectedWorldState during Phase 2 intake');

          // DEBUG: snapshot the widget tree BEFORE the pop
          // Pop back to EventDetail from IntakeForm.
          // Navigation stack after Phase 2: EventList → EventDetail → NewIntakeFormImproved
          final handled = await tester.binding.handlePopRoute();
          expect(handled, isTrue,
              reason: 'IntakeForm should be closable via pop');
          await boundedSettle(tester);

          await eventDetail.verifyPageShown();

          // Find Jára Cimrman and navigate to his detail
          await eventDetail.searchParticipant('${jara.jmeno} ${jara.prijmeni}');
          final hasFilteredDetailButton = await eventDetail.waitForKey(
            'ParticipantListItem_0_detailButton',
            timeout: const Duration(seconds: 8),
          );
          expect(hasFilteredDetailButton, isTrue,
              reason:
                  'Filtered participant row should render with ParticipantListItem_0_detailButton for Jára');

          await eventDetail.tapParticipantDetailButtonByIndex(0);

          await boundedSettle(tester);

          await participantDetail.verifyPageShown();
          await participantDetail
              .verifyParticipantName('${jara.jmeno} ${jara.prijmeni}');

          // Tap Edit
          await participantDetail.tapEdit();

          await participantEditor.waitForFormReady();

          // Verify document path is loaded in the form memory
          final formWidget = tester.widget<ParticipantRegistrationForm>(find.byType(ParticipantRegistrationForm));
          expect(formWidget.osoba?.potvrzeniPath, isNotNull,
              reason: 'Jára document path should be loaded in the form memory');
          expect(formWidget.osoba?.potvrzeniPath!.endsWith('Projekt - Drawing 12107600539814452944.png'), isTrue,
              reason: 'Jára document path in form memory should match Jára\'s drawing');

          // Verify "Má způsobilost" checkbox starts as true (auto-toggled during Intake)
          final checkboxFinder = find.byKey(
              const Key('ParticipantRegistrationForm_zpusobilost_checkbox'));
          expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue,
              reason: 'Jára zpusobilost checkbox should be true by default');

          // Toggle "Má způsobilost" to false
          await tester.ensureVisible(checkboxFinder);
          await tester.tap(checkboxFinder);
          await tester.pumpAndSettle();
          expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);

          const updatedNote = 'Poznámka edit: Jára po úpravě';
          await participantEditor.enterPoznamka(updatedNote);

          // Add a new restriction
          final newRestriction =
              TestRestriction.omezeni('Dopsané omezení po editaci');
          await participantEditor.addRestriction(newRestriction);
          await participantEditor.tapSubmit();

          await participantDetail.verifyPageShown();
          await participantDetail
              .verifyParticipantName('${jara.jmeno} ${jara.prijmeni}');
          await dbHelpers.waitForParticipantPersisted(
              jmeno: jara.jmeno, prijmeni: jara.prijmeni);

          final jaraId =
              await dbHelpers.getParticipantId(jara.jmeno, jara.prijmeni);
          final jaraDb = await db.getOsobaById(jaraId);
          expect(jaraDb.poznamka, contains(updatedNote),
              reason: 'Jára note should be updated in DB after edit');

          // Assert zpusobilost persisted as false
          expect(jaraDb.zpusobilost, isFalse,
              reason: 'Jára zpusobilost should persist as false in DB');

          world.setNote(jaraWorldIndex!, updatedNote);
          world.setZpusobilost(jaraWorldIndex!, false);

          // Update ExpectedWorldState
          world.addRestriction(jaraWorldIndex!, newRestriction);

          // Verify
          final rList = await db.getOmezeniByParticipantID(jaraId);
          expect(rList.any((r) => r.omezeni == newRestriction.popis), isTrue,
              reason: 'New restriction should be saved to DB');

          await dbHelpers.verifyRestrictions(
            participantId: jaraId,
            expectedRestrictions: world.participants[jaraWorldIndex!].omezeni,
            participantName: '${jara.jmeno} ${jara.prijmeni}',
          );

          // Pop back to EventDetail
          final backToDetail = await tester.binding.handlePopRoute();
          expect(backToDetail, isTrue,
              reason: 'Edit form should be closable via pop');
          await boundedSettle(tester);
        });

        // ============================================================
        // PHASE 2.7: First Print Setup (Printer Calibration)
        // ============================================================
        logger.section('PHASE 2.7: First Print Setup (Printer Calibration)');

        // CapturingSystemInterface is already registered at the start of the test.

        await logger.step('Navigate to Print Center and Start Setup', () async {
          await dashboard.navigateToPrintCenter();
          await printCenter.verifyPageShown();
          await printCenter.tapFirstPrintCard();

          await firstPrint.verifyPageShown();

          // Step 0: Explanation
          await firstPrint.tapNext();

          // Step 1: Prepare
          await firstPrint.tapNext();

          // Step 2: Initial Print (captures 1st PDF)
          await firstPrint.tapInitialPrint();

          expect(capture.capturedPdfs.length, equals(1),
              reason: 'Expected 1 PDF from initial calibration print');

          // Step 3: Evaluation
          await firstPrint.tapPage1OnTop();
          await firstPrint.tapNext();

          // Step 4: Reinsert
          await firstPrint.tapNext();

          // Step 5: Append Test (captures 2nd PDF)
          await firstPrint.tapAppendPrint();
          await firstPrint.confirmAppendInstruction();
          await firstPrint.confirmPrintDialogSuccess();

          expect(capture.capturedPdfs.length, equals(2),
              reason: 'Expected 2 PDFs total after append test print');

          // Step 6: Confirmation
          await firstPrint.tapComplete();

          // Wizard finishes and automatically pops back to Print Center
          await printCenter.verifyPageShown();
        });

        // ============================================================
        // PHASE 3: Event - Medical Records & Print
        // ============================================================
        logger.section('PHASE 3: Event - Medical Records & Print');

        await logger.step('Navigate to New Record', () async {
          await dashboard.navigateToNewRecordPage();
          await newRecord.waitForKey('NewRecordPage_participantAutocomplete');

          // Verify ways of eligibility document viewing seam for Jára Cimrman
          await newRecord.selectParticipant('Jára Cimrman');
          await tester.pumpAndSettle();

          // Verify eligibility document button is enabled
          await newRecord.verifyZpusobilostButtonEnabled(true);

          // Tap document button to open Scaffold-wrapped route
          await newRecord.tapZpusobilostButton();

          // Assert the Scaffold AppBar title is shown
          expect(find.byKey(const Key('FileViewerScreen_title')), findsOneWidget);

          // Pop route back using handlePopRoute
          final popped = await tester.binding.handlePopRoute();
          expect(popped, isTrue);
          await tester.pumpAndSettle();

          // Settle and verify we are back on the form
          await newRecord.verifyPageShown();
        });

        // Interleaved records across participants (simulate real arrival order)
        final milada = jurskyParkParticipants[6]; // Index 6 = Milada Horáková
        final recordOrder = <int>[
          0,
          7,
          2,
          4,
          1,
          9,
          3,
          12,
          5,
          10,
          6,
          8,
          11,
          13,
          14,
        ];
        final orderedParticipants =
            recordOrder.map((index) => jurskyParkParticipants[index]).toList();

        final maxRecords = orderedParticipants.fold<int>(
          0,
          (max, p) => p.zaznamy.length > max ? p.zaznamy.length : max,
        );
        final interleavedRecords = <MapEntry<TestParticipant, TestRecord>>[];
        for (int round = 0; round < maxRecords; round++) {
          for (final p in orderedParticipants) {
            if (round < p.zaznamy.length) {
              interleavedRecords.add(MapEntry(p, p.zaznamy[round]));
            }
          }
        }

        // Helper to create a batch of records
        Future<void> createRecordBatch(
          List<MapEntry<TestParticipant, TestRecord>> records,
        ) async {
          for (final entry in records) {
            final p = entry.key;
            final record = entry.value;
            await newRecord.createRecordFromTestData(
              '${p.jmeno} ${p.prijmeni}',
              record,
            );
            await newRecord.waitForFormReady();
          }
        }

        // Split records into 3 batches with navigation interludes between them.
        // This exercises page switching, route stack, and state persistence.
        final totalRecords = interleavedRecords.length;
        final batch1End = totalRecords ~/ 3;
        final batch2End = 2 * totalRecords ~/ 3;

        final batch1 = interleavedRecords.sublist(0, batch1End);
        final batch2 = interleavedRecords.sublist(batch1End, batch2End);
        final batch3 = interleavedRecords.sublist(batch2End);

        await logger.step('Records Batch 1/${batch1.length} records', () async {
          await createRecordBatch(batch1);
        });

        await logger.step('Navigation Interlude: Intake Form visit', () async {
          await dashboard.navigateToIntakeForm();
          await dashboard.waitForKey('IntakeForm_personSearch_input');
          // Navigate back to NewRecordPage
          await dashboard.navigateToNewRecordPage();
          await newRecord.waitForKey('NewRecordPage_participantAutocomplete');
        });

        await logger.step('Records Batch 2/${batch2.length} records', () async {
          await createRecordBatch(batch2);
        });

        await logger.step('Navigation Interlude: Print Center visit', () async {
          await dashboard.navigateToPrintCenter();
          await printCenter.verifyPageShown();
          // Navigate back to NewRecordPage
          await dashboard.navigateToNewRecordPage();
          await newRecord.waitForKey('NewRecordPage_participantAutocomplete');
        });

        await logger.step('Records Batch 3/${batch3.length} records', () async {
          await createRecordBatch(batch3);
        });

        await logger.step('Verify All Records Inserted', () async {
          for (final p in jurskyParkParticipants) {
            if (p.zaznamy.isEmpty) continue;
            final id = await dbHelpers.getParticipantId(p.jmeno, p.prijmeni);
            await dbHelpers.verifyRecords(
              participantId: id,
              expectedRecords: p.zaznamy,
            );
          }
        });

          await logger.step('Verify Record Temperatures (Smetana & Dvořák)', () async {
              final smetanaId = await dbHelpers.getParticipantId('Bedřich', 'Smetana');
            await dbHelpers.verifyRecordTemperature(
              participantId: smetanaId,
                recordName: 'Infekce ucha',
              expectedTemperature: 37.5,
            );
          
            final dvorakId = await dbHelpers.getParticipantId('Antonín', 'Dvořák');
            await dbHelpers.verifyRecordTemperature(
              participantId: dvorakId,
                recordName: 'Stesk po Novém světě',
              expectedTemperature: 38.5,
            );
          });

        // Exercise the NewRecordPage → PersonAndModeFlowPage print path.
        // This path is NEVER tested via PrintCenter — it's a separate Navigator.push.
        await logger.step('Print from NewRecordPage (Karel Čapek)', () async {
          // Participant must be selected for print buttons to be enabled
          final printTarget = jurskyParkParticipants[0]; // Karel Čapek
          await newRecord.selectParticipant(
            '${printTarget.jmeno} ${printTarget.prijmeni}',
          );
          await newRecord.tapPrintFull();

          // PersonAndModeFlowPage auto-selects participant + full mode via initState.
          // Just wait for the page and tap print.
          await personMode.verifyPageShown();

          // Fast-fail: verify mode stage is ready (auto-selection succeeded)
          final autoSelectReady = await personMode.waitForKey(
            'PersonMode_printButton',
            timeout: const Duration(seconds: 5),
          );
          expect(autoSelectReady, isTrue,
              reason: 'Print button should appear after auto-selection');

          await personMode.tapPrintButton();
          await personMode.confirmPrintSuccess();

          final printTargetId = await dbHelpers.getParticipantId(
            printTarget.jmeno,
            printTarget.prijmeni,
          );
          await dbHelpers.waitForParticipantPrintedPersisted(
            jmeno: printTarget.jmeno,
            prijmeni: printTarget.prijmeni,
            expected: true,
          );
          await dbHelpers.waitForAllRecordsPrintedPersisted(
            participantId: printTargetId,
            expected: true,
          );
          await dbHelpers.verifyParticipantPrinted(
            printTarget.jmeno,
            printTarget.prijmeni,
            true,
          );
          await dbHelpers.verifyAllRecordsPrinted(printTargetId, true);

          // Track print in world — Karel has been printed
          world.markPrinted(0); // Index 0 = Karel Čapek

          // "Back to Center" uses popUntil(isFirst) → pops ALL routes to Dashboard
          await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
          await dashboard.pumpAndSettle();

          // Verify PDF was captured
          expect(capture.capturedPdfs.length, equals(3),
              reason:
                  'Expected 3 captured PDFs (2 calibration + 1 NewRecordPage print)');
          expect(capture.capturedPdfs.last.name, contains('Osoba_'),
              reason: 'PDF name should contain participant ID pattern');
        });

        await logger.step('Navigate to Print Center', () async {
          await dashboard.navigateToPrintCenter();
          await dashboard.pumpAndSettle();
        });

        // ============================================================
        // PHASE 4: Event Continued - Baseline Print for Append
        // ============================================================
        logger.section('PHASE 4: Event Continued - Baseline Print for Append');

        await logger.step('Baseline Full Print for Milada', () async {
          await printCenter.tapPersonModeCard();
          await personMode.verifyPageShown();

          await personMode
              .selectParticipant('${milada.jmeno} ${milada.prijmeni}');

          await personMode.selectFullPrintMode();
          await personMode.tapPrintButton();
          await personMode.confirmPrintSuccess();

          final miladaId = await dbHelpers.getParticipantId(
            milada.jmeno,
            milada.prijmeni,
          );
          await dbHelpers.waitForParticipantPrintedPersisted(
            jmeno: milada.jmeno,
            prijmeni: milada.prijmeni,
            expected: true,
          );
          await dbHelpers.waitForAllRecordsPrintedPersisted(
            participantId: miladaId,
            expected: true,
          );
          await dbHelpers.verifyParticipantPrinted(
            milada.jmeno,
            milada.prijmeni,
            true,
          );
          await dbHelpers.verifyAllRecordsPrinted(miladaId, true);

          // Track print in world — Milada has been baseline-printed
          world.markPrinted(6); // Index 6 = Milada Horáková

          await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
          await printCenter.verifyPageShown();

          // Verify PDF was captured for Phase 4 baseline print
          expect(capture.capturedPdfs.length, equals(4),
              reason:
                  'Expected 4 captured PDFs (2 calib + NewRecordPage print + Milada baseline)');
        });

        // ============================================================
        // PHASE 4: Event Continued - Append Print
        // ============================================================
        logger.section('PHASE 4: Event Continued - Append Print');

        await logger.step('Create Append Record for Milada', () async {
          await dashboard.navigateToNewRecordPage();
          await newRecord.waitForKey('NewRecordPage_participantAutocomplete');
          final appendRecord = TestRecord(
            nazev: 'Kontrolní pozorování',
            popis: 'Patient continues to improve, ready for activities',
            hoursAgo: 1,
          );

          await newRecord.createRecordFromTestData(
              '${milada.jmeno} ${milada.prijmeni}', appendRecord);
          await newRecord.waitForFormReady();

          final miladaId =
              await dbHelpers.getParticipantId(milada.jmeno, milada.prijmeni);
          final expectedRecordCount = world.participants[6].zaznamy.length + 1;
          await dbHelpers.waitForRecordsCountPersisted(
            participantId: miladaId,
            expectedCount: expectedRecordCount,
          );

          // Track append record in world — Milada now has one extra record
          world.addRecord(6, appendRecord); // Index 6 = Milada Horáková

          // Use world.participants[6].zaznamy so the append record is included automatically
          await dbHelpers.verifyRecords(
              participantId: miladaId,
              expectedRecords: world.participants[6].zaznamy);
        });

        // ============================================================
        // PHASE 5: Print Center Full + Append with PDF Artifacts
        // ============================================================
        logger.section('PHASE 5: Print Center Full + Append with Artifacts');

        final kafka = jurskyParkParticipants[9];

        await logger.step('Full Print: Franz Kafka', () async {
          await dashboard.navigateToPrintCenter();
          await printCenter.tapPersonModeCard();
          await personMode.verifyPageShown();
          await personMode
              .selectParticipant('${kafka.jmeno} ${kafka.prijmeni}');
          await personMode.selectFullPrintMode();
          await personMode.tapPrintButton();
          await personMode.confirmPrintSuccess();

          final kafkaId = await dbHelpers.getParticipantId(
            kafka.jmeno,
            kafka.prijmeni,
          );
          await dbHelpers.waitForParticipantPrintedPersisted(
            jmeno: kafka.jmeno,
            prijmeni: kafka.prijmeni,
            expected: true,
          );
          await dbHelpers.waitForAllRecordsPrintedPersisted(
            participantId: kafkaId,
            expected: true,
          );
          await dbHelpers.verifyParticipantPrinted(
            kafka.jmeno,
            kafka.prijmeni,
            true,
          );
          await dbHelpers.verifyAllRecordsPrinted(kafkaId, true);

          expect(capture.capturedPdfs.length, equals(5),
              reason:
                  'Expected 5 captured PDFs (2 calib + NewRecord + Milada baseline + Kafka full)');
          final kafkaPdf = capture.capturedPdfs[
              4]; // Index 4: after 2 calib, Čapek[2] and Milada baseline[3]
          expect(kafkaPdf.pageCount, greaterThan(0),
              reason: 'Kafka PDF should have at least 1 page');

          await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
          await printCenter.verifyPageShown();
        });

        await logger.step('Append Print: Milada Horáková', () async {
          await printCenter.tapPersonModeCard();
          await personMode.verifyPageShown();
          await boundedSettle(tester);

          // Explicit wait to ensure participant list loads after navigation
          final listReady = await personMode.waitForKey(
            'select-person',
            timeout: const Duration(seconds: 10),
          );
          if (!listReady) {
            throw TestFailure(
                'Participant list did not load when re-entering PersonMode');
          }

          await personMode
              .selectParticipant('${milada.jmeno} ${milada.prijmeni}');
          await personMode.selectAppendPrintMode();
          await personMode.tapPrintButton();

          final continueFound = await personMode.waitForKey(
            'AppendInstruction_continue',
          );
          expect(continueFound, isTrue,
              reason: 'Append instruction dialog should appear');
          await personMode
              .tap(personMode.findKey('AppendInstruction_continue'));

          await personMode.confirmPrintSuccess();

          final miladaId = await dbHelpers.getParticipantId(
            milada.jmeno,
            milada.prijmeni,
          );
          await dbHelpers.waitForParticipantPrintedPersisted(
            jmeno: milada.jmeno,
            prijmeni: milada.prijmeni,
            expected: true,
          );
          await dbHelpers.waitForAllRecordsPrintedPersisted(
            participantId: miladaId,
            expected: true,
          );
          await dbHelpers.verifyParticipantPrinted(
            milada.jmeno,
            milada.prijmeni,
            true,
          );
          await dbHelpers.verifyAllRecordsPrinted(miladaId, true);
          await dbHelpers.verifyPrintStateContiguous(miladaId);

          expect(capture.capturedPdfs.length, equals(6),
              reason:
                  'Expected 6 captured PDFs (2 calib + NewRecordPage + Milada baseline + Kafka full + Milada append)');
          final miladaPdf = capture.capturedPdfs.last;
          expect(miladaPdf.pageCount, greaterThan(0),
              reason: 'Milada PDF should have at least 1 page');

          await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
          await printCenter.verifyPageShown();
        });

        await logger.step('PDF Structural Verification', () async {
          // We should have 6 PDFs: 2 calib + NewRecordPage(Čapek) + Milada full + Kafka full + Milada append
          expect(capture.capturedPdfs.length, equals(6),
              reason:
                  'PDF Structural Verification: expected 6 PDFs total — 2 calib, Čapek(NewRecord), Milada(full), Kafka(full), Milada(append)');

          final capekPdf = capture.capturedPdfs[2];
          final miladaFullPdf = capture.capturedPdfs[3];
          final kafkaFullPdf = capture.capturedPdfs[4];
          final miladaAppendPdf = capture.capturedPdfs[5];

          // Name verification — each PDF name should contain participant DB ID
          final capekId = await dbHelpers.getParticipantId('Karel', 'Čapek');
          expect(capekPdf.name, equals('Osoba_$capekId'));

          final miladaId =
              await dbHelpers.getParticipantId('Milada', 'Horáková');
          expect(miladaFullPdf.name, equals('Osoba_$miladaId'));
          expect(miladaAppendPdf.name, equals('Osoba_$miladaId'));

          final kafkaId = await dbHelpers.getParticipantId('Franz', 'Kafka');
          expect(kafkaFullPdf.name, equals('Osoba_$kafkaId'));

          // Page count structural assertions
          // Kafka (13 records) should have >= pages than Milada full (9 records)
          expect(kafkaFullPdf.pageCount,
              greaterThanOrEqualTo(miladaFullPdf.pageCount),
              reason: 'Kafka 13 records should produce >= pages than Milada 9');

          // Full print should have >= pages than append (append = only new records)
          expect(miladaFullPdf.pageCount,
              greaterThanOrEqualTo(miladaAppendPdf.pageCount),
              reason: 'Full print should have >= pages than append');

          // All PDFs should have at least 1 page
          for (final pdf in capture.capturedPdfs) {
            expect(pdf.pageCount, greaterThan(0),
                reason: '${pdf.name} should have pages');
          }

          // Byte size: Kafka full > Čapek (more records = larger PDF)
          expect(kafkaFullPdf.bytes.length, greaterThan(capekPdf.bytes.length),
              reason:
                  'Kafka 13 records should produce larger PDF than Čapek 2');
        });

        await logger.step('Print State: Reset + Cascade Test', () async {
          await printCenter.tapStateManagementCard();
          await printState.verifyPageShown();

          // Wait for state list to load after route transition.
          final listReady = await printState.waitForKey(
            'PrintStateManagement_list',
            timeout: const Duration(seconds: 5),
          );
          expect(listReady, isTrue,
              reason:
                  'PrintState list should be visible after entering state management');

          final kafkaId = await dbHelpers.getParticipantId(
            kafka.jmeno,
            kafka.prijmeni,
          );

          await dbHelpers.getParticipantId('Milada', 'Horáková');

          // --- Verify initial state: Kafka fully printed ---
          await printState.expandPerson('Franz Kafka');
          await printState.verifyPersonPrintedBadge('Franz Kafka', true);

          // Collapse Franz before searching for Milada to avoid nested-scroll capture
          await printState.expandPerson('Franz Kafka');
          await tester.pump();

          // Also verify Milada is printed (from Phase 4+5)
          // expandPerson handles scrolling to find the person
          await printState.expandPerson('Milada Horáková');
          await printState.verifyPersonPrintedBadge('Milada Horáková', true);

          // Collapse Milada and re-open Franz for subsequent record-level actions
          await printState.expandPerson('Milada Horáková');
          await tester.pump();
          await printState.expandPerson('Franz Kafka');
          await tester.pump();

          // --- Step 1: Reset all Kafka records → all unprinted ---
          await printState.tapResetAll(kafkaId);
          await tester.pump();

          await printState.verifyPersonPrintedBadge('Franz Kafka', false);
          await printState.verifyRecordPrintedBadge(0, false);
          await dbHelpers.verifyAllRecordsPrinted(kafkaId, false);

          // --- Step 2: Try toggle record 2 ON → BLOCKED (records 0,1 unprinted) ---
          await printState.toggleRecordPrinted(2);
          await tester.pump();
          await printState.verifyRecordPrintedBadge(2, false); // Unchanged

          // --- Step 3: Toggle records 0,1,2 ON sequentially (contiguous prefix) ---
          await printState.toggleRecordPrinted(0);
          await tester.pump();
          await printState.verifyRecordPrintedBadge(0, true);

          await printState.toggleRecordPrinted(1);
          await tester.pump();
          await printState.verifyRecordPrintedBadge(1, true);

          await printState.toggleRecordPrinted(2);
          await tester.pump();
          await printState.verifyRecordPrintedBadge(2, true);

          // Verify contiguous prefix: records 0-2 printed, 3+ unprinted
          await dbHelpers.verifyPrintStateContiguous(kafkaId);

          // --- Step 4: Mark all printed ---
          await printState.tapMarkAll(kafkaId);
          await tester.pump();

          await printState.verifyPersonPrintedBadge('Franz Kafka', true);
          await dbHelpers.verifyAllRecordsPrinted(kafkaId, true);
          await dbHelpers.verifyPrintStateContiguous(kafkaId);

          // Track print state mutation for final boundary verification.
          world.markPrinted(9); // Index 9 = Franz Kafka
        });

        // ============================================================
        // PHASE 6: ADVANCED BULK & NEGATIVE PRINT SCENARIOS
        // ============================================================
        logger.section('PHASE 6: ADVANCED BULK & NEGATIVE PRINT SCENARIOS');

        await logger.step('Action 1: Dumb Print via ParticipantDetail',
            () async {
          // Navigate to EventList via drawer (currently in PrintStateManagement).
          // AppDrawer_event_list is inside AppDrawer_priprava (collapsed ExpansionTile),
          // so we use the dedicated helper that expands it first.
          await dashboard.navigateToEventList();
          await boundedSettle(tester);

          await dashboard.tapEvent('Jurský park');
          await eventDetail.verifyPageShown();

          // Search for P4 Tomáš Masaryk (has NO medical records — 0 zaznamy)
          final tomas = jurskyParkParticipants[3]; // Tomáš Masaryk
          await eventDetail
              .searchParticipant('${tomas.jmeno} ${tomas.prijmeni}');
          final hasDetailBtn = await eventDetail.waitForKey(
            'ParticipantListItem_0_detailButton',
            timeout: const Duration(seconds: 5),
          );
          expect(hasDetailBtn, isTrue,
              reason: 'Tomáš detail button must appear after search filter');
          await eventDetail.tapParticipantDetailButtonByIndex(0);

          await participantDetail.verifyPageShown();
          await participantDetail
              .verifyParticipantName('${tomas.jmeno} ${tomas.prijmeni}');

          // Tap Print button — this goes via ParticipantDetail (4th UI path)
          await participantDetail.tapPrint();
          await personMode.verifyPageShown();

          // It's a dumb print (0 records). Full print mode.
          await personMode.selectFullPrintMode();
          await personMode.tapPrintButton();

          // Should succeed without crashing!
          await personMode.verifyPdfPreviewShown();
          await personMode.confirmPrintSuccess();

          // Verify PDF captured
          expect(capture.capturedPdfs.length, equals(7),
              reason:
                  'Expected 7 PDFs (2 calib, Karel, Milada full, Kafka full, Milada append, Tomáš dumb)');

          // Verify DB Flag for Tomas via getOsobaById
          final tomasId =
              await dbHelpers.getParticipantId(tomas.jmeno, tomas.prijmeni);
          final tomasDb = await db.getOsobaById(tomasId);
          expect(tomasDb.wasPrinted, isTrue,
              reason: 'Dumb Print should update wasPrinted flag');

          world.markPrinted(3); // Tomáš is index 3
        });

        await logger.step('Action 2: Blocked Append Print (Kafka)', () async {
          // Navigate to Print Center via drawer
          await dashboard.navigateToPrintCenter();
          await printCenter.verifyPageShown();

          final kafkaId = await dbHelpers.getParticipantId(
            kafka.jmeno,
            kafka.prijmeni,
          );
          await dbHelpers.verifyParticipantPrinted(
            kafka.jmeno,
            kafka.prijmeni,
            true,
          );
          await dbHelpers.verifyAllRecordsPrinted(kafkaId, true);

          await printCenter.tapPersonModeCard();
          await personMode.verifyPageShown();

          // Kafka is fully printed (all records were marked in Phase 5)
          await personMode
              .selectParticipant('${kafka.jmeno} ${kafka.prijmeni}');

          // Try to select Append mode
          await personMode.selectAppendPrintMode();

          final appendButton =
              tester.widget<FilledButton>(personMode.printButton);
          expect(appendButton.onPressed, isNull,
              reason:
                  'Append print button must be disabled for a fully printed participant');

          // Hard assertion: fully printed participants must not allow append-print.
          await tester.pump(const Duration(milliseconds: 500));
          // Back to Print Center — use bounded settle so queued SnackBars don't hang.
          await tester.tap(find.byIcon(Icons.arrow_back));
          await dashboard
              .pumpSettleOrTimeout(); // safe: SnackBar residue from Phase3/4
        });

        await logger.step('Action 3: Aggregated Print Abandonment', () async {
          await printCenter.verifyPageShown();
          await printCenter.tapAggregatedCard();

          await aggregatedPrint.verifyPageShown();

          // Select two people manually (Emil Zátopek index 5, Karel Čapek index 0)
          final emilId = await dbHelpers.getParticipantId(
              jurskyParkParticipants[5].jmeno,
              jurskyParkParticipants[5].prijmeni);
          final karelId = await dbHelpers.getParticipantId(
              jurskyParkParticipants[0].jmeno,
              jurskyParkParticipants[0].prijmeni);

          await aggregatedPrint.toggleParticipant(emilId);
          await aggregatedPrint.toggleParticipant(karelId);

          await aggregatedPrint.tapPrintButton();

          // PDF should generate (captured before dialog)
          await aggregatedPrint.verifyConfirmationDialogShown();
          expect(capture.capturedPdfs.length, equals(8),
              reason:
                  'Expected 8 PDFs (aggregated PDF generated before abandonment)');

          // ABANDON IT — no DB changes should happen
          await aggregatedPrint.abandonConfirmationDialog();

          // Emil's flags MUST NOT CHANGE (he was not printed before)
          final emilDb = await db.getOsobaById(emilId);
          expect(emilDb.wasPrinted, isFalse,
              reason: 'Abandoned aggregated print must not update DB flags');

          // Boundary checks: selected/unselected participants must keep prior print state.
          final karelDb = await db.getOsobaById(karelId);
          expect(karelDb.wasPrinted, isTrue,
              reason:
                  'Abandoned aggregated print must not revert already-printed selected participant (Karel)');

          final kafkaId = await dbHelpers.getParticipantId(
            jurskyParkParticipants[9].jmeno,
            jurskyParkParticipants[9].prijmeni,
          );
          final kafkaDb = await db.getOsobaById(kafkaId);
          expect(kafkaDb.wasPrinted, isTrue,
              reason:
                  'Abandoned aggregated print must not change non-selected already-printed participant (Kafka)');

          final vaclavId = await dbHelpers.getParticipantId(
            jurskyParkParticipants[2].jmeno,
            jurskyParkParticipants[2].prijmeni,
          );
          final vaclavDb = await db.getOsobaById(vaclavId);
          expect(vaclavDb.wasPrinted, isFalse,
              reason:
                  'Abandoned aggregated print must not mark non-selected unprinted participant (Václav)');

          // Record flags for Emil must remain untouched too.
          await dbHelpers.verifyAllRecordsPrinted(emilId, false);
        });

        await logger.step('Action 4: Ultimate Clear Out (Select All)',
            () async {
          // Still on Aggregated print page — tap Select All to choose everyone
          await aggregatedPrint.toggleSelectAll();

          // Explicitly test unselect-all path before the final run.
          await aggregatedPrint.toggleSelectAll();
          final printButtonAfterUnselect = tester.widget<FilledButton>(
            find.byKey(const Key('Aggregated_printButton')),
          );
          expect(printButtonAfterUnselect.onPressed, isNull,
              reason:
                  'Print button must be disabled when Select All is toggled off (no participants selected)');

          // Re-select all for the final aggregated print.
          await aggregatedPrint.toggleSelectAll();

          await aggregatedPrint.tapPrintButton();
          await aggregatedPrint.confirmSuccessDialog();

          // PDF generated — cumulative total is now 7
          expect(capture.capturedPdfs.length, equals(9),
              reason: 'Expected 9 total PDFs (Final Mega Clear-out PDF)');

          // Mark all world participants as printed
          for (int i = 0; i < world.participants.length; i++) {
            if (!world.participants[i].wasPrinted) {
              world.markPrinted(i);
            }
          }

          // Double-check: query DB for participants still unprinted
          final allParticipants = await db.getParticipantsByCurrentEvent();
          final unprintedP =
              allParticipants.where((p) => p.wasPrinted != true).toList();
          expect(unprintedP, isEmpty,
              reason:
                  'Mega Aggregated print should mark all participants as printed');

          // Full boundary: after mega clear-out, every participant and every record should be printed.
          final participantsWithUnprintedRecords = <String>[];
          for (final p in allParticipants) {
            expect(p.wasPrinted, isTrue,
                reason:
                    'Participant ${p.jmeno} ${p.prijmeni} (id=${p.id}) should be marked printed after mega clear-out');

            final records = await db.getRecordsByParticipantID(p.id);
            final hasUnprintedRecord = records.any((r) => !r.isPrinted);
            if (hasUnprintedRecord) {
              participantsWithUnprintedRecords
                  .add('${p.jmeno} ${p.prijmeni} (id=${p.id})');
            }
          }

          expect(participantsWithUnprintedRecords, isEmpty,
              reason:
                  'All records must be printed for all participants after mega clear-out');
        });

        await logger.step(
            'Final Integrity Check (ExpectedWorldState + Records)', () async {
          await world.verifyAll(dbHelpers, checkRecords: true);
        });

        await logger.step('Write PDF manifest for review', () async {
          final outputDir = capture.outputDir;
          if (outputDir == null) return;

          final manifest = {
            'testName': 'jursky_park_true_e2e',
            'timestamp': DateTime.now().toIso8601String(),
            'prints': capture.capturedPdfs
                .map((p) => {
                      'name': p.name,
                      'pageCount': p.pageCount,
                      'callIndex': p.callIndex,
                      'timestamp': p.timestamp.toIso8601String(),
                      'savedPath': p.savedPath,
                    })
                .toList(),
          };

          final file = File(path.join(outputDir.path, 'test_manifest.json'));
          await file.writeAsString(jsonEncode(manifest), flush: true);

          for (final pdf in capture.capturedPdfs) {
            if (pdf.savedPath != null) {
              AppLogger.l.i('PDF artifact: ${pdf.savedPath}');
            }
          }
        });

        // ============================================================
        // FINAL SUMMARY
        // ============================================================
        logger.section('✅✅✅ FULL E2E WORKFLOW COMPLETE ✅✅✅');

        // Database Sanity Check: Verify no orphaned FK keys (-1)
        await logger.step('Database Sanity: Verify no orphaned FK=-1 keys',
            () async {
          // Check restrictions for orphaned idOsoby
          final allRestrictions = await db.getAllOmezeni();
          final orphanedRestrictions =
              allRestrictions.where((r) => r.idOsoby == -1).toList();
          expect(orphanedRestrictions, isEmpty,
              reason:
                  'Found ${orphanedRestrictions.length} orphaned restrictions with idOsoby=-1');

          // Check medications for orphaned idOsoby
          final allMeds = await db.getAllLeky();
          final orphanedMeds = allMeds.where((m) => m.idOsoby == -1).toList();
          expect(orphanedMeds, isEmpty,
              reason:
                  'Found ${orphanedMeds.length} orphaned medications with idOsoby=-1');

          // Summary
          AppLogger.l.i('✅ Database integrity verified: 0 orphaned FKs found');
        });

        // ============================================================
        // ✅✅✅ TEST BODY COMPLETE - ABOUT TO ENTER TEARDOWN ✅✅✅
        // ============================================================
        // Flush and rethrow any errors collected during the soft-mode run
        try {
          logger.finalize();
        } finally {
          // Explicitly dispose the mounted app tree before framework teardown.
          // This helps ensure controllers cancel stream subscriptions before DB close.
          await tester.pumpWidget(const SizedBox.shrink());
          await boundedSettle(tester);
        }
      });
    });
  });
}
