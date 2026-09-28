import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/input/csv_review_models.dart';
import 'package:denik_zza/input/input_hold.dart';
import 'package:denik_zza/input/input_parser.dart';
import 'package:denik_zza/input/text_tools.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/services/csv_import_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. SSOT Phone Normalization & Validation (TextTools)', () {
    test('normalizes standard 9-digit Czech numbers by prepending +420', () {
      expect(TextTools.normalizePhoneNumber('777123456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('777 123 456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber(' 777  123  456 '), '+420777123456');
    });

    test('normalizes numbers with existing + prefix and strips whitespace', () {
      expect(TextTools.normalizePhoneNumber('+420777123456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('+420 777 123 456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('+421 905 123 456'), '+421905123456');
    });

    test('converts leading 00 to +', () {
      expect(TextTools.normalizePhoneNumber('00420 777 123 456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('00421905123456'), '+421905123456');
    });

    test('normalizes 10-12 digit numbers missing + (e.g. from Excel or CSV)', () {
      expect(TextTools.normalizePhoneNumber('420777123456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('420 777 123 456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('421905123456'), '+421905123456');
    });

    test('strips separators (dashes, parentheses, dots, slashes, non-breaking space)', () {
      expect(TextTools.normalizePhoneNumber('(777) 123-456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('+420/777/123/456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('777.123.456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('+420-(777)-123-456'), '+420777123456');
      expect(TextTools.normalizePhoneNumber('777\u00A0123\u00A0456'), '+420777123456');
    });

    test('enforces Drift max length of 13 characters', () {
      // Exactly 13 chars (+420 + 9 digits) is valid
      expect(TextTools.normalizePhoneNumber('+420777123456')?.length, 13);
      // Over 13 characters -> null
      expect(TextTools.normalizePhoneNumber('+420 777 123 456 789'), isNull);
      expect(TextTools.normalizePhoneNumber('+12345678901234'), isNull);
      expect(TextTools.normalizePhoneNumber('1234567890123'), isNull);
    });

    test('rejects invalid, short, non-numeric, or empty input', () {
      expect(TextTools.normalizePhoneNumber(null), isNull);
      expect(TextTools.normalizePhoneNumber(''), isNull);
      expect(TextTools.normalizePhoneNumber('   '), isNull);
      expect(TextTools.normalizePhoneNumber('12345'), isNull); // Too short
      expect(TextTools.normalizePhoneNumber('777abc123'), isNull); // Non-digit
      expect(TextTools.normalizePhoneNumber('+'), isNull);
      expect(TextTools.normalizePhoneNumber('+12345'), isNull); // Too short for intl
    });
  });

  group('2. TelefonHold Parsing and Form Validation', () {
    test('handles empty input as ParseStatus.empty with null output', () {
      final hold = TelefonHold();
      hold.addInput('');
      expect(hold.status, ParseStatus.empty);
      expect(hold.output, isNull);

      final fullHold = TelefonHold.full('');
      expect(fullHold.status, ParseStatus.empty);
      expect(fullHold.output, isNull);

      final nullHold = TelefonHold.full(null);
      expect(nullHold.status, ParseStatus.empty);
      expect(nullHold.output, isNull);
    });

    test('handles valid input as ParseStatus.ok with normalized output', () {
      final hold = TelefonHold();
      hold.addInput('777 123 456');
      expect(hold.status, ParseStatus.ok);
      expect(hold.output, '+420777123456');

      final fullHold = TelefonHold.full('+420 905 111 222');
      expect(fullHold.status, ParseStatus.ok);
      expect(fullHold.output, '+420905111222');
    });

    test('handles invalid input as ParseStatus.bad with raw input preserved', () {
      final hold = TelefonHold();
      hold.addInput('invalid-phone');
      expect(hold.status, ParseStatus.bad);
      expect(hold.output, 'invalid-phone');
      expect(hold.input, 'invalid-phone');
    });

    test('validator returns null for empty or valid, and Czech error for invalid', () {
      final hold = TelefonHold();
      expect(hold.validator(''), isNull);
      expect(hold.validator(null), isNull);
      expect(hold.validator('777 123 456'), isNull);
      expect(hold.validator('+420777123456'), isNull);
      expect(hold.validator('420777123456'), isNull);

      expect(
        hold.validator('invalid'),
        'Zadejte platné telefonní číslo (např. 777 123 456)',
      );
      expect(
        hold.validator('12345'),
        'Zadejte platné telefonní číslo (např. 777 123 456)',
      );
    });
  });

  group('3. SSOT Required Participant Fields', () {
    test('SSOT defines exactly jmeno and prijmeni as required', () {
      expect(MemoryOsoba.requiredParticipantFields, {'jmeno', 'prijmeni'});
      expect(MemoryOsoba.isParticipantFieldRequired('jmeno'), isTrue);
      expect(MemoryOsoba.isParticipantFieldRequired('prijmeni'), isTrue);
      expect(MemoryOsoba.isParticipantFieldRequired('telefonRodice'), isFalse);
      expect(MemoryOsoba.isParticipantFieldRequired('zdravotniPojistovna'), isFalse);
      expect(MemoryOsoba.isParticipantFieldRequired('adresa'), isFalse);
    });

    test('CSV parser rejects rows missing required SSOT fields', () async {
      final service = DefaultCsvImportService();
      // Row missing jméno
      final rowMissingFirst = await service.reparseRow(<String, String?>{
        'prijmeni': 'Novák',
      });
      expect(rowMissingFirst.status, CsvRowReviewStatus.rejected);
      expect(rowMissingFirst.messages.any(
        (m) => m.message == CsvReviewMessageCatalog.missingFirstNameValue,
      ), isTrue);

      // Row missing příjmení
      final rowMissingLast = await service.reparseRow(<String, String?>{
        'jmeno': 'Jan',
      });
      expect(rowMissingLast.status, CsvRowReviewStatus.rejected);
      expect(rowMissingLast.messages.any(
        (m) => m.message == CsvReviewMessageCatalog.missingSurnameValue,
      ), isTrue);

      // Row with only required fields (jméno, příjmení) passes without fatal rejection
      final rowValid = await service.reparseRow(<String, String?>{
        'jmeno': 'Jan',
        'prijmeni': 'Novák',
      });
      expect(rowValid.status, isNot(CsvRowReviewStatus.rejected));
      expect(rowValid.status, CsvRowReviewStatus.warn); // Warns due to missing optional RC
    });

    testWidgets('ParticipantRegistrationForm validates required fields from SSOT', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final formKey = GlobalKey<ParticipantRegistrationFormState>();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ParticipantRegistrationForm(key: formKey),
        ),
      ));
      await tester.pumpAndSettle();

      // Initially empty -> validateForm() fails on jmeno and prijmeni
      final isValidInitial = formKey.currentState!.validateForm();
      expect(isValidInitial, isFalse);
      await tester.pump();

      expect(find.text('Jméno je povinné pole'), findsOneWidget);
      expect(find.text('Příjmení je povinné pole'), findsOneWidget);

      // Fill in required fields
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Jan',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Novák',
      );
      await tester.pump();

      final isValidAfterRequired = formKey.currentState!.validateForm();
      expect(isValidAfterRequired, isTrue);
    });
  });

  group('4. Insurance Canonicalization & Phone Normalization on Form Save', () {
    testWidgets('createMemoryOsoba canonicalizes insurance and normalizes phone', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final formKey = GlobalKey<ParticipantRegistrationFormState>();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ParticipantRegistrationForm(key: formKey),
        ),
      ));
      await tester.pumpAndSettle();

      // Test VZP code '111' -> 'vzp'
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Jan',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Novák',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_zdravotniPojistovna_input')),
        '111',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_telefonRodice_input')),
        '777 123 456',
      );
      await tester.pump();

      var osoba = formKey.currentState!.createMemoryOsoba();
      expect(osoba.zdravotniPojistovna, 'vzp');
      expect(osoba.telefonRodice, '+420777123456');

      // Test OZP full name -> 'ozp'
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_zdravotniPojistovna_input')),
        'oborová zdravotní pojišťovna',
      );
      await tester.pump();

      osoba = formKey.currentState!.createMemoryOsoba();
      expect(osoba.zdravotniPojistovna, 'ozp');

      // Test VoZP code '201' -> 'vozp'
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_zdravotniPojistovna_input')),
        '201',
      );
      await tester.pump();

      osoba = formKey.currentState!.createMemoryOsoba();
      expect(osoba.zdravotniPojistovna, 'vozp');

      // Test unknown insurer preserved as-is
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_zdravotniPojistovna_input')),
        'Komerční pojišťovna a.s.',
      );
      await tester.pump();

      osoba = formKey.currentState!.createMemoryOsoba();
      expect(osoba.zdravotniPojistovna, 'Komerční pojišťovna a.s.');
    });

  });

  group('5. CSV Import with Phone Spaces DB Insertion', () {
    late AppDatabase db;
    late DriftDatabaseConnector dbConnector;
    late DefaultCsvImportService customService;

    setUp(() async {
      db = AppDatabase.testInMemory();
      dbConnector = DriftDatabaseConnector.withDatabase(db);
      customService = DefaultCsvImportService(database: dbConnector);

      final now = DateTime.now();
      final event = MemoryAction(
        idAkce: null,
        nadpis: 'Test Event',
        popis: 'Csv testing',
        odkdy: now,
        dokdy: now.add(const Duration(days: 7)),
      );
      await dbConnector.addEvent(event);
      final actions = await dbConnector.getAllZzaActions();
      expect(actions, isNotEmpty);
      await dbConnector.updateCurrentEvent(actions.first.idAkce);
    });

    tearDown(() async {
      await dbConnector.close();
      await db.close();
    });

    test('CSV with spaced phone numbers and insurance codes inserts successfully without Drift constraint failure', () async {
      final tempDir = await Directory.systemTemp.createTemp('csv_phone_test_');
      try {
        final csvFile = File('${tempDir.path}/phone_spaces.csv');
        // Phone numbers with spaces would have 16 chars: "+420 777 123 456"
        // Without normalization, Drift throws length constraint violation (> 13).
        // With normalization, it saves cleanly as "+420777123456" (13 chars).
        await csvFile.writeAsString(
          'jméno,příjmení,telefon rodič,pojišťovna\n'
          'Petr,Novák,+420 777 123 456,111\n'
          'Alena,Krásná,608 999 888,207\n',
        );

        final CsvImportSession session = await customService.loadCsv(csvFile.path);
        expect(session.review.rows.length, 2);

        final decisions = <int, CsvRowDecision>{
          session.review.rows[0].originalIndex: CsvRowDecision.approved,
          session.review.rows[1].originalIndex: CsvRowDecision.approved,
        };

        final result = await customService.finalizeImport(
          session: session,
          decisions: decisions,
        );

        expect(result.savedCount, 2);
        expect(result.failures, isEmpty);

        final participants = await dbConnector.getParticipantsByCurrentEvent();
        expect(participants.length, 2);

        final petr = participants.firstWhere((p) => p.jmeno == 'Petr');
        expect(petr.telefonRodice, '+420777123456');

        final alena = participants.firstWhere((p) => p.jmeno == 'Alena');
        expect(alena.telefonRodice, '+420608999888');
      } finally {
        await tempDir.delete(recursive: true);
      }
    });
  });
}
