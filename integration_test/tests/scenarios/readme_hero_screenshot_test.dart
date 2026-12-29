import 'dart:io';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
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
    late int karelId;
    late int cimrmanId;
    late int paramedicId;

    setUp(() async {
      final uniqueTestName =
          'readme_showcase_${DateTime.now().millisecondsSinceEpoch}';
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);

      final db = getAppDatabase();

      // Seed event and participants from Jurský Park
      final setup = await TestDataBuilder.forTest(uniqueTestName)
          .withEvent('Tábor Jurský park 2026')
          .withParticipant(
            'Karel',
            'Čapek',
            rc: '090109/0804',
            pohlavi: 1,
            datumNarozeni: DateTime(2009, 1, 9),
            pojistovna: 'VZP',
            adresa: 'Vinohrady 42, Praha',
            telefonRodice: '+420601234567',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .withAllergy('Alergie na pyl')
          .withMedication('Zyrtec', '1 tableta', 'Večer')
          .withParticipant(
            'Božena',
            'Němcová',
            rc: '105515/9634',
            pohlavi: 2,
            datumNarozeni: DateTime(2010, 5, 15),
            pojistovna: 'OZP',
            adresa: 'Ratibořice 1, Červený Kostelec',
            telefonRodice: '+420602345678',
            zpusobilost: false,
            bezinfekcnost: true,
          )
          .withParticipant(
            'Jára',
            'Cimrman',
            rc: '090214/1234',
            pohlavi: 1,
            datumNarozeni: DateTime(2009, 2, 14),
            pojistovna: 'VZP',
            adresa: 'Liptákov 1, Jizerské hory',
            telefonRodice: '+420603456789',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .withAllergy('Alergie na neúspěch a diletantství')
          .withMedication('Bylinkový čaj', '1 hrnek', 'Ráno')
          .withParticipant(
            'Franz',
            'Kafka',
            rc: '110703/5678',
            pohlavi: 1,
            datumNarozeni: DateTime(2011, 7, 3),
            pojistovna: 'ČPZP',
            adresa: 'Dlouhá třída 39, Praha 1',
            telefonRodice: '+420607890123',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .withAllergy('Alergie na včelí bodnutí')
          .withMedication('Dithiaden', '1 tableta', 'Při bodnutí hmyzem')
          .withParticipant(
            'Emil',
            'Zátopek',
            rc: '120919/9012',
            pohlavi: 1,
            datumNarozeni: DateTime(2012, 9, 19),
            pojistovna: 'VoZP',
            adresa: 'Sídliště 12, Kopřivnice',
            zpusobilost: true,
            bezinfekcnost: true,
          )
          .seed(db);

      seededEventId = setup.eventId;
      karelId = setup.getParticipantId('Karel Čapek')!;
      cimrmanId = setup.getParticipantId('Jára Cimrman')!;
      paramedicId = setup.paramedicId;

      // Seed history records for Karel Čapek (shown in hero New Record screen)
      final baseDate = DateTime.now().subtract(const Duration(days: 2));
      await db.addRecord(
        RecordsCompanion.insert(
          dateAndTime: baseDate.add(const Duration(hours: 9, minutes: 15)),
          title: 'Odřenina levého kolena',
          description:
              'Pád na štěrkové cestě u hřiště. Rána opláchnuta, vydezinfikována a přelepena náplastí.',
          paramedicFK: paramedicId,
          participantFK: karelId,
          wasPrinted: const Value(true),
        ),
      );
      await db.addRecord(
        RecordsCompanion.insert(
          dateAndTime: baseDate.add(const Duration(hours: 20, minutes: 30)),
          title: 'Bolest hlavy po výletě',
          description:
              'Únava a mírná dehydratace po celodenním pochodu. Dostal vodu a odpočinek na pokoji.',
          temperature: const Value(36.8),
          paramedicFK: paramedicId,
          participantFK: karelId,
          wasPrinted: const Value(true),
        ),
      );

      // Seed sample records for Jára Cimrman (standalone A4 PDF card showcase)
      final cimrmanRecords = [
        (
          baseDate.add(const Duration(hours: 8, minutes: 40)),
          'Vyvrknutý kotník při orientačním běhu',
          'Zakopnutí o kořen při hledání severního pólu. Chladivý obklad, elastické obinadlo, doporučen klid.',
          36.6,
        ),
        (
          baseDate.add(const Duration(days: 1, hours: 14, minutes: 10)),
          'Puchýř na pravé patě',
          'Po testování nových pohorek. Ošetřeno sterilní jehlou, dezinfekce a gelová náplast.',
          null,
        ),
        (
          baseDate.add(const Duration(days: 1, hours: 19, minutes: 55)),
          'Zvýšená teplota po koupání',
          'Stěžuje si na zimnici a únavu. Změřena teplota, uložen do tepla, kontrola ráno.',
          37.6,
        ),
        (
          baseDate.add(const Duration(days: 2, hours: 10, minutes: 20)),
          'Kontrola kotníku a teploty',
          'Otok ustupuje, teplota klesla do normálu. Uvolněn k lehčímu programu v táboře.',
          36.7,
        ),
      ];
      for (final (dt, title, desc, temp) in cimrmanRecords) {
        await db.addRecord(
          RecordsCompanion.insert(
            dateAndTime: dt,
            title: title,
            description: desc,
            temperature:
                temp != null ? Value(temp) : const Value.absent(),
            paramedicFK: paramedicId,
            participantFK: cimrmanId,
            wasPrinted: const Value(false),
          ),
        );
      }

      final connector = getDriftConnector();
      await connector.updateCurrentEvent(seededEventId);

      fakeFilePicker = FakeFilePicker();
      SystemInterface.registerWith(fakeFilePicker);
    });

    Future<void> copyToDocs(String filename) async {
      var source = File(
          'test_outputs/screenshots/${Platform.operatingSystem}/readme/$filename.png');
      if (!await source.exists()) {
        source = File('test_outputs/screenshots/readme/$filename.png');
      }
      final target = File('docs/images/$filename.png');
      if (await source.exists()) {
        await target.parent.create(recursive: true);
        await source.copy(target.path);
      }
    }

    testWidgets('Capture clean showcase screenshots for README',
        (tester) async {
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
      await captureShowcasePng(
          'readme', '03_prehled_akce', 'EventDetailScreen', tester);
      await copyToDocs('03_prehled_akce');

      // --- SCREEN 2: PRIJIMACI FORMULAR (Intake form with live preview) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_intake_form');
      await boundedSettle(tester);

      await intake.verifyPageShown();
      await tester.tap(intake.personSearchInput);
      await tester.enterText(intake.personSearchInput, 'Bož');
      await intake.waitForText('Božena Němcová',
          timeout: const Duration(seconds: 3));
      await tester.tap(find.text('Božena Němcová').last);
      await boundedSettle(tester);

      await participantEditor.addMedication(
        const TestMedication(
          nazev: 'Zyrtec',
          davkovani: '1 tableta',
          kdy: 'Večer před spaním',
        ),
      );
      await participantEditor.addRestriction(
        TestRestriction.alergie('Alergie na včelí bodnutí'),
      );

      fakeFilePicker.setMockResult(
        FakePlatformFile(
          name: 'posudek_o_zpusobilosti.pdf',
          size: File(
                  'integration_test/infrastructure/data/fixtures/posudek_lekare.pdf')
              .lengthSync(),
          path:
              'integration_test/infrastructure/data/fixtures/posudek_lekare.pdf',
        ),
      );
      await intake.tapUploadDocument();
      await intake.verifyDocumentUploaded();
      await intake
          .modifyNote('Dorazila v doprovodu rodičů, odevzdán originál posudku.');
      await boundedSettle(tester);

      await captureShowcasePng('readme', '02_prijimaci_formular',
          'NewIntakeFormImprovedScreen', tester);
      await copyToDocs('02_prijimaci_formular');

      // --- SCREEN 3: NOVY ZAZNAM (Hero incident logging WITH history + med + allergy) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_new_record');
      await boundedSettle(tester);

      await newRecord.selectParticipant('Karel Čapek');
      await newRecord.enterTitle('Klíště v levé podkolenní jamce');
      await newRecord.enterDescription(
        'Při odpoledním programu v lese nalezeno přisáté klíště v levé podkolenní jamce. Místo vydezinfikováno, klíště vytaženo celé speciálními kleštičkami, následně znovu ošetřeno dezinfekcí (Betadine).',
      );
      await newRecord.enterText(newRecord.temperatureInput, '36,6');
      await boundedSettle(tester);

      await captureShowcasePng(
          'readme', '01_hero_novy_zaznam', 'NewRecordPageScreen', tester);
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
      await newRecord.enterText(newRecord.temperatureInput, '36,7');
      await boundedSettle(tester);

      await captureShowcasePng(
          'readme', '05_alergicka_brzda', 'NewRecordPageScreen', tester);
      await copyToDocs('05_alergicka_brzda');

      // --- SCREEN 4: TISK CENTRUM (Print Center hub) ---
      await drawer.open();
      await drawer.tapItem('AppDrawer_print_center');
      await boundedSettle(tester);

      await captureShowcasePng(
          'readme', '04_tisk_centrum', 'PrintCenterScreen', tester);
      await copyToDocs('04_tisk_centrum');

      // --- SCREEN 5: STANDALONE A4 PDF CARD PNG (Jára Cimrman) ---
      final baseDate = DateTime.now().subtract(const Duration(days: 2));
      final cimrman = MemoryOsoba.named(
        id: cimrmanId,
        jmeno: 'Jára',
        prijmeni: 'Cimrman',
        pohlavi: MemoryOsoba.POHLAVI_MUZ,
        datumNarozeni: DateTime(2009, 2, 14),
        cisloPojisteni: '090214/1234',
        zdravotniPojistovna: 'VZP',
        adresa: 'Liptákov 1, Jizerské hory',
        telefonRodice: '+420603456789',
        zpusobilost: true,
        bezinfekcnost: true,
      )
        ..jmenoRodice = 'Leopold Cimrman'
        ..emailRodice = 'leopold@liptakov.cz';
      final cimrmanOmezeni = [
        MemoryOmezeni.fullNamed(
          id: 1,
          idOsoby: cimrmanId,
          omezeni: 'Alergie na neúspěch a diletantství',
          typOmezeni: 2,
        ),
      ];
      final cimrmanLeky = [
        MemoryLek.fullNamed(
          id: 1,
          idOsoby: cimrmanId,
          nazev: 'Bylinkový čaj',
          popisDavkovani: '1 hrnek, ráno',
        ),
      ];
      final cimrmanZaznamy = [
        MemoryZaznam.fullNamed(
          idZaznamu: 1,
          casZaznamu: baseDate.add(const Duration(hours: 8, minutes: 40)),
          nazev: 'Vyvrknutý kotník při orientačním běhu',
          popis:
              'Zakopnutí o kořen při hledání severního pólu. Chladivý obklad, elastické obinadlo, doporučen klid.',
          teplota: 36.6,
          idPacient: cimrmanId,
          idAuthor: paramedicId,
          isPrinted: false,
          poznamka: null,
          obrazekPath: null,
        ),
        MemoryZaznam.fullNamed(
          idZaznamu: 2,
          casZaznamu:
              baseDate.add(const Duration(days: 1, hours: 14, minutes: 10)),
          nazev: 'Puchýř na pravé patě',
          popis:
              'Po testování nových pohorek. Ošetřeno sterilní jehlou, dezinfekce a gelová náplast.',
          teplota: null,
          idPacient: cimrmanId,
          idAuthor: paramedicId,
          isPrinted: false,
          poznamka: null,
          obrazekPath: null,
        ),
        MemoryZaznam.fullNamed(
          idZaznamu: 3,
          casZaznamu:
              baseDate.add(const Duration(days: 1, hours: 19, minutes: 55)),
          nazev: 'Zvýšená teplota po koupání',
          popis:
              'Stěžuje si na zimnici a únavu. Změřena teplota, uložen do tepla, kontrola ráno.',
          teplota: 37.6,
          idPacient: cimrmanId,
          idAuthor: paramedicId,
          isPrinted: false,
          poznamka: null,
          obrazekPath: null,
        ),
        MemoryZaznam.fullNamed(
          idZaznamu: 4,
          casZaznamu:
              baseDate.add(const Duration(days: 2, hours: 10, minutes: 20)),
          nazev: 'Kontrola kotníku a teploty',
          popis:
              'Otok ustupuje, teplota klesla do normálu. Uvolněn k lehčímu programu v táboře.',
          teplota: 36.7,
          idPacient: cimrmanId,
          idAuthor: paramedicId,
          isPrinted: false,
          poznamka: null,
          obrazekPath: null,
        ),
      ];

      final pdfDoc = pw.Document();
      final pages = await GeneratePdfTemplate().getPdfPages(
        osoba: cimrman,
        omezeniList: cimrmanOmezeni,
        lekList: cimrmanLeky,
        zaznamList: cimrmanZaznamy,
      );
      for (final page in pages) {
        pdfDoc.addPage(page);
      }
      final pdfBytes = await pdfDoc.save();
      final rasterStream = Printing.raster(pdfBytes, pages: const [0], dpi: 150);
      final firstPage = await rasterStream.first;
      final pngBytes = await firstPage.toPng();
      final pdfPngFile = File('docs/images/07_ukazka_pdf_karta.png');
      await pdfPngFile.parent.create(recursive: true);
      await pdfPngFile.writeAsBytes(pngBytes);
    });
  });
}
