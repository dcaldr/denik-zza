import 'package:flutter_test/flutter_test.dart';
import 'package:file_picker/file_picker.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/services/system/system_interface.dart';

import '../../infrastructure/diagnostics/test_bootstrap.dart';
import '../../infrastructure/helpers/fake_file_picker.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/builders/test_data_builder.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';

/// Layer 3 (Focused Workflow): Zpusobilost document upload
///
/// Tests single-action document upload/removal in intake form.
/// Uses real file-based database via ModeCoordinator.
/// Scope: ~20-60s per test (single action, no multi-step UI).
/// 
/// Fixture files: integration_test/infrastructure/data/fixtures/
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final fixtures = FixturePath();
  late int seededEventId;
  int testCaseCounter = 0;

  group('Focused - Document Upload (Zpusobilost)', () {
    late FakeFilePicker fakeFilePicker;

    Future<void> openSeededIntake({
      required WidgetTester tester,
      required EventListRobot eventList,
      required EventDetailRobot eventDetail,
      required IntakeRobot intake,
    }) async {
      await eventList.selectEvent(seededEventId);
      await tester.pumpAndSettle();

      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();

      await intake.verifyPageShown();
      await intake.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();
    }

    setUp(() async {
      // Generate unique testName for each test case to ensure fresh DB file
      testCaseCounter++;
      final uniqueTestName = 'intake_zpusobilost_${testCaseCounter}_${DateTime.now().millisecondsSinceEpoch}';

      // Enable real filesystem mode for integration tests
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      
      final db =
          (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;

      // Seed test data: 1 event + 1 participant (Test Test Test)
      final setup = await TestDataBuilder.forTest(uniqueTestName)
          .withEvent('Test Event')
          .withParticipant('Test', 'Test Test', pojistovna: 'VZP')
          .seed(db);

      seededEventId = setup.eventId;

      // Ensure connector updated to seeded event
      final connector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
      await connector.updateCurrentEvent(seededEventId);

      // Inject fake file picker (prevents native dialog)
      fakeFilePicker = FakeFilePicker();
      SystemInterface.registerWith(fakeFilePicker);
    });

    tearDown(() async {
      await DatabaseWrapper.dispose();
    });

    testWidgetsWithDiagnostics('Upload PDF document', (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for PDF upload test');
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      final eventDetail = EventDetailRobot(tester);

      final intake = IntakeRobot(tester);
      await eventList.verifyPageShown();
      await openSeededIntake(
        tester: tester,
        eventList: eventList,
        eventDetail: eventDetail,
        intake: intake,
      );

      // Set up fake file picker to return PDF
      final pdfPath = fixtures.pdf1;
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: '1.pdf',
            size: 0,
            path: pdfPath,
          ),
        ]),
      );

      // Upload document and wait for completion (waits internally)
      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
    });

    testWidgetsWithDiagnostics('Upload PDF, save, reopen, and verify persistence',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for reopen/persistence test');
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      final eventDetail = EventDetailRobot(tester);
      final intake = IntakeRobot(tester);
      final db = DatabaseWrapper.getDatabase();
      final dbHelpers = DbVerificationHelpers(db);

      await eventList.verifyPageShown();
      await openSeededIntake(
        tester: tester,
        eventList: eventList,
        eventDetail: eventDetail,
        intake: intake,
      );

      final pdfPath = fixtures.pdf1;
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: '1.pdf',
            size: 0,
            path: pdfPath,
          ),
        ]),
      );

      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
      await intake.tapSaveAndArrived();

      await dbHelpers.waitForArrivalStatusPersisted(
        jmeno: 'Test',
        prijmeni: 'Test Test',
        expectedArrived: true,
      );
      final participantId = await dbHelpers.getParticipantId('Test', 'Test Test');
      final saved = await db.getOsobaById(participantId);
      expect(saved.potvrzeniPath, isNotNull,
          reason: 'Document path should be written to DB after save');
      expect(saved.potvrzeniPath!.isNotEmpty, isTrue,
          reason: 'Document path should not be empty after save');

      final handled = await tester.binding.handlePopRoute();
      expect(handled, isTrue,
          reason: 'Intake should pop back to EventDetail after save');
      await tester.pumpAndSettle();
      await eventDetail.verifyPageShown();

      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();
      await intake.verifyPageShown();

      await intake.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();
      await intake.verifyDocumentUploaded();

      final reopened = await db.getOsobaById(participantId);
      expect(reopened.potvrzeniPath, equals(saved.potvrzeniPath),
          reason: 'Reopened participant should keep the same document path');
    });

    testWidgetsWithDiagnostics('Upload JPG document', (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for JPG upload test');
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      await eventList.verifyPageShown();
      await eventList.selectEvent(seededEventId);
      await tester.pumpAndSettle();

      final eventDetail = EventDetailRobot(tester);
      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();

      final intake = IntakeRobot(tester);
      await intake.verifyPageShown();
      await intake.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();

      // Set up fake file picker to return JPG
      final jpgPath = fixtures.imageJpg1;
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: 'IMG_20140826_115125.jpg',
            size: 0,
            path: jpgPath,
          ),
        ]),
      );

      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
    });

    testWidgetsWithDiagnostics('Remove uploaded document', (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for removal test');
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      await eventList.verifyPageShown();
      await eventList.selectEvent(seededEventId);
      await tester.pumpAndSettle();

      final eventDetail = EventDetailRobot(tester);
      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();

      final intake = IntakeRobot(tester);
      await intake.verifyPageShown();
      await intake.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();

      // First: upload a document
      final pdfPath = fixtures.pdf1;
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: '1.pdf',
            size: 0,
            path: pdfPath,
          ),
        ]),
      );
      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();

      // Then: remove it
      await intake.tapRemoveDocument();
      await intake.verifyDocumentRemoved();
    });

    testWidgetsWithDiagnostics('Upload PNG document', (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for PNG upload test');
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      await eventList.verifyPageShown();
      await eventList.selectEvent(seededEventId);
      await tester.pumpAndSettle();

      final eventDetail = EventDetailRobot(tester);
      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();

      final intake = IntakeRobot(tester);
      await intake.verifyPageShown();
      await intake.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();

      // Set up fake file picker to return PNG
      final pngPath = fixtures.imagePng1;
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: 'Projekt - Drawing 12107600539814452944.png',
            size: 0,
            path: pngPath,
          ),
        ]),
      );

      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
    });
  });
}

/// Helper to reference fixture file paths
class FixturePath {
  static const String _fixtureDir =
      'integration_test/infrastructure/data/fixtures';

  // PDFs
  String get pdf1 => '$_fixtureDir/1.pdf';
  String get pdf2 => '$_fixtureDir/2.pdf';
  String get pdf2stranky => '$_fixtureDir/2stranky.pdf';

  // JPGs
  String get imageJpg1 => '$_fixtureDir/IMG_20140826_115125.jpg';
  String get imageJpg2 => '$_fixtureDir/IMG_20240211_073340886_HDR.jpg';
  String get imageJpg3 => '$_fixtureDir/IMG_20241204_173522148.jpg';

  // PNG
  String get imagePng1 =>
      '$_fixtureDir/Projekt - Drawing 12107600539814452944.png';

  // WebP
  String get imageWebp => '$_fixtureDir/IMG_20260509_172808_066.webp';
}
