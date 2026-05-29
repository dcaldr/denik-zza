import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:drift/drift.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/mode_coordinator.dart';
import '../../infrastructure/data/datasets/jursky_park_data.dart' show jurskyParkParticipants;
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/helpers/bounded_settle.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Bozena autocomplete small repro - no duplicate restrictions',
      (WidgetTester tester) async {
    // Setup: use an inspectable in-memory DB for this run (no prior dispose needed)
    final unique = 'bozena_repro_${DateTime.now().millisecondsSinceEpoch}';
    await ModeCoordinator.setIntegrationTestMode(testName: unique);

    // Create and inject a fresh in-memory AppDatabase
    final db = AppDatabase.testInMemory();
    DatabaseWrapper.useTestDriftDatabase(db);

    // Create event and two participants (Jan Hus and Bozena)
    final eventId = await db.addZzaAction(ZzaActionsCompanion(
      actionTitle: const Value('Repro Event'),
      actionDescription: const Value('Small repro for autocomplete'),
      dateFrom: Value(DateTime.now()),
      dateTo: Value(DateTime.now().add(Duration(days: 1))),
    ));

    await db.updateCache(CacheCompanion(
      id: const Value(1),
      currentActionID: Value(eventId),
      pinnedActionID: const Value(null),
    ));

    // Insert Jan Hus (index 2) and Bozena (index 1) from the dataset
    final jan = jurskyParkParticipants[2];
    final boz = jurskyParkParticipants[1];

    final janId = await db.addParticipant(jan.toCompanion(eventId, null));
    final bozId = await db.addParticipant(boz.toCompanion(eventId, null));

    // Add an explicit restriction for Jan so we have prior state
    await db.addAllergiesLimitations(AllergiesLimitationsCompanion.insert(
      participantFK: janId,
      description: 'SPF required',
      type: 1,
    ));

    // Ensure Bozena has exactly one pre-existing omezeni as per dataset
    await db.addAllergiesLimitations(AllergiesLimitationsCompanion.insert(
      participantFK: bozId,
      description: 'Včelí štípnutí (test repro)',
      type: 2,
    ));

    // Launch app
    app.main();
    await boundedSettle(tester);

    // Navigate to Intake
    final dashboard = EventListRobot(tester);
    await dashboard.verifyPageShown();
    await dashboard.tapEvent('Repro Event');
    await boundedSettle(tester);
    await dashboard.navigateToIntakeForm();
    final intake = IntakeRobot(tester);
    await intake.waitForKey('IntakeForm_personSearch_input');

    // Autocomplete flow: type 'Bože', wait for suggestion, select it
    await tester.tap(intake.personSearchInput);
    await tester.enterText(intake.personSearchInput, 'Bože');
    await boundedSettle(tester);

    // Wait until suggestion with full name appears in the UI
    final fullName = '${boz.jmeno} ${boz.prijmeni}';
    final suggestionFound = await intake.waitForText(fullName, timeout: const Duration(seconds: 3));
    expect(suggestionFound, isTrue, reason: 'Autocomplete suggestion should appear');

    // Tap the suggestion and settle
    await tester.tap(find.text(fullName).last);
    await boundedSettle(tester);

    // Modify note and save (mimic the scenario)
    await intake.modifyNote('Poznámka intake: Dorazil včas');
    await intake.tapSaveAndArrived();
    await boundedSettle(tester);

    // Verify DB: Bozena should have exactly 1 omezeni (the original), not 2
    final bozAll = await db.getAllergiesLimitationsByParticipantID(bozId);
    expect(bozAll.length, equals(1), reason: 'Božena must have exactly 1 restriction (no duplicate)');
  });
}
