import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/utils/app_logger.dart';

import '../../infrastructure/data/datasets/jursky_park_data.dart';
import '../../infrastructure/data/models/test_medication.dart';
import '../../infrastructure/data/models/test_restriction.dart';
import '../../infrastructure/data/seeders/jursky_park_seeder.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/participant_detail_robot.dart';
import '../../infrastructure/robots/participant_editor_robot.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';

/// Navigates from the event dashboard to Karel Čapek's edit form.
///
/// Path: EventList → tap event → EventDetail → tap detail button (index 0)
/// → ParticipantDetailPage → tap Edit → ParticipantEditPage
Future<void> _navigateToKarelEdit({
  required EventListRobot dashboard,
  required EventDetailRobot eventDetail,
  required ParticipantDetailRobot participantDetail,
}) async {
  AppLogger.l.i('[ParticipantEdit] Launching app');
  app.main();
  await dashboard.pumpAndSettle();

  AppLogger.l.i('[ParticipantEdit] Opening event');
  final eventFound = await dashboard.waitForText(
    jurskyParkEvent.title,
    timeout: const Duration(seconds: 10),
  );
  expect(eventFound, isTrue, reason: 'Seeded event must appear in dashboard');
  await dashboard.tapEvent(jurskyParkEvent.title);

  AppLogger.l.i('[ParticipantEdit] Verifying EventDetail');
  await eventDetail.verifyPageShown();

  AppLogger.l.i('[ParticipantEdit] Opening Karel Čapek detail (index 0)');
  await eventDetail.tapParticipantDetailButtonByIndex(0);
  await participantDetail.verifyPageShown();
  await participantDetail.verifyParticipantName('Karel Čapek');

  AppLogger.l.i('[ParticipantEdit] Tapping Edit');
  await participantDetail.tapEdit();
  // ParticipantEditPage is now shown; ParticipantEditorRobot auto-detects it.
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Karel Čapek (index 0): address, phone, VZP, no note, no meds, no restrictions.
  // bezinfekcnost=true, zpusobilost=true by default.
  final karel = jurskyParkParticipants[0];

  group('Focused - Participant Edit', () {
    setUp(() async {
      await ModeCoordinator.setIntegrationTestMode(
        testName: 'focused_participant_edit',
      );
      final db =
          (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;
      AppLogger.l.i('[ParticipantEdit] Seeding Jurský Park dataset');
      await JurskyParkSeeder.seed(db);
    });

    tearDown(() async {
      await DatabaseWrapper.dispose();
    });

    // ─────────────────────────────────────────────────────────────────────
    // Test A: Edit address — participants table, text field
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Edit address — persisted to participants table',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        const newAddress = 'Náměstí Míru 5, Praha 2';
        AppLogger.l.i('[ParticipantEdit] Changing address to: $newAddress');
        await participantEditor.enterAdresa(newAddress);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying address in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          adresa: newAddress,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test B: Edit phone — participants table, optional contact field
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Edit parent phone — persisted to participants table',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        const newPhone = '+420777888999';
        AppLogger.l.i('[ParticipantEdit] Changing phone to: $newPhone');
        await participantEditor.enterTelefonRodice(newPhone);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying phone in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          telefonRodice: newPhone,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test C: Add note — participants table, multiline optional field
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Add note — persisted to participants table',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        const note = 'Přišel s robotem. Sledovat interakce.';
        AppLogger.l.i('[ParticipantEdit] Adding note: $note');
        await participantEditor.enterPoznamka(note);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying note in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          poznamka: note,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test D: Toggle checkboxes — participants table, boolean flags with
    //         their own validation logic (only taps if value differs)
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Toggle bezinfekcnost and zpusobilost — boolean flags in participants table',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        // Karel starts with both true — toggle both to false.
        AppLogger.l.i('[ParticipantEdit] Toggling bezinfekcnost → false');
        await participantEditor.setBezinfekcnost(false);
        AppLogger.l.i('[ParticipantEdit] Toggling zpusobilost → false');
        await participantEditor.setZpusobilost(false);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying checkboxes false in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          bezinfekcnost: false,
          zpusobilost: false,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test E: Add medication — leky table (separate table, FK to participant)
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Add medication — persisted to leky table (separate from participants)',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        const newMed = TestMedication(
          nazev: 'Paralen 500mg',
          davkovani: '1 tableta',
          kdy: 'Při bolesti hlavy',
        );
        AppLogger.l.i('[ParticipantEdit] Adding medication: ${newMed.nazev}');
        await participantEditor.addMedication(newMed);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying medication in leky table');
        final participantId =
            await dbHelpers.getParticipantId(karel.jmeno, karel.prijmeni);
        await dbHelpers.verifyMedications(
          participantId: participantId,
          expectedMedications: [newMed],
          participantName: karel.fullName,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test F: Add restriction (omezení type) — omezeni table, typ=1
    //         Separate table with type discrimination (omezení vs. alergie)
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Add restriction (omezení) — persisted to omezeni table with typ=1',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        final newRestriction = TestRestriction.omezeni(
          'Nesmí nosit těžká břemena (záda)',
        );
        AppLogger.l.i(
            '[ParticipantEdit] Adding restriction: ${newRestriction.popis}');
        await participantEditor.addRestriction(newRestriction);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying restriction in omezeni table');
        final participantId =
            await dbHelpers.getParticipantId(karel.jmeno, karel.prijmeni);
        await dbHelpers.verifyRestrictions(
          participantId: participantId,
          expectedRestrictions: [newRestriction],
          participantName: karel.fullName,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test F2: Add allergy (alergie type) — omezeni table, typ=2
    //          Same table as omezení but different type flag — separate test
    //          because the discriminator (typ) has its own validation logic
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Add allergy (alergie) — persisted to omezeni table with typ=2',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        final newAllergy = TestRestriction.alergie(
          'Alergie na penicilin (oznámit lékaři)',
        );
        AppLogger.l.i('[ParticipantEdit] Adding allergy: ${newAllergy.popis}');
        await participantEditor.addRestriction(newAllergy);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying allergy typ=2 in omezeni table');
        final participantId =
            await dbHelpers.getParticipantId(karel.jmeno, karel.prijmeni);
        await dbHelpers.verifyRestrictions(
          participantId: participantId,
          expectedRestrictions: [newAllergy],
          participantName: karel.fullName,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test G: Change insurance company — FK join to pojistovny table
    //         verifyParticipantExists checks zdravotniPojistovna (resolved name)
    // ─────────────────────────────────────────────────────────────────────
    testWidgets(
      'Change insurance company — FK to pojistovny table, resolved on read',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
        );

        // Karel starts on VZP. Change to OZP (seeded by JurskyParkSeeder).
        const newInsurance = 'OZP';
        AppLogger.l
            .i('[ParticipantEdit] Changing insurance to: $newInsurance');
        await participantEditor.enterZdravotniPojistovna(newInsurance);
        await participantEditor.tapSubmit();
        await participantDetail.verifyPageShown();

        AppLogger.l.i('[ParticipantEdit] Verifying insurance FK in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          pojistovna: newInsurance,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );
  });
}
