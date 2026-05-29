import 'package:flutter_test/flutter_test.dart';
import '../../infrastructure/diagnostics/test_bootstrap.dart';

import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/utils/app_logger.dart';

import '../../infrastructure/data/datasets/jursky_park_data.dart';
import '../../infrastructure/data/seeders/jursky_park_seeder.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';

/// Tests editing a participant through the intake flow (not detail page).
///
/// Path: EventList → select event → EventDetail → drawer intake → IntakeForm
/// → select participant → modify note → save → verify DB persistence
///
/// This complements [participant_edit_test.dart] which tests the detail-page path.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late int seededEventId;
  int testCaseCounter = 0;

  group('Focused - Participant Edit via Intake', () {
    setUp(() async {
      // Generate unique testName for each test case to ensure fresh DB file
      testCaseCounter++;
      final uniqueTestName = 'focused_participant_edit_intake_${testCaseCounter}_${DateTime.now().millisecondsSinceEpoch}';
      
      await ModeCoordinator.setIntegrationTestMode(
        testName: uniqueTestName,
      );
      final db =
          (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;
      AppLogger.l.i('[IntakeEdit] Seeding Jurský Park dataset');
      seededEventId = await JurskyParkSeeder.seed(db);

      // Ensure connector/cache updated to seeded event
      final connector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
      await connector.updateCurrentEvent(seededEventId);
    });

    tearDown(() async {
      // Per-test DatabaseWrapper.dispose() removed — global cleanup in flutter_test_config.dart
    });

    testWidgetsWithDiagnostics(
      'Edit participant note via intake form and verify persistence',
      (WidgetTester tester) async {
        final eventListRobot = EventListRobot(tester);
        final eventDetailRobot = EventDetailRobot(tester);
        final intakeRobot = IntakeRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        // Launch app
        AppLogger.l.i('[IntakeEdit] Launching app');
        app.main();
        await eventListRobot.pumpAndSettle();

        // Navigate: EventList → EventDetail
        AppLogger.l.i('[IntakeEdit] Opening event');
        final eventFound = await eventListRobot.waitForText(
          jurskyParkEvent.title,
          timeout: const Duration(seconds: 10),
        );
        expect(eventFound, isTrue,
            reason: 'Seeded event must appear in dashboard');
        await eventListRobot.selectEvent(seededEventId);

        // Navigate: EventDetail → IntakeForm (via drawer)
        AppLogger.l.i('[IntakeEdit] Opening intake form from drawer');
        await eventDetailRobot.tapIntakeFormFromDrawer();
        await intakeRobot.verifyPageShown();

        // Select Karel Čapek from autocomplete
        AppLogger.l.i('[IntakeEdit] Selecting Karel Čapek in intake');
        await intakeRobot.selectParticipant('Karel Čapek');

        // Modify the note field
        final newNote = 'Upraveno během příjmu - testovací poznámka';
        AppLogger.l.i('[IntakeEdit] Modifying note to: $newNote');
        await intakeRobot.modifyNote(newNote);

        // Save the intake form
        AppLogger.l.i('[IntakeEdit] Saving intake');
        await intakeRobot.tapSave();
        // Wait for save to complete (form might reset or show toast)
        await intakeRobot.smartSettle();

        // Verify persistence in database
        AppLogger.l.i('[IntakeEdit] Verifying note persisted in database');
        await dbHelpers.verifyNote(
          jmeno: 'Karel',
          prijmeni: 'Čapek',
          expectedNote: newNote,
        );

        AppLogger.l.i('[IntakeEdit] Test passed');
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    testWidgetsWithDiagnostics(
      'Edit participant with existing restrictions via intake form',
      (WidgetTester tester) async {
        final eventListRobot = EventListRobot(tester);
        final eventDetailRobot = EventDetailRobot(tester);
        final intakeRobot = IntakeRobot(tester);

        // Launch and navigate to intake
        AppLogger.l.i('[IntakeEdit] Launching app');
        app.main();
        await eventListRobot.pumpAndSettle();

        AppLogger.l.i('[IntakeEdit] Opening event');
        final eventFound = await eventListRobot.waitForText(
          jurskyParkEvent.title,
          timeout: const Duration(seconds: 10),
        );
        expect(eventFound, isTrue);
        await eventListRobot.selectEvent(seededEventId);

        AppLogger.l.i('[IntakeEdit] Opening intake form');
        await eventDetailRobot.tapIntakeFormFromDrawer();
        await intakeRobot.verifyPageShown();

        // Select a participant with restrictions
        AppLogger.l.i('[IntakeEdit] Selecting Božena Němcová (has restrictions)');
        await intakeRobot.selectParticipant('Božena Němcová');

        // The form should load with existing restrictions visible
        // This test verifies the intake form can display and handle
        // participants with existing medical data
        AppLogger.l.i(
            '[IntakeEdit] Verifying restrictions loaded in intake form');
        final foundRestrictions = await intakeRobot.waitForKey(
          'RestrictionsWidget_Omezení a alergie_input',
          timeout: const Duration(seconds: 3),
        );
        expect(foundRestrictions, isTrue,
            reason: 'Restrictions field should be visible in intake form');

        // Save without modification (just verify form accepts save)
        AppLogger.l.i('[IntakeEdit] Saving intake without modifications');
        await intakeRobot.tapSave();
        await intakeRobot.smartSettle();

        AppLogger.l.i('[IntakeEdit] Test passed');
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}
