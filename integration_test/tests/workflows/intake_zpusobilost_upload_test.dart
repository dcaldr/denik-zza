import 'dart:io' show File;
import 'package:flutter/material.dart' show Key, Checkbox;
import 'package:flutter_test/flutter_test.dart';
import 'package:file_picker/file_picker.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/services/system/system_interface.dart';

import '../../infrastructure/diagnostics/test_bootstrap.dart';
import '../../infrastructure/helpers/fake_file_picker.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/robots/new_record_robot.dart';
import '../../infrastructure/builders/test_data_builder.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';
import '../../infrastructure/helpers/bounded_settle.dart';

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
  late int seededParticipantId;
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
      await boundedSettle(tester);

      await eventDetail.tapIntakeFormFromDrawer();
      await boundedSettle(tester);

      await intake.verifyPageShown();
      await intake.selectParticipant('Test Test Test');
      await boundedSettle(tester);
    }

    setUp(() async {
      // Generate unique testName for each test case to ensure fresh DB file
      testCaseCounter++;
      final uniqueTestName = 'intake_zpusobilost_${testCaseCounter}_${DateTime.now().millisecondsSinceEpoch}';

      // Enable real filesystem mode for integration tests
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      
      final db =
          (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;

      // Seed test data: 1 event + 1 participant (Test Test Test) with zpusobilost: false
      final setup = await TestDataBuilder.forTest(uniqueTestName)
          .withEvent('Test Event')
          .withParticipant('Test', 'Test Test', pojistovna: 'VZP', zpusobilost: false)
          .seed(db);

      seededEventId = setup.eventId;
      seededParticipantId = setup.participantIds['Test Test Test']!;

      // Create a temporary unsupported file for testing
      final unsupportedFile = File('test_unsupported.txt');
      if (!unsupportedFile.existsSync()) {
        unsupportedFile.writeAsStringSync('dummy text content');
      }

      // Ensure connector updated to seeded event
      final connector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
      await connector.updateCurrentEvent(seededEventId);

      // Inject fake file picker (prevents native dialog)
      fakeFilePicker = FakeFilePicker();
      SystemInterface.registerWith(fakeFilePicker);
    });

    tearDown(() async {
      final unsupportedFile = File('test_unsupported.txt');
      if (unsupportedFile.existsSync()) {
        try {
          unsupportedFile.deleteSync();
        } catch (_) {}
      }
      // Per-test DatabaseWrapper.dispose() removed — global cleanup in flutter_test_config.dart
    });

    testWidgetsWithDiagnostics('Upload PDF document', (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for PDF upload test');
      app.main();
      await boundedSettle(tester);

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
      await boundedSettle(tester);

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
      await boundedSettle(tester);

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
      await boundedSettle(tester);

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
      await boundedSettle(tester);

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

    testWidgetsWithDiagnostics('Upload WebP image and verify it is rendered',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for WebP upload test');
      app.main();
      await boundedSettle(tester);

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

      // Set up fake file picker to return WebP
      final webpPath = fixtures.imageWebp;
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: 'IMG_20260509_172808_066.webp',
            size: 0,
            path: webpPath,
          ),
        ]),
      );

      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
    });

    testWidgetsWithDiagnostics(
        'Upload file and verify "Má způsobilost" checkbox automatically toggles on',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for auto-toggle checkbox test');
      app.main();
      await boundedSettle(tester);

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

      // Verify checkbox starts as false
      final checkboxFinder = find.byKey(
          const Key('ParticipantRegistrationForm_zpusobilost_checkbox'));
      expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);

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

      // Upload file
      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();

      // Verify checkbox automatically toggles to true
      expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue);

      // Verify manual override still works (can be unchecked)
      await tester.ensureVisible(checkboxFinder);
      await tester.tap(checkboxFinder);
      await boundedSettle(tester);
      expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);
    });

    testWidgetsWithDiagnostics(
        'Toggle "Má způsobilost" checkbox on/off and verify persistence',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for checkbox manual persistence test');
      app.main();
      await boundedSettle(tester);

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

      final checkboxFinder = find.byKey(
          const Key('ParticipantRegistrationForm_zpusobilost_checkbox'));
      
      // Toggle to true
      await tester.ensureVisible(checkboxFinder);
      await tester.tap(checkboxFinder);
      await boundedSettle(tester);
      expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue);

      await intake.tapSaveAndArrived();
      await dbHelpers.waitForArrivalStatusPersisted(
        jmeno: 'Test',
        prijmeni: 'Test Test',
        expectedArrived: true,
      );

      final participantId = await dbHelpers.getParticipantId('Test', 'Test Test');
      var saved = await db.getOsobaById(participantId);
      expect(saved.zpusobilost, isTrue);

      // Reopen
      final handled = await tester.binding.handlePopRoute();
      expect(handled, isTrue);
      await tester.pumpAndSettle();

      await eventDetail.tapIntakeFormFromDrawer();
      await tester.pumpAndSettle();
      await intake.verifyPageShown();

      await intake.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();

      // Verify UI checkbox is true
      expect(tester.widget<Checkbox>(checkboxFinder).value, isTrue);

      // Toggle to false
      await tester.ensureVisible(checkboxFinder);
      await tester.tap(checkboxFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(checkboxFinder).value, isFalse);

      await intake.tapSaveAndArrived();
      await tester.pumpAndSettle();

      // Verify DB persists false
      saved = await db.getOsobaById(participantId);
      expect(saved.zpusobilost, isFalse);
    });

    testWidgetsWithDiagnostics(
        'Verify zpusobilost button on NewRecordPage and view full-screen document',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for NewRecordPage document viewer test');
      app.main();
      await tester.pumpAndSettle();

      final eventList = EventListRobot(tester);
      final newRecord = NewRecordRobot(tester);

      // Preload participant with a document path
      final dbConnector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
      final db = dbConnector.appDatabase;
      final pdfPath = fixtures.pdf1;
      await (db.update(db.participants)..where((t) => t.id.equals(seededParticipantId)))
          .write(ParticipantsCompanion(eligibleConfirmationPath: Value(pdfPath)));

      await eventList.verifyPageShown();
      await eventList.selectEvent(seededEventId);
      await tester.pumpAndSettle();

      // Go to NewRecordPage
      await eventList.navigateToNewRecordPage();
      await tester.pumpAndSettle();

      await newRecord.verifyPageShown();

      // Autocomplete 'Test Test Test'
      await newRecord.selectParticipant('Test Test Test');
      await tester.pumpAndSettle();

      // Verify způsobilost button is enabled
      await newRecord.verifyZpusobilostButtonEnabled(true);

      // Tap causes full screen viewer to open wrapped in Scaffold
      await newRecord.tapZpusobilostButton();

      // Verify full-screen Scaffold AppBar title
      expect(find.byKey(const Key('FileViewerScreen_title')), findsOneWidget);

      // Pop back using handlePopRoute
      final popped = await tester.binding.handlePopRoute();
      expect(popped, isTrue);
      await tester.pumpAndSettle();

      // Back on NewRecordPage
      await newRecord.verifyPageShown();
    });

    testWidgetsWithDiagnostics('Reject unsupported format (.txt)',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for unsupported format (.txt) test');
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

      // Set up fake file picker to return a .txt file
      fakeFilePicker.setMockResult(
        FilePickerResult([
          PlatformFile(
            name: 'test_unsupported.txt',
            size: 0,
            path: 'test_unsupported.txt',
          ),
        ]),
      );

      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();

      // Verify the warning text is visible inline using its key
      expect(find.byKey(const Key('FileViewerScreen_unsupported_format_warning')), findsOneWidget);
    });

    testWidgetsWithDiagnostics('Show SnackBar on upload failure',
        (WidgetTester tester) async {
      AppLogger.l.i('[Zpusobilost] Launching app for SnackBar upload failure test');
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

      // Set up mock file picker to throw a generic Exception simulating picker/filesystem failure
      fakeFilePicker.setMockError(Exception('File picker error simulation'));

      await intake.tapUploadDocument();
      await tester.pumpAndSettle();

      // Verify SnackBar warning shows
      expect(find.text('Nepodařilo se nahrát soubor. Zkuste to znovu.'), findsOneWidget);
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
