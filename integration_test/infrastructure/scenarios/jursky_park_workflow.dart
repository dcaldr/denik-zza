import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import '../helpers/fake_file_picker.dart';
import '../helpers/fixture_paths.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/screens2/widgets/participant_list_item.dart';

import '../data/datasets/jursky_park_data.dart';
import '../robots/event_list_robot.dart';
import '../robots/event_editor_robot.dart';
import '../robots/event_detail_robot.dart';
import '../robots/participant_editor_robot.dart';
import '../robots/intake_robot.dart';
import '../robots/new_record_robot.dart';
import '../robots/print_center_robot.dart';
import '../robots/first_print_robot.dart';
import '../robots/person_mode_flow_robot.dart';
import '../robots/print_state_robot.dart';
import '../robots/aggregated_print_robot.dart';
import '../robots/participant_detail_robot.dart';
import '../helpers/db_verification_helpers.dart';
import '../data/models/test_record.dart';
import '../data/models/test_restriction.dart';
import '../data/models/test_participant.dart';
import '../data/expected_world_state.dart';
import '../helpers/bounded_settle.dart';
import '../helpers/test_step_logger.dart';
import '../diagnostics/test_route_observer.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'event_setup_scenario.dart';
import 'participant_registration_scenario.dart';
import 'process_intake_scenario.dart';
import '../../../test/utils/capturing_system_interface.dart';

typedef ScreenshotCallback = Future<void> Function(String filename, String screenName);

const jurskyParkScreenshotPlan = <(String filename, String screenName)>[
  ('01_event_list_empty', 'EventListScreen'),
  ('01b_drawer_fresh_start_locked', 'AppDrawer'),
  ('02_event_editor_empty', 'EventEditorScreen'),
  ('03_event_editor_filled', 'EventEditorScreen'),
  ('04_event_list_populated', 'EventListScreen'),
  ('04b_drawer_event_selected', 'AppDrawer'),
  ('05_event_detail_empty', 'EventDetailScreen'),
  ('06_participant_editor_empty', 'ParticipantEditorScreen'),
  ('07b_participant_editor_chip_input', 'ParticipantEditorScreen'),
  ('07_participant_editor_filled', 'ParticipantEditorScreen'),
  ('08_event_detail_populated', 'EventDetailScreen'),
  ('08b_event_detail_search_results', 'EventDetailScreen'),
  ('08c_event_detail_search_empty', 'EventDetailScreen'),
  ('08d_drawer_workflow_unlocked', 'AppDrawer'),
  ('08e_participant_list_directory', 'ParticipantListScreen'),
  ('09_intake_form_empty', 'NewIntakeFormImprovedScreen'),
  ('10_intake_form_autocomplete_open', 'NewIntakeFormImprovedScreen'),
  ('11_intake_form_filled_showcase', 'NewIntakeFormImprovedScreen'),
  ('11b_intake_document_preview', 'FileViewerScreen'),
  ('12_participant_detail_profile', 'ParticipantDetailScreen'),
  ('12b_participant_detail_records', 'ParticipantDetailScreen'),
  ('13_first_print_intro', 'FirstPrintScreen'),
  ('13b_first_print_calibration_preview', 'FirstPrintScreen'),
  ('14_new_record_empty', 'NewRecordPageScreen'),
  ('14b_new_record_autocomplete_open', 'NewRecordPageScreen'),
  ('14c_new_record_patient_health_sheet', 'NewRecordPageScreen'),
  ('14d_new_record_birthdate_dialog', 'NewRecordPageScreen'),
  ('14e_new_record_datetime_picker', 'NewRecordPageScreen'),
  ('15_new_record_filled', 'NewRecordPageScreen'),
  ('15b_new_record_history_list', 'NewRecordPageScreen'),
  ('15c_new_record_history_item_expanded', 'NewRecordPageScreen'),
  ('16_print_center_populated', 'PrintCenterScreen'),
  ('16b_person_mode_full_preview', 'PersonAndModeFlowPage'),
  ('16c_person_mode_append_preview', 'PersonAndModeFlowPage'),
  ('16e_print_state_management', 'PrintStateManagementPage'),
  ('16f_print_state_dialog', 'PrintStateManagementPage'),
  ('16d_aggregated_print_checklist', 'AggregatedPrintPage'),
  ('17_print_center_empty', 'PrintCenterScreen'),
];

/// Core sequence of steps for the Jurský Park E2E workflow.
/// Decoupled to allow 100% DRY reuse in both standard verification and screenshot generation.
Future<void> runJurskyParkWorkflow({
  required WidgetTester tester,
  required TestStepLogger logger,
  ScreenshotCallback? onScreenshot,
  /// When false, do not exercise the screenshot-specific autocomplete branch
  /// during intake; this makes screenshot runs use the same participant
  /// selection path as the protected E2E test for better parity.
  bool useAutocompleteForScreenshot = true,
}) async {
  final capturedScreenshotNames = <String>[];
  final ScreenshotCallback? screenshotCallback = onScreenshot == null
      ? null
      : (String filename, String screenName) async {
          capturedScreenshotNames.add(filename);
          await onScreenshot(filename, screenName);
        };

  final expectedScreenshotNames = jurskyParkScreenshotPlan
      .map((entry) => entry.$1)
      .toList(growable: false);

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
  const int jaraIntakePosition = 8; // Not first/last in intake processing order

  // Nested helper: post-save verification common to all intake scenarios.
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

  // Nested helper to create a batch of records
  Future<void> createRecordBatch(
    List<MapEntry<TestParticipant, TestRecord>> records, {
    bool isFirstBatch = false,
  }) async {
    for (final entry in records) {
      final p = entry.key;
      final record = entry.value;
      if (entry == records.first && isFirstBatch && screenshotCallback != null) {
        await newRecord.selectParticipant('${p.jmeno} ${p.prijmeni}');
        await newRecord.enterTitle(record.nazev);
        await newRecord.enterDescription(record.popis);
        if (record.teplota != null) {
          await newRecord.enterText(newRecord.temperatureInput, record.teplota!.toStringAsFixed(1));
        }
        if (record.poznamka != null) {
          await newRecord.enterNote(record.poznamka!);
        }
        await screenshotCallback('15_new_record_filled', 'NewRecordPageScreen');
        await newRecord.tapSave();
      } else {
        await newRecord.createRecordFromTestData(
          '${p.jmeno} ${p.prijmeni}',
          record,
        );
      }
      await newRecord.waitForFormReady();
    }
  }

  // ============================================================
  // PHASE 1: PreEvent - Create Event & Participants
  // ============================================================
  logger.section('PHASE 1: PreEvent - Create Event & Participants');

  await logger.step('Launch App', () async {
    app.main();
    await tester.pump();
    await dashboard.waitForKey('EventList_add_button',
        timeout: const Duration(seconds: 15));
    // Clear accumulated route history from prior test cases so the changelog
    // assertion at the end counts only dialogs shown during THIS workflow.
    final observer = ZzaAppConfig.testNavigatorObserver as TestRouteObserver?;
    observer?.clearHistory();
    if (screenshotCallback != null) {
      await screenshotCallback('01_event_list_empty', 'EventListScreen');
      await dashboard.openDrawer();
      await screenshotCallback('01b_drawer_fresh_start_locked', 'AppDrawer');
      await tester.binding.handlePopRoute();
      await boundedSettle(tester);
    }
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
      onScreenshot: screenshotCallback,
    );

    // Wait for event to appear (on ActionDetail after creation)
    await eventDetail.waitForKey('EventDetail_addButton',
        timeout: const Duration(seconds: 15));

    if (screenshotCallback != null) {
      // Fix 04/05 duplicate: navigate back to EventList to capture populated event card
      await dashboard.navigateToEventList();
      await dashboard.waitForText(jurskyParkEvent.title);
      await screenshotCallback('04_event_list_populated', 'EventListScreen');

      // 04b: Capture drawer with active event selected
      await dashboard.openDrawer();
      await screenshotCallback('04b_drawer_event_selected', 'AppDrawer');
      await tester.binding.handlePopRoute();
      await boundedSettle(tester);

      // Enter event detail for 05
      await dashboard.tapEvent(jurskyParkEvent.title);
      await eventDetail.verifyPageShown();
      await eventDetail.waitForKey('EventDetail_addButton');
      await screenshotCallback('05_event_detail_empty', 'EventDetailScreen');
    }

    // ✅ DB VERIFICATION
    await dbHelpers.verifyEventExists(jurskyParkEvent.title);
  });

  await logger.step('Navigate to Add Participant', () async {
    // Already on ActionDetail from event creation — verify and proceed
    await eventDetail.verifyPageShown();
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
      // Fill basic form data
      // STRATEGY: Skip manual DOB/Gender entry for most to verify Autocomplete
      // EXCEPTION: Explicitly enter for P3 and P7 to verify manual override works
      final bool manualEntry =
          (i == 2 || i == 6); // P3 (Jan Hus), P7 (Milada Horáková)

      if (i == 6) {
        // Phase 1: PopScope and form reset on ParticipantRegistrationPage with Karel IV
        // Otec vlasti byl zapsán do formuláře, leč před stvrzením pečeti projevil vůli vrátit se k mostu.
        await participantEditor.enterJmeno('Karel');
        await participantEditor.enterPrijmeni('IV.');

        // Tap AppBar back button -> intercepted by PopScope discard dialog
        await participantEditor.tap(participantEditor.findKey('ParticipantRegistrationPage_back_button'));
        await boundedSettle(tester);
        expect(find.text('Neuložené změny'), findsOneWidget,
            reason: 'PopScope discard confirmation dialog should appear on back tap with unsaved data');

        // Tap 'Zrušit' -> stay on form, data preserved
        await participantEditor.tap(find.text('Zrušit'));
        await boundedSettle(tester);
        expect(find.text('Neuložené změny'), findsNothing);
        expect(participantEditor.readFieldText(participantEditor.jmenoInput), equals('Karel'));
        expect(participantEditor.readFieldText(participantEditor.prijmeniInput), equals('IV.'));

        // Tap refresh button -> clears form
        await participantEditor.tap(participantEditor.findKey('ParticipantRegistrationPage_refresh_button'));
        await boundedSettle(tester);

        // Tap AppBar back button -> clean pop without dialog to EventDetail
        await participantEditor.tap(participantEditor.findKey('ParticipantRegistrationPage_back_button'));
        await boundedSettle(tester);
        await eventDetail.verifyPageShown();

        // Re-open registration page to proceed with real registration of Milada Horáková
        await eventDetail.tapAddParticipant();
        await participantEditor.waitForFormReady();
      }

      await runParticipantRegistrationScenario(
        participantEditor: participantEditor,
        participant: p,
        manualEntry: manualEntry,
        index: i,
        onScreenshot: screenshotCallback,
      );

      await dbHelpers.waitForParticipantPersisted(
        jmeno: p.jmeno,
        prijmeni: p.prijmeni,
      );

      // ✅ DB VERIFICATION (Immediate)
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
    final popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue,
        reason:
            'Should be able to pop back from ParticipantRegistrationPage to EventDetail');
    await boundedSettle(tester);
    await eventDetail.verifyPageShown();

    if (screenshotCallback != null) {
      await screenshotCallback('08_event_detail_populated', 'EventDetailScreen');

      // 08b: Filter participants by "a" to showcase multiple matched participants
      await eventDetail.searchParticipant('a');
      final matchedParticipants = find.byType(ParticipantListItem);
      expect(matchedParticipants.evaluate().length, greaterThanOrEqualTo(2),
          reason: 'Searching "a" should match multiple participants on EventDetail');
      await screenshotCallback('08b_event_detail_search_results', 'EventDetailScreen');

      // 08c: Filter participants by "Neznamy" to showcase empty search state
      await eventDetail.searchParticipant('Neznamy');
      await eventDetail.verifyNoSearchResults('Neznamy');
      await screenshotCallback('08c_event_detail_search_empty', 'EventDetailScreen');

      await eventDetail.clearSearch();

      // 08d: Drawer with event and participants (fully unlocked)
      await dashboard.openDrawer();
      await screenshotCallback('08d_drawer_workflow_unlocked', 'AppDrawer');

      // 08e: Open ParticipantList directory from drawer
      await dashboard.tap(dashboard.findKey('AppDrawer_participant_list'));
      await boundedSettle(tester);
      await dashboard.waitForKey('ParticipantList_scaffold');
      await screenshotCallback('08e_participant_list_directory', 'ParticipantListScreen');
      await tester.binding.handlePopRoute();
      await boundedSettle(tester);
      await eventDetail.verifyPageShown();
    }

    await dashboard.navigateToIntakeForm();
    await intake.waitForKey('IntakeForm_saveAndArrived_button');

    // F1 Verification: Expediční počítadlo hlásí klid před bouří (0 / 15 přítomných hladových krků)
    await intake.verifyArrivalProgress(0, 15);

    if (screenshotCallback != null) {
      await screenshotCallback('09_intake_form_empty', 'NewIntakeFormImprovedScreen');
    }
  });

  final intakeOrder = List<int>.generate(
    jurskyParkParticipants.length,
    (idx) => idx,
  )
    ..remove(jaraDatasetIndex)
    ..insert(jaraIntakePosition, jaraDatasetIndex);

  // Process all 16 participants via the scenario.
  await logger.step(
      'Intake: Process all ${jurskyParkParticipants.length} participants',
      () async {
    await runProcessIntakeScenario(
      tester: tester,
      intake: intake,
      participantEditor: participantEditor,
      participants: jurskyParkParticipants,
      intakeOrder: intakeOrder,
      jaraDatasetIndex: jaraDatasetIndex,
      onSelectParticipant: (p, intake) async {
        if (p.jmeno == 'Věra' && p.prijmeni == 'Čáslavská') {
          // Phase 2B: Interactive arrival progress badge & 'Kdo ještě nepřišel' dialog selection
          // Expediční počítadlo odhalilo zbývající hříšníky a umožnilo zápis gymnastky přímo ze seznamu.
          final veraId = await dbHelpers.getParticipantId('Věra', 'Čáslavská');
          await intake.openNotArrivedDialog();
          await intake.selectParticipantFromNotArrivedDialog(veraId);
          return true;
        }
        return false;
      },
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

        // F1 Verification: Po příchodu mistra Cimrmana stav povýšen na 8 přítomných ze 16
        await intake.verifyArrivalProgress(8, 16);

        // Phase 2A: Arrival reversal (Bug #5) on Jára Cimrman (8/16 -> 7/16 -> 8/16)
        // Mistr Cimrman zaevidován dříve, než dokončil průzkum tábořiště. Po stornu spatřen za latrínami.
        await intake.selectParticipant('${p.jmeno} ${p.prijmeni}');
        await intake.verifyArrivalReversalButton(isReversal: true, isFemale: false);
        await intake.tapSaveAndArrived();
        await dbHelpers.waitForArrivalStatusPersisted(
          jmeno: p.jmeno,
          prijmeni: p.prijmeni,
          expectedArrived: false,
        );
        await intake.waitForFormReady();
        await intake.verifyArrivalProgress(7, 16);

        // Znovu vybrat Járu a obnovit příchod (7/16 -> 8/16)
        await intake.selectParticipant('${p.jmeno} ${p.prijmeni}');
        await intake.verifyArrivalReversalButton(isReversal: false, isFemale: false);
        await intake.tapSaveAndArrived();
        await dbHelpers.waitForArrivalStatusPersisted(
          jmeno: p.jmeno,
          prijmeni: p.prijmeni,
          expectedArrived: true,
        );
        await intake.waitForFormReady();
        await intake.verifyArrivalProgress(8, 16);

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

          // Phase 2A: Female variant reversal check on Božena Němcová ('nepřišla a uložit')
          // Paní Božena potvrdila, že gramatika v Deníku ZZA platí i při stornu docházky.
          await intake.selectParticipant('${p.jmeno} ${p.prijmeni}');
          await intake.verifyArrivalReversalButton(isReversal: true, isFemale: true);
          await intake.tapCancel();
          await intake.waitForFormReady();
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
        String? fixtureName;

        if (p.jmeno == 'Karel' && p.prijmeni == 'Čapek') {
          fixtureName = '1.pdf';
        } else if (p.jmeno == 'Božena' && p.prijmeni == 'Němcová') {
          fixtureName = '2.pdf';
        } else if (p.jmeno == 'Alfons' && p.prijmeni == 'Mucha') {
          fixtureName = 'vysoká-široká.pdf';
        } else if (p.jmeno == 'Milada' && p.prijmeni == 'Horáková') {
          fixtureName = '4.pdf';
        } else if (p.jmeno == 'Věra' && p.prijmeni == 'Čáslavská') {
          fixtureName = '6-siroka.pdf';
        } else if (p.jmeno == 'Bedřich' && p.prijmeni == 'Smetana') {
          fixtureName = 'IMG_20260509_172808_066.webp';
        } else if (p.jmeno == 'Jára' && p.prijmeni == 'Cimrman') {
          fixtureName = 'Projekt - Drawing 12107600539814452944.png';
        }

        if (fixtureName != null) {
          final fileToUpload = await resolveFixturePath(fixtureName);
          final fileSize = await File(fileToUpload).length();
          capture.setMockResult(
            FakePlatformFile(
              name: fixtureName,
              size: fileSize,
              path: fileToUpload,
            ),
          );
          await intake.tapUploadDocument();
          await intake.verifyDocumentUploaded();
        }
      },
      onScreenshot: screenshotCallback,
      useAutocompleteForScreenshot: useAutocompleteForScreenshot,
    );
  });

  await logger.step('Verify Arrived Count', () async {
    // 15 arrived (P4 Tomáš used save-only, all others arrived incl. Jára)
    await dbHelpers.verifyArrivedCount(15);
  });

  await logger.step('Phase 2 Integrity Check (ExpectedWorldState)',
      () async {
    // All participants arrived except P4 Tomáš (index 3)
    for (int i = 0; i < jurskyParkParticipants.length; i++) {
      if (i == 3) continue; // Tomáš: save-only
      world.markArrived(i);
    }
    // P2 Božena (index 1): note added during intake
    world.setNote(1, 'Poznámka intake: Dorazila včas');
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

    final handled = await tester.binding.handlePopRoute();
    expect(handled, isTrue,
        reason: 'IntakeForm should be closable via pop');
    await boundedSettle(tester);

    await eventDetail.verifyPageShown();

    // Find Jára Cimrman and navigate to his detail
    await eventDetail.searchParticipant('Jara Cimran');
    await eventDetail.verifyNoSearchResults('Jara Cimran');
    await eventDetail.clearSearch();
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

    if (screenshotCallback != null) {
      await screenshotCallback('12_participant_detail_profile', 'ParticipantDetailScreen');
    }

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
    await boundedSettle(tester);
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

    expect(jaraDb.zpusobilost, isFalse,
        reason: 'Jára zpusobilost should persist as false in DB');

    world.setNote(jaraWorldIndex!, updatedNote);
    world.setZpusobilost(jaraWorldIndex!, false);

    world.addRestriction(jaraWorldIndex!, newRestriction);

    final rList = await db.getOmezeniByParticipantID(jaraId);
    expect(rList.any((r) => r.omezeni == newRestriction.popis), isTrue,
        reason: 'New restriction should be saved to DB');

    await dbHelpers.verifyRestrictions(
      participantId: jaraId,
      expectedRestrictions: world.participants[jaraWorldIndex!].omezeni,
      participantName: '${jara.jmeno} ${jara.prijmeni}',
    );

    if (screenshotCallback != null) {
      await screenshotCallback('12b_participant_detail_records', 'ParticipantDetailScreen');
    }

    final backToDetail = await tester.binding.handlePopRoute();
    expect(backToDetail, isTrue,
        reason: 'Participant detail should pop back to EventDetail');
    await boundedSettle(tester);
  });

  // ============================================================
  // PHASE 2.6: PROFILE ARRIVAL SWITCH & SHORTCUT NAVIGATION
  // ============================================================
  logger.section('PHASE 2.6: PROFILE ARRIVAL SWITCH & SHORTCUT NAVIGATION');

  await logger.step('Toggle Tomáš Masaryk Arrival on Profile', () async {
    // Prezident Masaryk dorazil do tábora na koni dodatečně ze zcela jiného směru.
    // Přepínač na kartě účastníka stvrdil jeho přítomnost bez unavování koně návratem k přijímacímu stolku.
    await eventDetail.searchParticipant('Tomáš Masaryk');
    final hasMasarykDetailButton = await eventDetail.waitForKey(
      'ParticipantListItem_0_detailButton',
      timeout: const Duration(seconds: 8),
    );
    expect(hasMasarykDetailButton, isTrue,
        reason: 'Tomáš Masaryk should appear in search results on EventDetail');
    await eventDetail.tapParticipantDetailButtonByIndex(0);
    await boundedSettle(tester);

    await participantDetail.verifyPageShown();
    await participantDetail.verifyParticipantName('Tomáš Masaryk');

    // Masaryk was saved with save-only (prisel: false)
    await participantDetail.verifyArrivalSwitchState(false);

    // Toggle arrival switch -> prisel: true with CenterToast feedback
    await participantDetail.tapToggleArrival(
      expectedToastMessage: 'Tomáš Masaryk přišel',
    );
    await dbHelpers.waitForArrivalStatusPersisted(
      jmeno: 'Tomáš',
      prijmeni: 'Masaryk',
      expectedArrived: true,
    );
    await dbHelpers.verifyArrivalStatus(
      jmeno: 'Tomáš',
      prijmeni: 'Masaryk',
      expectedArrived: true,
    );
    await participantDetail.verifyArrivalSwitchState(true);

    // Update ExpectedWorldState
    world.markArrived(3); // Index 3 = Tomáš Masaryk
    await dbHelpers.verifyArrivedCount(16);

    // Pop back to EventDetail
    final popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await boundedSettle(tester);
    await eventDetail.clearSearch();
  });

  await logger.step('Shortcut Jump to NewRecordPage from Božena Němcová', () async {
    await eventDetail.searchParticipant('Božena Němcová');
    final hasBozenaDetailButton = await eventDetail.waitForKey(
      'ParticipantListItem_0_detailButton',
      timeout: const Duration(seconds: 8),
    );
    expect(hasBozenaDetailButton, isTrue,
        reason: 'Božena Němcová should appear in search results on EventDetail');
    await eventDetail.tapParticipantDetailButtonByIndex(0);
    await boundedSettle(tester);

    await participantDetail.verifyPageShown();
    await participantDetail.verifyParticipantName('Božena Němcová');

    // Tap "Nový záznam" shortcut button on detail
    await participantDetail.tapNewRecord();
    await boundedSettle(tester);

    // Verify direct jump to NewRecordPage with Božena pre-selected
    await newRecord.waitForKey('NewRecordPage_participantAutocomplete');
    expect(
      find.descendant(
        of: newRecord.findKey('NewRecordPage_participant_header'),
        matching: find.textContaining('Božena Němcová'),
      ),
      findsOneWidget,
      reason: 'NewRecordPage should open with Božena Němcová pre-selected via detail shortcut',
    );

    // Pop back to Božena detail
    final popToDetail = await tester.binding.handlePopRoute();
    expect(popToDetail, isTrue);
    await boundedSettle(tester);
    await participantDetail.verifyPageShown();

    // Pop back to EventDetail
    final popToEvent = await tester.binding.handlePopRoute();
    expect(popToEvent, isTrue);
    await boundedSettle(tester);
    await eventDetail.clearSearch();
  });

  // ============================================================
  // PHASE 2.7: First Print Setup (Printer Calibration)
  // ============================================================
  logger.section('PHASE 2.7: First Print Setup (Printer Calibration)');

  await logger.step('Navigate to Print Center and Start Setup', () async {
    await dashboard.navigateToPrintCenter();
    await printCenter.verifyPageShown();
    await printCenter.tapFirstPrintCard();

    await firstPrint.verifyPageShown();

    if (screenshotCallback != null) {
      await screenshotCallback('13_first_print_intro', 'FirstPrintScreen');
    }

    // Step 0: Explanation
    await firstPrint.tapNext();

    // Step 1: Prepare
    await firstPrint.tapNext();

    if (screenshotCallback != null) {
      await screenshotCallback('13b_first_print_calibration_preview', 'FirstPrintScreen');
    }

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

    await printCenter.verifyPageShown();
  });

  // ============================================================
  // PHASE 3: Event - Medical Records & Print
  // ============================================================
  logger.section('PHASE 3: Event - Medical Records & Print');

  await logger.step('Navigate to New Record', () async {
    await dashboard.navigateToNewRecordPage();
    await newRecord.waitForKey('NewRecordPage_participantAutocomplete');

    if (screenshotCallback != null) {
      await screenshotCallback('14_new_record_empty', 'NewRecordPageScreen');
      // 14b: Capture participant autocomplete input with typed text
      await newRecord.enterText(newRecord.participantAutocomplete, 'Jára');
      await screenshotCallback('14b_new_record_autocomplete_open', 'NewRecordPageScreen');
      await newRecord.enterText(newRecord.participantAutocomplete, '');
    }

    await newRecord.selectParticipant('Jára Cimrman');
    await boundedSettle(tester);

    // F6 Verification: Polní ambulance kontroluje varovný štítek alergie na diletantství
    // On wide screens: health info renders as chips with tooltips.
    // On narrow screens: health info renders as count badges (no tooltips).
    final hasHealthChip = find.byTooltip('Alergie na neúspěch a diletantství').evaluate().isNotEmpty;
    final hasHealthBadges = find.byKey(const Key('NewRecordPage_health_badges')).evaluate().isNotEmpty;
    expect(hasHealthChip || hasHealthBadges, isTrue,
        reason:
            'Allergy restriction should be visible as a chip tooltip (wide) or badge count (narrow)');

    // 14c: Patient health bottom sheet (allergies, restrictions, medications)
    await newRecord.tapHealthInfo();
    await boundedSettle(tester);
    if (screenshotCallback != null) {
      await screenshotCallback('14c_new_record_patient_health_sheet', 'NewRecordPageScreen');
    }
    await newRecord.closeHealthBottomSheet();
    await boundedSettle(tester);

    // Realistic check & 14d: open birthdate info and dismiss
    await newRecord.tapBirthdateInfo();
    await boundedSettle(tester);
    expect(find.byKey(const Key('NewRecordPage_birthdate_dialog_close')), findsOneWidget);
    if (screenshotCallback != null) {
      await screenshotCallback('14d_new_record_birthdate_dialog', 'NewRecordPageScreen');
    }
    await newRecord.closeBirthdateInfoDialog();
    await boundedSettle(tester);

    // Realistic check & 14e: open date/time change dialog and cancel
    await newRecord.tapDateTimeChange();
    await boundedSettle(tester);
    if (screenshotCallback != null) {
      await screenshotCallback('14e_new_record_datetime_picker', 'NewRecordPageScreen');
    }
    await newRecord.cancelTimePicker();
    await boundedSettle(tester);

    await newRecord.verifyZpusobilostButtonEnabled(true);

    await newRecord.tapZpusobilostButton();

    expect(find.byKey(const Key('FileViewerScreen_title')), findsOneWidget);

    final popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await boundedSettle(tester);

    await newRecord.verifyPageShown();
  });

  final husTransferredRecord = jurskyParkParticipants[2].zaznamy[0]; // Jan Hus: 'Spálení sluncem'
  final capekPrintRecord = jurskyParkParticipants[0].zaznamy[1]; // Karel Čapek: 'Nespavost'

  await logger.step('Phase 3A: Form Safeguards & Record Transfer', () async {
    // 1. Unsaved badge & PopScope on Karel Čapek
    // Karel Čapek spěchal do tiskového střediska dříve, než stačil inkoust zaschnout.
    // Záchytný dialog vrátil roztržitého autora k rozepsanému dramatu o robotech.
    await newRecord.selectParticipant('Karel Čapek');
    await newRecord.enterTitle('Rozepsané drama');
    await newRecord.enterText(newRecord.temperatureInput, '37.4');
    newRecord.verifyUnsavedBadgeVisible(true);

    // Press cancel button -> intercepted by PopScope dialog
    await newRecord.tapCancel();
    await boundedSettle(tester);
    expect(find.text('Neuložené změny'), findsOneWidget,
        reason: 'Unsaved changes dialog should appear on cancel tap');

    // Test 'Zrušit' -> stay on form, badge still visible
    await newRecord.tap(find.text('Zrušit'));
    await boundedSettle(tester);
    expect(find.text('Neuložené změny'), findsNothing);
    newRecord.verifyUnsavedBadgeVisible(true);

    // Test 'Odejít' -> discard and pop
    await newRecord.tapCancel();
    await boundedSettle(tester);
    expect(find.text('Neuložené změny'), findsOneWidget);
    await newRecord.tap(find.text('Odejít'));
    await boundedSettle(tester);

    // Re-enter NewRecordPage
    await dashboard.navigateToNewRecordPage();
    await newRecord.waitForKey('NewRecordPage_participantAutocomplete');

    // 2. Allergy warning SnackBar (Větev 2: Empty form -> Select person with allergies)
    await newRecord.enterTitle('Akutní ošetření');
    await newRecord.enterDescription('Rozepsaný stav před výběrem');
    await newRecord.selectParticipant('Jan Hus');
    await boundedSettle(tester);

    expect(
      find.text('⚠️ Účastník má evidované alergie nebo léky. Zkontrolujte prosím rozepsané ošetření.'),
      findsOneWidget,
      reason: 'Allergy warning SnackBar should be displayed when selecting participant with restrictions',
    );

    // Clear SnackBar and discard temporary entry
    tester.binding.scheduleFrame();
    final messenger = ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first));
    messenger.clearSnackBars();

    await newRecord.tapCancel();
    await boundedSettle(tester);
    await newRecord.tap(find.text('Odejít'));
    await boundedSettle(tester);

    // Re-enter NewRecordPage for transfer test
    await dashboard.navigateToNewRecordPage();
    await newRecord.waitForKey('NewRecordPage_participantAutocomplete');

    // 3. Transfer dialog (Větev 1: Masaryk -> Jan Hus transfer)
    await newRecord.selectParticipant('Tomáš Masaryk');
    await newRecord.enterTitle(husTransferredRecord.nazev);
    await newRecord.enterDescription(husTransferredRecord.popis);

    // In autocomplete, select Jan Hus while treatment is in progress
    await newRecord.selectAutocompleteItem(newRecord.participantAutocomplete, 'Jan Hus');
    await boundedSettle(tester);

    expect(find.textContaining('Změna účastníka: Tomáš Masaryk ➔ Jan Hus'), findsOneWidget,
        reason: 'Participant switch dialog should appear');
    expect(newRecord.findKey('switch_dialog_cancel_button'), findsOneWidget,
        reason: 'Switch dialog cancel button should be present');
    expect(newRecord.findKey('switch_dialog_discard_button'), findsOneWidget,
        reason: 'Switch dialog discard button should be present');
    expect(newRecord.findKey('switch_dialog_transfer_button'), findsOneWidget,
        reason: 'Switch dialog transfer button should be present');

    // Choose 'Přenést ošetření na nového účastníka'
    await newRecord.confirmSwitchTransfer();
    await boundedSettle(tester);

    // Verify Jan Hus is selected and fields retained
    expect(
      find.descendant(
        of: newRecord.findKey('NewRecordPage_participant_header'),
        matching: find.textContaining('Jan Hus'),
      ),
      findsOneWidget,
    );
    expect(newRecord.readFieldText(newRecord.titleInput), equals(husTransferredRecord.nazev));
    expect(newRecord.readFieldText(newRecord.descriptionInput), equals(husTransferredRecord.popis));

    // Save record for Jan Hus
    await newRecord.tapSave();
    await newRecord.waitForFormReady();

    // Verify in DB: Masaryk has 0 records, Jan Hus has 1 record
    final masarykId = await dbHelpers.getParticipantId('Tomáš', 'Masaryk');
    final masarykRecords = await db.getRecordsByParticipantID(masarykId);
    expect(masarykRecords, isEmpty,
        reason: 'Tomáš Masaryk should have 0 records after transfer');

    final husId = await dbHelpers.getParticipantId('Jan', 'Hus');
    final husRecords = await db.getRecordsByParticipantID(husId);
    expect(husRecords.length, equals(1),
        reason: 'Jan Hus should have 1 record after transfer save');
    expect(husRecords.first.nazev, equals(husTransferredRecord.nazev));
  });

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
        final rec = p.zaznamy[round];
        // Exclude records already inserted in Phase 3A or to be inserted in Phase 3C
        if (p.jmeno == 'Jan' && p.prijmeni == 'Hus' && rec.nazev == husTransferredRecord.nazev) {
          continue;
        }
        if (p.jmeno == 'Karel' && p.prijmeni == 'Čapek' && rec.nazev == capekPrintRecord.nazev) {
          continue;
        }
        interleavedRecords.add(MapEntry(p, rec));
      }
    }
  }

  final totalRecords = interleavedRecords.length;
  final batch1End = totalRecords ~/ 3;
  final batch2End = 2 * totalRecords ~/ 3;

  final batch1 = interleavedRecords.sublist(0, batch1End);
  final batch2 = interleavedRecords.sublist(batch1End, batch2End);
  final batch3 = interleavedRecords.sublist(batch2End);

  await logger.step('Records Batch 1/${batch1.length} records', () async {
    await createRecordBatch(batch1, isFirstBatch: true);
  });

  await logger.step(
      'Navigation Interlude: Intake Form visit & finální kontrola stavu příchodů',
      () async {
    await dashboard.navigateToIntakeForm();
    await dashboard.waitForKey('IntakeForm_personSearch_input');
    // F1 Verification: Všech 16 účastníků dorazilo (Tomáš Masaryk potvrzen v Fázi 2.6)
    await intake.verifyArrivalProgress(16, 16);
    await dashboard.navigateToNewRecordPage();
    await newRecord.waitForKey('NewRecordPage_participantAutocomplete');
  });

  await logger.step('Records Batch 2/${batch2.length} records', () async {
    await createRecordBatch(batch2);
  });

  await logger.step('Navigation Interlude: Print Center visit', () async {
    await dashboard.navigateToPrintCenter();
    await printCenter.verifyPageShown();
    await dashboard.navigateToNewRecordPage();
    await newRecord.waitForKey('NewRecordPage_participantAutocomplete');
  });

  await logger.step('Records Batch 3/${batch3.length} records', () async {
    await createRecordBatch(batch3);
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

    // Phase 3B UI verification: Bedřich Smetana (37,5 °C)
    // Deník ZZA striktně odmítá cizácké tečky v tělesných teplotách. Mistr Smetana má poctivých 37,5 °C s čárkou.
    final smetanaRecords = await db.getRecordsByParticipantID(smetanaId);
    final uchoRecord = smetanaRecords.firstWhere((r) => r.nazev == 'Infekce ucha');
    await newRecord.selectParticipant('Bedřich Smetana');
    await boundedSettle(tester);

    // Compact badge check
    await newRecord.verifyTemperatureBadgeInHistory(
      recordId: uchoRecord.idZaznamu,
      expectedText: '37,5 °C',
      expanded: false,
    );

    // Expand record -> verify expanded badge
    await newRecord.tap(newRecord.findKey('NewRecordHistory_toggle_${uchoRecord.idZaznamu}'));
    await boundedSettle(tester);
    await newRecord.verifyTemperatureBadgeInHistory(
      recordId: uchoRecord.idZaznamu,
      expectedText: '37,5 °C',
      expanded: true,
    );
    // Collapse back
    await newRecord.tap(newRecord.findKey('NewRecordHistory_toggle_${uchoRecord.idZaznamu}'));
    await boundedSettle(tester);

    // Phase 3B UI verification: Antonín Dvořák (38,5 °C)
    final dvorakRecords = await db.getRecordsByParticipantID(dvorakId);
    final dvorakRecord = dvorakRecords.firstWhere((r) => r.nazev == 'Stesk po Novém světě');
    await newRecord.selectParticipant('Antonín Dvořák');
    await boundedSettle(tester);

    // Compact badge check
    await newRecord.verifyTemperatureBadgeInHistory(
      recordId: dvorakRecord.idZaznamu,
      expectedText: '38,5 °C',
      expanded: false,
    );

    // Expand record -> verify expanded badge
    await newRecord.tap(newRecord.findKey('NewRecordHistory_toggle_${dvorakRecord.idZaznamu}'));
    await boundedSettle(tester);
    await newRecord.verifyTemperatureBadgeInHistory(
      recordId: dvorakRecord.idZaznamu,
      expectedText: '38,5 °C',
      expanded: true,
    );
    // Collapse back
    await newRecord.tap(newRecord.findKey('NewRecordHistory_toggle_${dvorakRecord.idZaznamu}'));
    await boundedSettle(tester);
  });

  await logger.step('Print from NewRecordPage (Karel Čapek)', () async {
    final printTarget = jurskyParkParticipants[0]; // Karel Čapek
    await newRecord.selectParticipant(
      '${printTarget.jmeno} ${printTarget.prijmeni}',
    );

    // Phase 3C: Draft treatment and tap print to trigger unsaved dialog
    // Karel Čapek chtěl tisknout dřív, než inkoust zaschl. Dialog zabránil ztrátě rukopisu.
    await newRecord.enterTitle(capekPrintRecord.nazev);
    await newRecord.enterDescription(capekPrintRecord.popis);

    await newRecord.tapPrintFull();
    await boundedSettle(tester);
    expect(find.text('Neuložený záznam'), findsOneWidget,
        reason: 'Unsaved record dialog should appear before printing');

    // Test 'Zrušit' -> stay on form, record unsaved
    await newRecord.tap(find.text('Zrušit'));
    await boundedSettle(tester);
    expect(find.text('Neuložený záznam'), findsNothing);

    // Tap print again -> choose 'Uložit a tisknout'
    await newRecord.tapPrintFull();
    await boundedSettle(tester);
    expect(find.text('Neuložený záznam'), findsOneWidget);

    await newRecord.confirmSaveAndPrint();
    await boundedSettle(tester);

    await personMode.verifyPageShown();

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

    world.markPrinted(0); // Index 0 = Karel Čapek

    await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
    await boundedSettle(tester);

    expect(capture.capturedPdfs.length, equals(3),
        reason:
            'Expected 3 captured PDFs (2 calibration + 1 NewRecordPage print)');
    expect(capture.capturedPdfs.last.name, contains('Osoba_'),
        reason: 'PDF name should contain participant ID pattern');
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

  await logger.step('Navigate to Print Center', () async {
    await dashboard.navigateToPrintCenter();
    await boundedSettle(tester);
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

    world.markPrinted(6); // Index 6 = Milada Horáková

    await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
    await printCenter.verifyPageShown();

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
    await newRecord.selectParticipant('${milada.jmeno} ${milada.prijmeni}');
    await boundedSettle(tester);

    if (screenshotCallback != null) {
      await screenshotCallback('15b_new_record_history_list', 'NewRecordPageScreen');
    }

    await newRecord.toggleFirstHistoryRecord();
    newRecord.verifyHistoryExpanded(isExpanded: true);

    if (screenshotCallback != null) {
      await screenshotCallback('15c_new_record_history_item_expanded', 'NewRecordPageScreen');
    }

    final appendRecord = TestRecord(
      nazev: 'Kontrolní pozorování',
      popis: 'Patient continues to improve, ready for activities',
      hoursAgo: 1,
    );

    await newRecord.enterTitle(appendRecord.nazev);
    await newRecord.enterDescription(appendRecord.popis);
    await newRecord.tapSave();
    await newRecord.waitForFormReady();

    final miladaId =
        await dbHelpers.getParticipantId(milada.jmeno, milada.prijmeni);
    final expectedRecordCount = world.participants[6].zaznamy.length + 1;
    await dbHelpers.waitForRecordsCountPersisted(
      participantId: miladaId,
      expectedCount: expectedRecordCount,
    );

    world.addRecord(6, appendRecord); // Index 6 = Milada Horáková

    await dbHelpers.verifyRecords(
        participantId: miladaId,
        expectedRecords: world.participants[6].zaznamy);

    // Test quick append print route from NewRecordPage
    await newRecord.tapPrintAppend();
    await boundedSettle(tester);
    await personMode.verifyPageShown();
    await personMode.waitForKey('PersonMode_appendPrint');
    expect(personMode.isAppendPrintSelected(), isTrue);
    // Pop back to continue workflow
    final poppedFromPersonMode = await tester.binding.handlePopRoute();
    expect(poppedFromPersonMode, isTrue);
    await boundedSettle(tester);
    await newRecord.verifyPageShown();
  });

  // ============================================================
  // PHASE 5: Print Center Full + Append with PDF Artifacts
  // ============================================================
  logger.section('PHASE 5: Print Center Full + Append with Artifacts');

  final kafka = jurskyParkParticipants[9];

  await logger.step('Full Print: Franz Kafka', () async {
    await dashboard.navigateToPrintCenter();
    await printCenter.verifyPageShown();

    if (screenshotCallback != null) {
      await screenshotCallback('16_print_center_populated', 'PrintCenterScreen');
    }

    await printCenter.tapPersonModeCard();
    await personMode.verifyPageShown();
    await personMode
        .selectParticipant('${kafka.jmeno} ${kafka.prijmeni}');
    await personMode.selectFullPrintMode();

    if (screenshotCallback != null) {
      await screenshotCallback('16b_person_mode_full_preview', 'PersonAndModeFlowPage');
      await personMode.selectAppendPrintMode();
      await screenshotCallback('16c_person_mode_append_preview', 'PersonAndModeFlowPage');
      await personMode.selectFullPrintMode();
    }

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
    final kafkaPdf = capture.capturedPdfs[4];
    expect(kafkaPdf.pageCount, greaterThan(0),
        reason: 'Kafka PDF should have at least 1 page');

    await personMode.tap(personMode.findKey('PersonMode_backToCenter'));
    await printCenter.verifyPageShown();
  });

  await logger.step('Append Print: Milada Horáková', () async {
    await printCenter.tapPersonModeCard();
    await personMode.verifyPageShown();
    await boundedSettle(tester);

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
    expect(capture.capturedPdfs.length, equals(6),
        reason:
            'PDF Structural Verification: expected 6 PDFs total — 2 calib, Čapek(NewRecord), Milada(full), Kafka(full), Milada(append)');

    final capekPdf = capture.capturedPdfs[2];
    final miladaFullPdf = capture.capturedPdfs[3];
    final kafkaFullPdf = capture.capturedPdfs[4];
    final miladaAppendPdf = capture.capturedPdfs[5];

    final capekId = await dbHelpers.getParticipantId('Karel', 'Čapek');
    expect(capekPdf.name, equals('Osoba_${capekId}_Uplny'));

    final miladaId =
        await dbHelpers.getParticipantId('Milada', 'Horáková');
    expect(miladaFullPdf.name, equals('Osoba_${miladaId}_Uplny'));
    expect(miladaAppendPdf.name, equals('Osoba_${miladaId}_Dostisk'));

    final kafkaId = await dbHelpers.getParticipantId('Franz', 'Kafka');
    expect(kafkaFullPdf.name, equals('Osoba_${kafkaId}_Uplny'));

    expect(kafkaFullPdf.pageCount,
        greaterThanOrEqualTo(miladaFullPdf.pageCount),
        reason: 'Kafka 13 records should produce >= pages than Milada 9');

    expect(miladaFullPdf.pageCount,
        greaterThanOrEqualTo(miladaAppendPdf.pageCount),
        reason: 'Full print should have >= pages than append');

    for (final pdf in capture.capturedPdfs) {
      expect(pdf.pageCount, greaterThan(0),
          reason: '${pdf.name} should have pages');
    }

    expect(kafkaFullPdf.bytes.length, greaterThan(capekPdf.bytes.length),
        reason:
            'Kafka 13 records should produce larger PDF than Čapek 2');
  });

  await logger.step('Print State: Reset + Cascade Test', () async {
    await printCenter.tapStateManagementCard();
    await printState.verifyPageShown();

    final listReady = await printState.waitForKey(
      'PrintStateManagement_list',
      timeout: const Duration(seconds: 5),
    );
    expect(listReady, isTrue,
        reason:
            'PrintState list should be visible after entering state management');

    if (screenshotCallback != null) {
      await screenshotCallback('16e_print_state_management', 'PrintStateManagementPage');
    }

    final kafkaId = await dbHelpers.getParticipantId(
      kafka.jmeno,
      kafka.prijmeni,
    );

    // Initial state: Kafka fully printed
    await printState.expandPerson('Franz Kafka');
    await printState.verifyPersonPrintedBadge('Franz Kafka', true);

    if (screenshotCallback != null) {
      // Filename kept for backwards compatibility; captures expanded inline row.
      await screenshotCallback('16f_print_state_dialog', 'PrintStateManagementPage');
    }

    // Collapse Franz
    await printState.expandPerson('Franz Kafka');
    await tester.pump();

    // Verify Milada is printed
    await printState.expandPerson('Milada Horáková');
    await printState.verifyPersonPrintedBadge('Milada Horáková', true);

    // Collapse Milada and re-open Franz
    await printState.expandPerson('Milada Horáková');
    await tester.pump();
    await printState.expandPerson('Franz Kafka');
    await tester.pump();

    // Reset Franz
    await printState.tapResetAll(kafkaId);
    await tester.pump();

    await printState.verifyPersonPrintedBadge('Franz Kafka', false);
    await printState.verifyRecordPrintedBadge(0, false);
    await dbHelpers.verifyAllRecordsPrinted(kafkaId, false);

    // Blocked append (record 2 cannot be printed when earlier records and header are unprinted)
    await printState.toggleRecordPrinted(2);
    await tester.pump();
    await printState.verifyRecordPrintedBadge(2, false);

    // Contiguous toggle: first mark person header as printed
    await printState.tapPersonBadge('Franz Kafka');
    await tester.pump();
    await printState.verifyPersonPrintedBadge('Franz Kafka', true);

    // Now records can be toggled contiguously
    await printState.toggleRecordPrinted(0);
    await tester.pump();
    await printState.verifyRecordPrintedBadge(0, true);

    await printState.toggleRecordPrinted(1);
    await tester.pump();
    await printState.verifyRecordPrintedBadge(1, true);

    await printState.toggleRecordPrinted(2);
    await tester.pump();
    await printState.verifyRecordPrintedBadge(2, true);

    await dbHelpers.verifyPrintStateContiguous(kafkaId);

    // Mark all
    await printState.tapMarkAll(kafkaId);
    await tester.pump();

    await printState.verifyPersonPrintedBadge('Franz Kafka', true);
    await dbHelpers.verifyAllRecordsPrinted(kafkaId, true);
    await dbHelpers.verifyPrintStateContiguous(kafkaId);

    world.markPrinted(9);
  });

  // ============================================================
  // PHASE 6: ADVANCED BULK & NEGATIVE PRINT SCENARIOS
  // ============================================================
  logger.section('PHASE 6: ADVANCED BULK & NEGATIVE PRINT SCENARIOS');

  await logger.step('Action 1: Dumb Print via ParticipantDetail',
      () async {
    await dashboard.navigateToEventList();
    await boundedSettle(tester);

    await dashboard.tapEvent('Jurský park');
    await eventDetail.verifyPageShown();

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

    await participantDetail.tapPrint();
    await personMode.verifyPageShown();

    await personMode.selectFullPrintMode();
    await personMode.tapPrintButton();

    await personMode.verifyPdfPreviewShown();
    await personMode.confirmPrintSuccess();

    expect(capture.capturedPdfs.length, equals(7),
        reason:
            'Expected 7 PDFs (2 calib, Karel, Milada full, Kafka full, Milada append, Tomáš dumb)');

    final tomasId =
        await dbHelpers.getParticipantId(tomas.jmeno, tomas.prijmeni);
    final tomasDb = await db.getOsobaById(tomasId);
    expect(tomasDb.wasPrinted, isTrue,
        reason: 'Dumb Print should update wasPrinted flag');

    world.markPrinted(3);
  });

  await logger.step('Action 2: Blocked Append Print (Kafka)', () async {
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

    await personMode
        .selectParticipant('${kafka.jmeno} ${kafka.prijmeni}');

    await personMode.selectAppendPrintMode();

    final appendButton =
        tester.widget<FilledButton>(personMode.printButton);
    expect(appendButton.onPressed, isNull,
        reason:
            'Append print button must be disabled for a fully printed participant');

    await boundedSettle(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await dashboard.pumpSettleOrTimeout();
  });

  await logger.step('Action 3: Aggregated Print Abandonment', () async {
    await printCenter.verifyPageShown();
    await printCenter.tapAggregatedCard();

    await aggregatedPrint.verifyPageShown();

    if (screenshotCallback != null) {
      await screenshotCallback('16d_aggregated_print_checklist', 'AggregatedPrintPage');
    }

    final emilId = await dbHelpers.getParticipantId(
        jurskyParkParticipants[5].jmeno,
        jurskyParkParticipants[5].prijmeni);
    final karelId = await dbHelpers.getParticipantId(
        jurskyParkParticipants[0].jmeno,
        jurskyParkParticipants[0].prijmeni);

    await aggregatedPrint.toggleParticipant(emilId);
    await aggregatedPrint.toggleParticipant(karelId);

    await aggregatedPrint.tapPrintButton();

    await aggregatedPrint.verifyConfirmationDialogShown();
    expect(capture.capturedPdfs.length, equals(8),
        reason:
            'Expected 8 PDFs (aggregated PDF generated before abandonment)');

    await aggregatedPrint.abandonConfirmationDialog();

    final emilDb = await db.getOsobaById(emilId);
    expect(emilDb.wasPrinted, isFalse,
        reason: 'Abandoned aggregated print must not update DB flags');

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

    await dbHelpers.verifyAllRecordsPrinted(emilId, false);
  });

  await logger.step('Action 4: Ultimate Clear Out (Select All)',
      () async {
    await aggregatedPrint.toggleSelectAll();

    await aggregatedPrint.toggleSelectAll();
    final printButtonAfterUnselect = tester.widget<FilledButton>(
      find.byKey(const Key('Aggregated_printButton')),
    );
    expect(printButtonAfterUnselect.onPressed, isNull,
        reason:
            'Print button must be disabled when Select All is toggled off (no participants selected)');

    await aggregatedPrint.toggleSelectAll();

    await aggregatedPrint.tapPrintButton();
    await aggregatedPrint.confirmSuccessDialog();

    expect(capture.capturedPdfs.length, equals(9),
        reason: 'Expected 9 total PDFs (Final Mega Clear-out PDF)');

    for (int i = 0; i < world.participants.length; i++) {
      if (!world.participants[i].wasPrinted) {
        world.markPrinted(i);
      }
    }

    final allParticipants = await db.getParticipantsByCurrentEvent();
    final unprintedP =
        allParticipants.where((p) => p.wasPrinted != true).toList();
    expect(unprintedP, isEmpty,
        reason:
            'Mega Aggregated print should mark all participants as printed');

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

    // Pop back to Print Center to capture empty/clean PrintCenter dashboard
    final popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await printCenter.verifyPageShown();

    if (screenshotCallback != null) {
      // Filename kept for backwards compatibility; captures Print Center after bulk print.
      await screenshotCallback('17_print_center_empty', 'PrintCenterScreen');
    }
  });

  await logger.step(
      'Final Integrity Check (ExpectedWorldState + Records)', () async {
    await world.verifyAll(dbHelpers, checkRecords: true);
  });

  await logger.step(
      'Verify changelog dialog appeared at most once', () async {
    final observer = ZzaAppConfig.testNavigatorObserver as TestRouteObserver?;
    if (observer == null) return;
    final changelogRoutes = observer.getHistory().where(
      (name) => name == 'ChangelogDialog',
    ).toList();
    expect(changelogRoutes.length, lessThanOrEqualTo(1),
      reason: 'Changelog dialog should appear 0-1 times during entire E2E workflow');
  });

  await logger.step('Verify Screenshot Contract', () async {
    if (screenshotCallback == null) return;
    expect(capturedScreenshotNames, equals(expectedScreenshotNames),
        reason:
            'Jurský Park screenshots should be captured once each in flow order');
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

  await logger.step('Database Sanity: Verify no orphaned FK=-1 keys',
      () async {
    final allRestrictions = await db.getAllOmezeni();
    final orphanedRestrictions =
        allRestrictions.where((r) => r.idOsoby == -1).toList();
    expect(orphanedRestrictions, isEmpty,
        reason:
            'Found ${orphanedRestrictions.length} orphaned restrictions with idOsoby=-1');

    final allMeds = await db.getAllLeky();
    final orphanedMeds = allMeds.where((m) => m.idOsoby == -1).toList();
    expect(orphanedMeds, isEmpty,
        reason:
            'Found ${orphanedMeds.length} orphaned medications with idOsoby=-1');

    AppLogger.l.i('✅ Database integrity verified: 0 orphaned FKs found');
  });
}

extension PersonModeFlowRobotExt on PersonModeFlowRobot {
  bool isAppendPrintSelected() => appendPrintMode.evaluate().isNotEmpty;
}
