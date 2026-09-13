import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/services/participant_registration_service.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;

/// Tests for [ParticipantRegistrationService] persistence flow.
///
/// Verifies that [saveParticipantWithRestrictions] properly:
/// - Creates NEW participants via [addOsobaAndReturnId]
/// - Updates EXISTING participants via [updateParticipant]
/// - Persists associated medications and restrictions
/// - Returns correct participant IDs
void main() {
  late AppDatabase database;
  late ParticipantRegistrationService service;
  late int testEventId;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() async {
    // Setup in-memory database
    database = AppDatabase.testInMemory();
    DatabaseWrapper.useTestDriftDatabase(database);
    service = ParticipantRegistrationService();

    // Create test event
    testEventId = await database.addZzaAction(ZzaActionsCompanion(
      actionTitle: const Value('Test Event'),
      actionDescription: const Value('Testing service persistence'),
      dateFrom: Value(DateTime.now()),
      dateTo: Value(DateTime.now().add(const Duration(days: 7))),
    ));

    // Set current event in cache
    await database.updateCache(CacheCompanion(
      id: const Value(1),
      currentActionID: Value(testEventId),
    ));
  });

  // Global disposal handled by flutter_test_config.dart; per-test dispose removed.

  group('ParticipantRegistrationService - NEW Participant', () {
    testWidgets('saves new participant and returns new ID', (tester) async {
      // Create new participant (id == -1)
      final newParticipant = MemoryOsoba.fullNamed(
        id: -1,
        jmeno: 'Jan',
        prijmeni: 'Amos',
        pohlavi: 1,
        adresa: 'Nový Svět 2, Praha',
        cisloPojisteni: '0001010101',
        datumNarozeni: DateTime(2010, 1, 1),
        jmenoRodice: 'František Amos',
        telefonRodice: '+420777123456',
        emailRodice: 'f.amos@example.com',
        zpusobilost: true,
        bezinfekcnost: true,
        wasPrinted: false,
        zdravotniPojistovna: 'VZP',
        oddil: 'Skautský oddíl Praha',
        poznamka: 'Nový účastník',
        prisel: false,
        potvrzeniPath: null,
      );

      // Create logic instances
      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();

      // Call service
      final result = await service.saveParticipantWithRestrictions(
        osoba: newParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // Verify: returned ID is valid (> 0)
      expect(result, isNotNull, reason: 'Service should return a valid ID for new participant');
      expect(result! > 0, isTrue, reason: 'New participant ID should be > 0');

      // Verify: participant persisted to database
      final savedParticipant = await database.getParticipantByID(result);
      expect(savedParticipant, isNotNull, reason: 'Participant should be persisted');
      expect(savedParticipant!.firstName, equals('Jan'));
      expect(savedParticipant.lastName, equals('Amos'));
      expect(savedParticipant.address, equals('Nový Svět 2, Praha'));
    });

    testWidgets('saves medications when adding new participant', (tester) async {
      final newParticipant = MemoryOsoba.fullNamed(
        id: -1,
        jmeno: 'Alena',
        prijmeni: 'Svobodová',
        pohlavi: 2,
        adresa: null,
        cisloPojisteni: null,
        datumNarozeni: null,
        jmenoRodice: null,
        telefonRodice: null,
        emailRodice: null,
        zpusobilost: false,
        bezinfekcnost: false,
        wasPrinted: false,
        zdravotniPojistovna: null,
        oddil: null,
        poznamka: null,
        prisel: false,
        potvrzeniPath: null,
      );

      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();

      // NOTE: Must initialize pid BEFORE addItem (addItem uses pid)
      lekLogic.updateParticipantId(-1); // Temporary ID for new participant
      // Add a medication to the logic
      lekLogic.addItem('Ibalgin 400mg (1 tableta, při bolesti)');

      // Save via service
      final result = await service.saveParticipantWithRestrictions(
        osoba: newParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      expect(result, isNotNull);
      expect(result! > 0, isTrue);

      // Verify: medication persisted via DatabaseInterface
      final db = DatabaseWrapper.getDatabase();
      final meds = await db.getLekyByParticipantID(result);
      expect(meds.length, equals(1), reason: 'One medication should be persisted');
      expect(meds.first.nazev, equals('Ibalgin 400mg'));
    });

    testWidgets('saves restrictions when adding new participant', (tester) async {
      final newParticipant = MemoryOsoba.fullNamed(
        id: -1,
        jmeno: 'Petr',
        prijmeni: 'Novák',
        pohlavi: 1,
        adresa: null,
        cisloPojisteni: null,
        datumNarozeni: null,
        jmenoRodice: null,
        telefonRodice: null,
        emailRodice: null,
        zpusobilost: false,
        bezinfekcnost: false,
        wasPrinted: false,
        zdravotniPojistovna: null,
        oddil: null,
        poznamka: null,
        prisel: false,
        potvrzeniPath: null,
      );

      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();

      // NOTE: Must initialize pid BEFORE addItem (addItem uses pid)
      omezeniLogic.updateParticipantId(-1); // Temporary ID for new participant
      // Add a restriction
      omezeniLogic.addItem('Alergie na arašídy');

      // Save via service
      final result = await service.saveParticipantWithRestrictions(
        osoba: newParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      expect(result, isNotNull);
      expect(result! > 0, isTrue);

      // Verify: restriction persisted via DatabaseInterface
      final db = DatabaseWrapper.getDatabase();
      final restrictions = await db.getOmezeniByParticipantID(result);
      expect(restrictions.length, equals(1), reason: 'One restriction should be persisted');
      expect(restrictions.first.omezeni, equals('Alergie na arašídy'));
    });
  });

  group('ParticipantRegistrationService - EDIT Participant', () {
    testWidgets('updates existing participant and returns same ID', (tester) async {
      // First: insert a participant to edit
      final insertedId = await database.addParticipant(ParticipantsCompanion(
        firstName: const Value('Karel'),
        lastName: const Value('Čapek'),
        address: const Value('Vinohrady 42, Praha'),
        zzaActionFK: Value(testEventId),
      ));

      // Create MemoryOsoba with same ID (signaling edit)
      final editedParticipant = MemoryOsoba.fullNamed(
        id: insertedId,
        jmeno: 'Karel',
        prijmeni: 'Čapek',
        pohlavi: 1,
        adresa: 'Náměstí Míru 5, Praha 2', // CHANGED
        cisloPojisteni: null,
        datumNarozeni: null,
        jmenoRodice: null,
        telefonRodice: '+420720999888', // NEW
        emailRodice: null,
        zpusobilost: true,
        bezinfekcnost: true,
        wasPrinted: false,
        zdravotniPojistovna: 'OZP', // CHANGED
        oddil: null,
        poznamka: 'Aktualizováno',
        prisel: false,
        potvrzeniPath: null,
      );

      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();

      // Call service
      final result = await service.saveParticipantWithRestrictions(
        osoba: editedParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // Verify: returned ID is same as inserted
      expect(result, equals(insertedId), reason: 'Edit should return same ID');

      // Verify: changes persisted
      final updated = await database.getParticipantByID(insertedId);
      expect(updated!.address, equals('Náměstí Míru 5, Praha 2'));
      expect(updated.parentPhoneNumber, equals('+420720999888'));
      expect(updated.note, equals('Aktualizováno'));
    });

    testWidgets('returns null if updateParticipant fails', (tester) async {
      // Create a participant with invalid ID (no such participant)
      final invalidParticipant = MemoryOsoba.fullNamed(
        id: 99999, // Non-existent ID
        jmeno: 'Ghost',
        prijmeni: 'User',
        pohlavi: 1,
        adresa: null,
        cisloPojisteni: null,
        datumNarozeni: null,
        jmenoRodice: null,
        telefonRodice: null,
        emailRodice: null,
        zpusobilost: false,
        bezinfekcnost: false,
        wasPrinted: false,
        zdravotniPojistovna: null,
        oddil: null,
        poznamka: null,
        prisel: false,
        potvrzeniPath: null,
      );

      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();

      // Call service (should fail gracefully)
      final result = await service.saveParticipantWithRestrictions(
        osoba: invalidParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // Verify: service returns null on update failure
      expect(result, isNull, reason: 'Service should return null when update fails');
    });
  });

  group('ParticipantRegistrationService - Edge Cases', () {
    testWidgets('saves participant when restrictions logic is empty', (tester) async {
      final newParticipant = MemoryOsoba.fullNamed(
        id: -1,
        jmeno: 'Tomáš',
        prijmeni: 'Bednář',
        pohlavi: 1,
        adresa: 'Dlouhá 10, Brno',
        cisloPojisteni: '1111111111',
        datumNarozeni: DateTime(2008, 5, 15),
        jmenoRodice: null,
        telefonRodice: null,
        emailRodice: null,
        zpusobilost: true,
        bezinfekcnost: true,
        wasPrinted: false,
        zdravotniPojistovna: 'ČPZP',
        oddil: null,
        poznamka: null,
        prisel: false,
        potvrzeniPath: null,
      );

      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();
      // Don't add any items

      // Save via service
      final result = await service.saveParticipantWithRestrictions(
        osoba: newParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      expect(result, isNotNull);
      expect(result! > 0, isTrue);

      // Verify: participant saved but no restrictions
      final saved = await database.getParticipantByID(result);
      expect(saved!.firstName, equals('Tomáš'));
      
      final restrictions = await database.getAllergiesLimitationsByParticipantID(result);
      expect(restrictions.isEmpty, isTrue);
    });

    testWidgets('editing existing participant resets wasPrinted and records isPrinted', (tester) async {
      final insertedId = await database.addParticipant(ParticipantsCompanion(
        firstName: const Value('Martin'),
        lastName: const Value('Kovář'),
        wasPrinted: const Value(true),
        zzaActionFK: Value(testEventId),
      ));

      // Add a printed record for this participant
      await database.addRecord(RecordsCompanion(
        title: const Value('Noha'),
        description: const Value('Podvrtnuty kotnik'),
        dateAndTime: Value(DateTime.now()),
        wasPrinted: const Value(true),
        paramedicFK: const Value(1),
        participantFK: Value(insertedId),
      ));

      final existingParticipant = MemoryOsoba.fullNamed(
        id: insertedId,
        jmeno: 'Martin',
        prijmeni: 'Kovář',
        pohlavi: 1,
        adresa: 'Brno',
        cisloPojisteni: null,
        datumNarozeni: null,
        jmenoRodice: null,
        telefonRodice: null,
        emailRodice: null,
        zpusobilost: true,
        bezinfekcnost: true,
        wasPrinted: true,
        zdravotniPojistovna: 'VZP',
        oddil: null,
        poznamka: null,
        prisel: true,
        potvrzeniPath: null,
      );

      final omezeniLogic = MemoryOmezeniLogic();
      final lekLogic = MemoryLekLogic();
      omezeniLogic.items.add('Alergie na pyl');

      await service.saveParticipantWithRestrictions(
        osoba: existingParticipant,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      final updatedPerson = await database.getParticipantByID(insertedId);
      expect(updatedPerson!.wasPrinted, isFalse, reason: 'Participant wasPrinted must be reset to false');

      final updatedRecords = await database.getRecordsByParticipantID(insertedId);
      expect(updatedRecords.first.wasPrinted, isFalse, reason: 'Record wasPrinted must be reset to false');
    });
  });
}
