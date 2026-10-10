import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import '../../infrastructure/helpers/db_access.dart';
import 'package:denik_zza/services/system/system_interface.dart';

import '../../infrastructure/helpers/fake_file_picker.dart';
import '../../infrastructure/builders/test_data_builder.dart';
import '../../infrastructure/helpers/screenshot_capture_helper.dart';
import '../../infrastructure/helpers/bounded_settle.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/robots/app_drawer_robot.dart';
import '../../infrastructure/robots/intake_robot.dart';
import '../../infrastructure/robots/new_record_robot.dart';
import '../../infrastructure/robots/participant_editor_robot.dart';
import '../../infrastructure/data/models/test_restriction.dart';
import '../../infrastructure/data/models/test_medication.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('README Screenshots Generator', () {
    late FakeFilePicker fakeFilePicker;
    late int seededEventId;

    setUp(() async {
      final uniqueTestName = 'readme_showcase_${DateTime.now().millisecondsSinceEpoch}';
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);

      final db = getAppDatabase();

      // Seed event and participants from Jurský Park
      final setup = await TestDataBuilder.forTest(uniqueTestName)
          .withEvent('Tábor Jurský park 2026')
          .withParticipant(
            'Karel',
            'Čapek',
            rc: '090109/0804',
            datumNarozeni: DateTime(2009, 1, 9),
            pojistovna: 'VZP',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .withParticipant(
            'Božena',
            'Němcová',
            rc: '105515/9634',
            datumNarozeni: DateTime(2010, 5, 15),
            pojistovna: 'OZP',
            zpusobilost: false,
            bezinfekcnost: true,
          )
          .withParticipant(
            'Jára',
            'Cimrman',
            rc: '090214/1234',
            datumNarozeni: DateTime(2009, 2, 14),
            pojistovna: 'VZP',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .withParticipant(
            'Franz',
            'Kafka',
            rc: '110703/5678',
            datumNarozeni: DateTime(2011, 7, 3),
            pojistovna: 'ČPZP',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .withAllergy('Alergie na včelí bodnutí')
          .withMedication('Dithiaden', '1 tableta', 'Při bodnutí hmyzem')
          .withParticipant(
            'Emil',
            'Zátopek',
            rc: '120919/9012',
            datumNarozeni: DateTime(2012, 9, 19),
            pojistovna: 'VoZP',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .seed(db);

      seededEventId = setup.eventId;

      final connector = getDriftConnector();
      await connector.updateCurrentEvent(seededEventId);

      fakeFilePicker = FakeFilePicker();
      SystemInterface.registerWith(fakeFilePicker);
    });

    Future<void> copyToDocs(String filename) async {
      var source = File('test_outputs/screenshots/${Platform.operatingSystem}/readme/$filename.png');
      if (!await source.exists()) {
        source = File('test_outputs/screenshots/readme/$filename.png');
      }
      final target = File('docs/images/$filename.png');
      if (await source.exists()) {
        await target.parent.create(recursive: true);
        await source.copy(target.path);
      }
    }

    testWidgets('Capture clean showcase screenshots for README', (tester) async {
      app.main();
      await boundedSettle(tester);

      final eventList = EventListRobot(tester);
      final eventDetail = EventDetailRobot(tester);
      final drawer = AppDrawerRobot(tester);
      final intake = IntakeRobot(tester);
      final participantEditor = ParticipantEditorRobot(tester);
      final newRecord = NewRecordRobot(tester);

      // --- SCREEN 1: PREHLED AKCE (Event detail with participants) ---
      await eventList.verifyPageShown();
      await eventList.selectEvent(seededEventId);
      await boundedSettle(tester);

      await eventDetail.verifyPageShown();
      await captureShowcasePng('readme', '03_prehled_akce', 'EventDetailScreen', tester);
      await copyToDocs('03_prehled_akce');

      // --- SCREEN 2: PRIJIMACI FORMULAR (Intake form with live preview) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_intake_form');
      await boundedSettle(tester);

      await intake.verifyPageShown();
      await tester.tap(intake.personSearchInput);
      await tester.enterText(intake.personSearchInput, 'Bož');
      await intake.waitForText('Božena Němcová', timeout: const Duration(seconds: 3));
      await tester.tap(find.text('Božena Němcová').last);
      await boundedSettle(tester);

      await participantEditor.addMedication(
        const TestMedication(nazev: 'Paralen', davkovani: '1 tableta', kdy: 'Při horečce'),
      );
      await participantEditor.addRestriction(
        TestRestriction.omezeni('Alergie na včelí bodnutí'),
      );

      fakeFilePicker.setMockResult(
        FakePlatformFile(
          name: 'posudek_o_zpusobilosti.pdf',
          size: File('integration_test/infrastructure/data/fixtures/posudek_lekare.pdf').lengthSync(),
          path: 'integration_test/infrastructure/data/fixtures/posudek_lekare.pdf',
        ),
      );
      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
      await intake.modifyNote('Dorazila v doprovodu rodičů, odevzdán originál posudku.');
      await boundedSettle(tester);

      await captureShowcasePng('readme', '02_prijimaci_formular', 'NewIntakeFormImprovedScreen', tester);
      await copyToDocs('02_prijimaci_formular');

      // --- SCREEN 3: NOVY ZAZNAM (Hero incident logging) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_new_record');
      await boundedSettle(tester);

      await newRecord.selectParticipant('Karel Čapek');
      await newRecord.enterTitle('Klíště v levé podkolenní jamce');
      await newRecord.enterDescription(
        'Při odpoledním programu v lese nalezeno přisáté klíště v levé podkolenní jamce. Místo vydezinfikováno, klíště vytaženo celé speciálními kleštičkami, následně znovu ošetřeno dezinfekcí (Betadine).',
      );
      await newRecord.enterText(newRecord.temperatureInput, '36.6');
      await boundedSettle(tester);

      await captureShowcasePng('readme', '01_hero_novy_zaznam', 'NewRecordPageScreen', tester);
      await copyToDocs('01_hero_novy_zaznam');

      // --- SCREEN 3b: ALERGICKA BRZDA (Allergy warning showcase) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_new_record');
      await boundedSettle(tester);

      await newRecord.selectParticipant('Franz Kafka');
      await newRecord.enterTitle('Vosí bodnutí do pravého předloktí');
      await newRecord.enterDescription(
        'Při odpolední hře v lese bodnut vosou do pravého předloktí. Zkontrolováno, že v ráně nezůstalo žihadlo. Aplikován chladivý obklad a Fenistil gel. Vzhledem k evidované alergii na bodnutí hmyzem podán Dithiaden a účastník ponechán v klidu na ošetřovně pod zvýšeným dohledem.',
      );
      await newRecord.enterText(newRecord.temperatureInput, '36.7');
      await boundedSettle(tester);

      await captureShowcasePng('readme', '05_alergicka_brzda', 'NewRecordPageScreen', tester);
      await copyToDocs('05_alergicka_brzda');

      // --- SCREEN 4: TISK CENTRUM (Print Center hub) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_print_center');
      await boundedSettle(tester);

      await captureShowcasePng('readme', '04_tisk_centrum', 'PrintCenterScreen', tester);
      await copyToDocs('04_tisk_centrum');
    });
  });
}
