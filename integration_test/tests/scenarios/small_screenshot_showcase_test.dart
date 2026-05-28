import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:file_picker/file_picker.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/services/system/system_interface.dart';

import '../../infrastructure/helpers/fake_file_picker.dart';
import '../../infrastructure/builders/test_data_builder.dart';
import '../../infrastructure/helpers/screenshot_capture_helper.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/robots/participant_editor_robot.dart';
import '../../infrastructure/data/models/test_restriction.dart';
import '../../infrastructure/data/models/test_medication.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Small-Scale Screenshot Showcase Generator', () {
    late FakeFilePicker fakeFilePicker;
    late int seededEventId;

    setUp(() async {
      await DatabaseWrapper.dispose(); // Systemic safety: clear any stale database connection cache
      final uniqueTestName = 'screenshot_showcase_${DateTime.now().millisecondsSinceEpoch}';
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      
      final db = (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;

      // Seed 1 event and 1 baseline participant for autocomplete matching
      final setup = await TestDataBuilder.forTest(uniqueTestName)
          .withEvent('Showcase Camp 2026')
          .withParticipant('Božena', 'Němcová', pojistovna: 'VZP', zpusobilost: false)
          .seed(db);

      seededEventId = setup.eventId;

      final connector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
      await connector.updateCurrentEvent(seededEventId);

      fakeFilePicker = FakeFilePicker();
      SystemInterface.registerWith(fakeFilePicker);
    });

    tearDown(() async {
      // Prevents "Expected 3, Has 1" test pollution by clearing cache and connection locks
      await DatabaseWrapper.dispose();
    });

    testWidgets('Capture clean empty and rich showcase states', (tester) async {
      // 1. Launch App (Event List)
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      final eventDetail = EventDetailRobot(tester);
      final intake = IntakeRobot(tester);
      final participantEditor = ParticipantEditorRobot(tester);

      // --- SCREEN 1: EVENT LIST (Empty/Clean State) ---
      await eventList.verifyPageShown();
      await captureShowcasePng('01_event_list_empty', 'EventListScreen', tester);

      // Navigate into the seeded Event Detail screen
      await eventList.selectEvent(seededEventId);
      await tester.pumpAndSettle();

      // --- SCREEN 2: EVENT DETAIL (Dashboard State) ---
      await eventDetail.verifyPageShown();
      await captureShowcasePng('02_event_detail_dashboard', 'EventDetailScreen', tester);

      // Navigate to Intake Form
      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();

      // --- SCREEN 3: INTAKE SCREEN (Empty State) ---
      await intake.verifyPageShown();
      await captureShowcasePng('03_intake_form_empty', 'NewIntakeFormImprovedScreen', tester);

      // --- SCREEN 4: INTAKE AUTOCOMPLETE (Mid-Input State) ---
      // Focus field and input search text to show dropdown
      await tester.tap(intake.personSearchInput);
      await tester.enterText(intake.personSearchInput, 'Bož');

      // Wait for suggestion list to populate and show dropdown
      final suggestionVisible = await intake.waitForText(
        'Božena Němcová',
        timeout: const Duration(seconds: 3),
        pollInterval: const Duration(milliseconds: 50),
      );
      expect(
        suggestionVisible,
        isTrue,
        reason: 'Autocomplete suggestion should appear before screenshot capture',
      );
      await captureShowcasePng('04_intake_autocomplete_mid_input', 'NewIntakeFormImprovedScreen', tester);

      // Complete selection
      await tester.tap(find.text('Božena Němcová').last);
      await tester.pumpAndSettle();

      // --- SCREEN 5: INTAKE FORM (Filled Showcase State) ---
      // Enter medical records & upload confirmation PDF
      await participantEditor.addMedication(
        const TestMedication(nazev: 'Paralen', davkovani: '1 tableta', kdy: 'Při horečce'),
      );
      await participantEditor.addRestriction(
        TestRestriction.omezeni('Alergie na včelí bodnutí'),
      );

      // Mock PDF upload
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: 'potvrzeni_nemcova.pdf',
            size: 1024,
            path: 'integration_test/infrastructure/data/fixtures/1.pdf',
          ),
        ]),
      );
      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();

      // Enter a custom note
      await intake.modifyNote('Dorazila v doprovodu rodičů. Všechny dokumenty kompletní.');

      // Capture filled showcase state just before saving
      await captureShowcasePng('05_intake_form_filled_showcase', 'NewIntakeFormImprovedScreen', tester);

      // Clean save to complete test run safely
      await intake.tapSaveAndArrived();
      await tester.pumpAndSettle();
    });
  });
}
