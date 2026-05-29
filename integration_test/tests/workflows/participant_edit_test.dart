import 'package:flutter_test/flutter_test.dart';
import '../../infrastructure/diagnostics/test_bootstrap.dart';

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
  required int eventId,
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
  await dashboard.selectEvent(eventId);

  AppLogger.l.i('[ParticipantEdit] Verifying EventDetail');
  await eventDetail.verifyPageShown();

  AppLogger.l.i('[ParticipantEdit] Opening Karel Čapek detail (index 0)');
  await eventDetail.tapParticipantDetailButtonByIndex(0);

  AppLogger.l.i('[ParticipantEdit] Tapping Edit');
  await participantDetail.tapEdit();
  // ParticipantEditPage is now shown; ParticipantEditorRobot auto-detects it.
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Karel Čapek (index 0): address, phone, VZP, no note, no meds, no restrictions.
  // bezinfekcnost=true, zpusobilost=true by default.
  final karel = jurskyParkParticipants[0];
  late int seededEventId;
  int testCaseCounter = 0;

  group('Focused - Participant Edit', () {
    setUp(() async {
      // Generate unique testName for each test case to ensure fresh DB file
      testCaseCounter++;
      final uniqueTestName = 'focused_participant_edit_${testCaseCounter}_${DateTime.now().millisecondsSinceEpoch}';
      
      await ModeCoordinator.setIntegrationTestMode(
        testName: uniqueTestName,
      );
      final db =
          (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;
      AppLogger.l.i('[ParticipantEdit] Seeding Jurský Park dataset');
        seededEventId = await JurskyParkSeeder.seed(db);

      // Ensure connector/cache + FileManager are updated to the seeded event
      final connector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
        await connector.updateCurrentEvent(seededEventId);
    });

    tearDown(() async {
      // Per-test DatabaseWrapper.dispose() removed — global cleanup in flutter_test_config.dart
    });

    // ─────────────────────────────────────────────────────────────────────
    // Test A: Edit address — participants table, text field
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        const newAddress = 'Náměstí Míru 5, Praha 2';
        AppLogger.l.i('[ParticipantEdit] Changing address to: $newAddress');
        await participantEditor.enterAdresa(newAddress);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        const newPhone = '+420777888999';
        AppLogger.l.i('[ParticipantEdit] Changing phone to: $newPhone');
        await participantEditor.enterTelefonRodice(newPhone);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        const note = 'Přišel s robotem. Sledovat interakce.';
        AppLogger.l.i('[ParticipantEdit] Adding note: $note');
        await participantEditor.enterPoznamka(note);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        // Karel starts with both true — toggle both to false.
        AppLogger.l.i('[ParticipantEdit] Toggling bezinfekcnost → false');
        await participantEditor.setBezinfekcnost(false);
        AppLogger.l.i('[ParticipantEdit] Toggling zpusobilost → false');
        await participantEditor.setZpusobilost(false);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        const newMed = TestMedication(
          nazev: 'Paralen 500mg',
          davkovani: '1 tableta',
          kdy: 'Při bolesti hlavy',
        );
        AppLogger.l.i('[ParticipantEdit] Adding medication: ${newMed.nazev}');
        await participantEditor.addMedication(newMed);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        final newRestriction = TestRestriction.omezeni(
          'Nesmí nosit těžká břemena (záda)',
        );
        AppLogger.l.i(
            '[ParticipantEdit] Adding restriction: ${newRestriction.popis}');
        await participantEditor.addRestriction(newRestriction);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        final newAllergy = TestRestriction.alergie(
          'Alergie na penicilin (oznámit lékaři)',
        );
        AppLogger.l.i('[ParticipantEdit] Adding allergy: ${newAllergy.popis}');
        await participantEditor.addRestriction(newAllergy);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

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
    testWidgetsWithDiagnostics(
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
          eventId: seededEventId,
        );

        // Karel starts on VZP. Change to OZP (seeded by JurskyParkSeeder).
        const newInsurance = 'OZP';
        AppLogger.l
            .i('[ParticipantEdit] Changing insurance to: $newInsurance');
        await participantEditor.enterZdravotniPojistovna(newInsurance);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ParticipantEdit] Verifying insurance FK in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          pojistovna: newInsurance,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test H: Edit parent email — optional field
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
      'Edit parent email — persisted to participants.parentEmail',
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
          eventId: seededEventId,
        );

        const newEmail = 'parent@example.com';
        AppLogger.l.i('[ParticipantEdit] Changing parent email to: $newEmail');
        await participantEditor.enterEmailRodice(newEmail);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ParticipantEdit] Verifying email persisted in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          emailRodice: newEmail,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test I: Edit parent name — optional field
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
      'Edit parent name — persisted to participants.parentName',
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
          eventId: seededEventId,
        );

        const newParentName = 'Pavel Čapek';
        AppLogger.l
            .i('[ParticipantEdit] Changing parent name to: $newParentName');
        await participantEditor.enterJmenoRodice(newParentName);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ParticipantEdit] Verifying parent name persisted in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          jmenoRodice: newParentName,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test J: Edit birthdate — tests date picker interaction
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
      'Edit birthdate — persisted via CustomDatePicker',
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
          eventId: seededEventId,
        );

        final newDate = DateTime(2010, 3, 15);
        AppLogger.l.i('[ParticipantEdit] Changing birthdate to: $newDate');
        await participantEditor.enterDatumNarozeni(newDate);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ParticipantEdit] Verifying birthdate persisted in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          datumNarozeni: newDate,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test K: Edit gender (pohlavi) — tests enum/number field
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
      'Edit gender — persisted to participants.gender',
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
          eventId: seededEventId,
        );

        // Karel is male (1), change to female (2)
        AppLogger.l.i('[ParticipantEdit] Changing gender to female');
        await participantEditor.enterPohlavi(2, useFullWord: true);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ParticipantEdit] Verifying gender persisted in DB');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          pohlavi: 2,
        );
      },
      timeout: const Timeout(Duration(seconds: 60)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test L: DEEP MULTI-STEP — Accumulated field edits with continuous
    //         verification. Tests that previous edits survive new edits.
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
      'DEEP: Multi-step accumulated edits — verify no field overwrite',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        // STEP 1: Verify initial state (from seeded data)
        AppLogger.l.i('[DeepEdit] STEP 1: Verifying initial seeded state');
        await _navigateToKarelEdit(
          dashboard: dashboard,
          eventDetail: eventDetail,
          participantDetail: participantDetail,
          eventId: seededEventId,
        );

        // Verify Karel was created with initial data
        await participantDetail.verifyPageShown();
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
        );

        // STEP 2: Edit FIRST set of fields (address, phone, note)
        AppLogger.l.i(
            '[DeepEdit] STEP 2: Editing address, phone, note (first batch)');
        await participantDetail.tapEdit();
        const firstAddress = 'Praha 2, Řeznická 1';
        const firstPhone = '555111111';
        const firstNote = 'First edit - participant notes';
        await participantEditor.enterAdresa(firstAddress);
        await participantEditor.enterTelefonRodice(firstPhone);
        await participantEditor.enterPoznamka(firstNote);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[DeepEdit] STEP 2: Verifying 3 fields persisted');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          adresa: firstAddress,
          telefonRodice: firstPhone,
          poznamka: firstNote,
        );

        // STEP 3: Edit DIFFERENT set of fields (email, parent name)
        // Verify that FIRST set is NOT wiped
        AppLogger.l.i('[DeepEdit] STEP 3: Editing email, parent name (second batch)');
        await participantDetail.tapEdit();
        const secondEmail = 'karel.rodic@example.com';
        const secondParentName = 'Karel Senior';
        await participantEditor.enterEmailRodice(secondEmail);
        await participantEditor.enterJmenoRodice(secondParentName);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i(
            '[DeepEdit] STEP 3: Verifying all 5 fields (3 old + 2 new)');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          // From step 2 (should NOT be wiped)
          adresa: firstAddress,
          telefonRodice: firstPhone,
          poznamka: firstNote,
          // New from step 3
          emailRodice: secondEmail,
          jmenoRodice: secondParentName,
        );

        // STEP 4: Edit OVERLAPPING field (address) + add medication
        // Verify all 5 + medication, address changed
        AppLogger.l.i('[DeepEdit] STEP 4: Editing address, adding medication');
        await participantDetail.tapEdit();
        const thirdAddress = 'Staroměstské náměstí 26/1';
        await participantEditor.enterAdresa(thirdAddress);
        final med = TestMedication(
          nazev: 'Paracetamol 500mg',
          davkovani: '1 tbl',
          kdy: 'Při horečce',
        );
        await participantEditor.addMedication(med);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i(
            '[DeepEdit] STEP 4: Verifying 5 fields (address changed) + medication');
        final participantId =
            await dbHelpers.getParticipantId(karel.jmeno, karel.prijmeni);
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          // Address changed, others from step 3
          adresa: thirdAddress,
          telefonRodice: firstPhone,
          poznamka: firstNote,
          emailRodice: secondEmail,
          jmenoRodice: secondParentName,
        );
        await dbHelpers.verifyMedications(
          participantId: participantId,
          expectedMedications: [med],
          participantName: '${karel.jmeno} ${karel.prijmeni}',
        );

        // STEP 5: Edit one more field (bezinfekcnost)
        // Verify medication + all 5 osoba fields still intact
        AppLogger.l.i('[DeepEdit] STEP 5: Toggling bezinfekcnost');
        await participantDetail.tapEdit();
        await participantEditor.setBezinfekcnost(false);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[DeepEdit] STEP 5: Verifying all 6 osoba fields + medication');
        await dbHelpers.verifyParticipantExists(
          jmeno: karel.jmeno,
          prijmeni: karel.prijmeni,
          adresa: thirdAddress,
          telefonRodice: firstPhone,
          poznamka: firstNote,
          emailRodice: secondEmail,
          jmenoRodice: secondParentName,
          bezinfekcnost: false,
        );
        await dbHelpers.verifyMedications(
          participantId: participantId,
          expectedMedications: [med],
          participantName: '${karel.jmeno} ${karel.prijmeni}',
        );

        AppLogger.l.i('[DeepEdit] ✓ Multi-step test passed — no field overwrite');
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );

    // ─────────────────────────────────────────────────────────────────────
    // Test M: DEEP CONTACT INFO — Parent contact fields accumulation
    //         Ensures all 4 parent contact fields can coexist
    // ─────────────────────────────────────────────────────────────────────
    testWidgetsWithDiagnostics(
      'DEEP: Parent contact fields accumulation — all 4 can coexist',
      (tester) async {
        final dashboard = EventListRobot(tester);
        final eventDetail = EventDetailRobot(tester);
        final participantDetail = ParticipantDetailRobot(tester);
        final participantEditor = ParticipantEditorRobot(tester);
        final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

        // Use index 1 (Božena Německá) for this test (different from Karel in Test L)
        AppLogger.l.i('[ContactDeep] Launching app');
        app.main();
        await dashboard.pumpAndSettle();

        AppLogger.l.i('[ContactDeep] Opening event');
        final eventFound = await dashboard.waitForText(
          jurskyParkEvent.title,
          timeout: const Duration(seconds: 10),
        );
        expect(eventFound, isTrue);
        await dashboard.selectEvent(seededEventId);

        AppLogger.l.i('[ContactDeep] Opening Božena detail (index 1)');
        await eventDetail.verifyPageShown();
        await eventDetail.tapParticipantDetailButtonByIndex(1);
        await participantDetail.tapEdit();

        const bozenafamily = ('Božena', 'Německá');

        // STEP 1: Add parent name only
        AppLogger.l.i('[ContactDeep] STEP 1: Adding parent name');
        const parentName = 'Matilda Německá';
        await participantEditor.enterJmenoRodice(parentName);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ContactDeep] STEP 1: Verifying parent name');
        await dbHelpers.verifyParticipantExists(
          jmeno: bozenafamily.$1,
          prijmeni: bozenafamily.$2,
          jmenoRodice: parentName,
        );

        // STEP 2: Add email + phone (keep parent name)
        AppLogger.l.i('[ContactDeep] STEP 2: Adding email, phone');
        await participantDetail.tapEdit();
        const parentEmail = 'matilda@example.com';
        const parentPhone = '733444555';
        await participantEditor.enterEmailRodice(parentEmail);
        await participantEditor.enterTelefonRodice(parentPhone);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ContactDeep] STEP 2: Verifying parent name + email + phone');
        await dbHelpers.verifyParticipantExists(
          jmeno: bozenafamily.$1,
          prijmeni: bozenafamily.$2,
          jmenoRodice: parentName,
          emailRodice: parentEmail,
          telefonRodice: parentPhone,
        );

        // STEP 3: Add address + modify email (all 4 contact fields)
        AppLogger.l.i('[ContactDeep] STEP 3: Adding address, modifying email');
        await participantDetail.tapEdit();
        const parentAddress = 'Malá Strana 10, Praha 1';
        const newParentEmail = 'matilda.nemecka@example.com';
        await participantEditor.enterAdresa(parentAddress);
        await participantEditor.enterEmailRodice(newParentEmail);
        await participantEditor.tapSubmit(
          onSuccess: () => participantDetail.verifyPageShown(),
        );

        AppLogger.l.i('[ContactDeep] STEP 3: Verifying all 4 contact fields');
        await dbHelpers.verifyParticipantExists(
          jmeno: bozenafamily.$1,
          prijmeni: bozenafamily.$2,
          jmenoRodice: parentName,
          emailRodice: newParentEmail, // Updated
          telefonRodice: parentPhone, // Preserved
          adresa: parentAddress, // New
        );

        AppLogger.l
            .i('[ContactDeep] ✓ All 4 parent contact fields coexist correctly');
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  });
}
