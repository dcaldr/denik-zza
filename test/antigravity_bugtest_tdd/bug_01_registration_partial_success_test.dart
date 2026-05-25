import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/services/participant_registration_service.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import '../setup_templates/hardcoded_setup.dart';

import '../antigravity_tools_tdd/failing_db_wrapper.dart';
import '../antigravity_tools_tdd/antigravity_db_helpers.dart';

void main() {
  setUp(() async {
    DatabaseWrapper.setTestMode();
    await HardcodedTestSetup.setupTestData();
  });

  tearDown(() async {
    await DatabaseWrapper.dispose();
  });

  group('Bug #1: Partial-Success Restriction Data Loss & Duplicate Retries', () {
    test('Scenario 1a: Restriction failure leaves orphaned participant row', () async {
      // Arrange
      final realDb = DatabaseWrapper.getDatabase();
      final failingDb = FailingDbWrapper(realDb);
      
      // We instruct the wrapper to throw an exception when saving restrictions
      failingDb.failOnNextRestrictionSave = true;
      
      final service = ParticipantRegistrationService(db: failingDb);

      final newOsoba = MemoryOsoba.named(
        id: -1,
        jmeno: 'Jan',
        prijmeni: 'Novák',
        cisloPojisteni: '1234567890',
        zdravotniPojistovna: '111',
        adresa: 'Praha, Hlavní 1, 10000',
        pohlavi: 1,
        zpusobilost: true,
        bezinfekcnost: true,
      );

      final omezeniLogic = MemoryOmezeniLogic(db: failingDb);
      final lekLogic = MemoryLekLogic(db: failingDb);
      
      await omezeniLogic.fetchData();
      await lekLogic.fetchData();
      
      // Simulate user adding a restriction in the UI
      omezeniLogic.addItem('Alergie na arašídy');

      // Act
      final resultId = await service.saveParticipantWithRestrictions(
        osoba: newOsoba,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // Assert RED state
      // Service catches the error and returns null (failure)
      expect(resultId, isNull);

      // BUT the participant was already saved to DB!
      // In a transactional system, a failure in restrictions rolls back the participant.
      // RED expectation: we want 0 rows to prove proper rollback.
      // It will FAIL because it actually leaves 1 orphaned row.
      await AntigravityDbHelpers.assertParticipantCount(realDb, 'Jan', 'Novák', 0);
    });
    
    test('Scenario 1b: Retry after failure creates duplicate participant', () async {
      // Arrange
      final realDb = DatabaseWrapper.getDatabase();
      final failingDb = FailingDbWrapper(realDb);
      final service = ParticipantRegistrationService(db: failingDb);

      final newOsoba = MemoryOsoba.named(
        id: -1,
        jmeno: 'Karel',
        prijmeni: 'Zelený',
        cisloPojisteni: '9876543210',
        zdravotniPojistovna: '111',
        adresa: 'Brno, Vedlejší 2, 60000',
        pohlavi: 1,
        zpusobilost: true,
        bezinfekcnost: true,
      );

      final omezeniLogic = MemoryOmezeniLogic(db: failingDb);
      final lekLogic = MemoryLekLogic(db: failingDb);
      
      await omezeniLogic.fetchData();
      await lekLogic.fetchData();
      
      omezeniLogic.addItem('Alergie na prach');

      // Act 1: User clicks save, but it fails (simulated timeout/db lock)
      failingDb.failOnNextRestrictionSave = true;
      final result1 = await service.saveParticipantWithRestrictions(
        osoba: newOsoba,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );
      expect(result1, isNull);

      // Act 2: User clicks save again, this time it succeeds
      final result2 = await service.saveParticipantWithRestrictions(
        osoba: newOsoba,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );
      expect(result2, isNotNull);

      // Assert RED state
      // The user successfully registered "Karel Zelený" once from their perspective.
      // RED expectation: we want exactly 1 row.
      // It will FAIL because it actually creates 2 rows (one orphaned, one good).
      await AntigravityDbHelpers.assertParticipantCount(realDb, 'Karel', 'Zelený', 1);
    });

    test('Scenario 1c: Successful save with restrictions returns valid ID (Baseline)', () async {
      // Arrange
      final realDb = DatabaseWrapper.getDatabase();
      final service = ParticipantRegistrationService(db: realDb); // real db all the way

      final newOsoba = MemoryOsoba.named(
        id: -1,
        jmeno: 'Petr',
        prijmeni: 'Bílý',
        cisloPojisteni: '5555555555',
        zdravotniPojistovna: '211',
        adresa: 'Ostrava, Zadní 3, 70000',
        pohlavi: 1,
        zpusobilost: true,
        bezinfekcnost: true,
      );

      final omezeniLogic = MemoryOmezeniLogic(db: realDb);
      final lekLogic = MemoryLekLogic(db: realDb);
      
      await omezeniLogic.fetchData();
      await lekLogic.fetchData();
      
      omezeniLogic.addItem('Alergie na mléko');

      // Act
      final resultId = await service.saveParticipantWithRestrictions(
        osoba: newOsoba,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // Assert GREEN state (Baseline)
      expect(resultId, isNotNull);
      await AntigravityDbHelpers.assertParticipantCount(realDb, 'Petr', 'Bílý', 1);
      
      // Verify restrictions were actually saved
      final omezeniList = await realDb.getOmezeniByParticipantID(resultId!);
      expect(omezeniList.length, 1);
      expect(omezeniList.first.omezeni, 'Alergie na mléko');
    });
  });
}
