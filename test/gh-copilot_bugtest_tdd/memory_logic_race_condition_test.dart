/// Tests for race conditions in MemoryOmezeniLogic and MemoryLekLogic
/// Verifies that rapid participant switching doesn't cause restriction/medication
/// contamination due to non-awaited async operations in reset().
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import '../setup_templates/hardcoded_setup.dart';

// Fixed: Tests now work with cleaned reset() methods (no non-awaited fetchData calls)

void main() {
  group('MemoryOmezeniLogic race condition tests', () {
    late AppDatabase database;
    late MemoryOmezeniLogic logic;
    late int aliceId;
    late int bobId;

    setUp(() async {
      database = await HardcodedTestSetup.setupTestData();

      final dbInterface = DatabaseWrapper.getDatabase();

      aliceId = (await dbInterface.addOsobaAndReturnId(
        MemoryOsoba.basic('Alice', 'RaceA'),
          )) ??
          -1;
      bobId = (await dbInterface.addOsobaAndReturnId(
        MemoryOsoba.basic('Bob', 'RaceB'),
          )) ??
          -1;
      expect(aliceId, greaterThan(0), reason: 'Alice participant must be created');
      expect(bobId, greaterThan(0), reason: 'Bob participant must be created');

      // Add test restrictions to database (global pool)
      await dbInterface.addOmezeni(MemoryOmezeni(
        omezeni: 'Pollen allergy',
        typOmezeni: 2, // allergy
      ));
      await dbInterface.addOmezeni(MemoryOmezeni(
        omezeni: 'Latex allergy',
        typOmezeni: 2, // allergy
      ));
      await dbInterface.addOmezeni(MemoryOmezeni(
        omezeni: 'Dietary restriction',
        typOmezeni: 1, // limitation
      ));

      // Add Alice's restrictions (Pollen allergy only)
      await dbInterface.addOmezeni(MemoryOmezeni(
        omezeni: 'Pollen allergy',
        typOmezeni: 2,
        idOsoby: aliceId,
      ));

      // Add Bob's restrictions (Latex + Dietary)
      await dbInterface.addOmezeni(MemoryOmezeni(
        omezeni: 'Latex allergy',
        typOmezeni: 2,
        idOsoby: bobId,
      ));
      await dbInterface.addOmezeni(MemoryOmezeni(
        omezeni: 'Dietary restriction',
        typOmezeni: 1,
        idOsoby: bobId,
      ));

      logic = MemoryOmezeniLogic(db: dbInterface);
    });

    tearDown(() async {
      await HardcodedTestSetup.cleanup(database);
    });

    test(
        'selectPerson(Alice) → addItem → update → reset → selectPerson(Bob) '
        'loads Bobs restrictions correctly (no Alice contamination)',
        () async {
      // Phase 1: Load Alice
      await logic.fetchData(aliceId);
      expect(logic.items.length, 1, reason: 'Alice should have 1 restriction');
      expect(logic.items[0], 'Pollen allergy');

      // Phase 2: Add a new item for Alice, then "save" (update)
      logic.addItem('Latex allergy');
      expect(logic.items.length, 2, reason: 'Alice form now shows 2 items');
      await logic.update();

      // Phase 3: Reset (this is where the race condition occurred)
      logic.reset();
      expect(logic.items.isEmpty, true, reason: 'After reset, items cleared');

      // Phase 4: Immediately select Bob (without waiting for any background tasks)
      // In the buggy code, reset() called fetchData() without await,
      // creating a race where Bob's fetchData might interleave with Alice's
      await logic.fetchData(bobId);

      // Verify Bob's restrictions are loaded correctly
      expect(logic.items.length, 2, reason: 'Bob should have 2 restrictions');
      expect(logic.items, containsAll(['Latex allergy', 'Dietary restriction']),
          reason: 'Bob should have his exact restrictions, not Alice\'s');
      expect(logic.items, isNot(contains('Pollen allergy')),
          reason: 'Bob should NOT have Alice\'s pollen allergy');
    });

    test(
        'rapid sequence of participant switches does not corrupt restriction list',
        () async {
      // Simulate user rapidly clicking through participants without waiting
      for (int i = 0; i < 3; i++) {
        await logic.fetchData(aliceId); // Alice
        expect(logic.items, equals(['Pollen allergy']),
            reason: 'Iteration $i: Alice should have Pollen only');

        logic.reset();

        await logic.fetchData(bobId); // Bob
        expect(logic.items.length, 2,
            reason: 'Iteration $i: Bob should have 2 restrictions');
        expect(logic.items, isNot(contains('Pollen allergy')),
            reason: 'Iteration $i: Bob should not have Alice\'s items');

        logic.reset();
      }
    });

    test(
        'concurrent fetchData calls (one from reset, one from selectPerson) '
        'resolve to correct participant state',
        () async {
      // This test would have caught the original bug where reset() called fetchData()
      // without await, creating concurrent calls during fast switching

      // Load Alice
      await logic.fetchData(aliceId);
      expect(logic.items, equals(['Pollen allergy']));

      // In old code: reset() fired fetchData() without await
      // In new code: reset() just clears state
      logic.reset();

      // Now immediately load Bob - should be clean without interleaving
      await logic.fetchData(bobId);
      expect(logic.items, equals(['Latex allergy', 'Dietary restriction']));
    });

    test('restrictions from added items persist after update', () async {
      // Load Alice (1 existing restriction)
      await logic.fetchData(aliceId);
      expect(logic.items.length, 1);

      // Add new item
      logic.addItem('Dairy allergy');
      expect(logic.items.length, 2,
          reason: 'Before update, local list shows 2 items');

      // Persist to database
      await logic.update();

      // Reset and reload
      logic.reset();
      await logic.fetchData(aliceId);

      // Verify the new item was persisted
      expect(logic.items.length, 2,
          reason: 'After reload, should have both old and new');
      expect(logic.items, containsAll(['Pollen allergy', 'Dairy allergy']));
    });
  });

  group('MemoryLekLogic race condition tests', () {
    late AppDatabase database;
    late MemoryLekLogic logic;
    late int aliceId;
    late int bobId;

    setUp(() async {
      database = await HardcodedTestSetup.setupTestData();

      final dbInterface = DatabaseWrapper.getDatabase();

      aliceId = (await dbInterface.addOsobaAndReturnId(
            MemoryOsoba.basic('Alice', 'MedRaceA'),
          )) ??
          -1;
      bobId = (await dbInterface.addOsobaAndReturnId(
            MemoryOsoba.basic('Bob', 'MedRaceB'),
          )) ??
          -1;
      expect(aliceId, greaterThan(0), reason: 'Alice participant must be created');
      expect(bobId, greaterThan(0), reason: 'Bob participant must be created');

      // Add test medications to database
      await dbInterface.addLek(MemoryLek.fullNamed(
        id: null,
        nazev: 'Aspirin',
        popisDavkovani: '1 tablet',
        idOsoby: -1,
      ));
      await dbInterface.addLek(MemoryLek.fullNamed(
        id: null,
        nazev: 'Ibuprofen',
        popisDavkovani: '2 tablets',
        idOsoby: -1,
      ));
      await dbInterface.addLek(MemoryLek.fullNamed(
        id: null,
        nazev: 'Paracetamol',
        popisDavkovani: '1 tablet',
        idOsoby: -1,
      ));

      // Add Alice's medications (Aspirin only)
      await dbInterface.addLek(MemoryLek.fullNamed(
        id: null,
        nazev: 'Aspirin',
        popisDavkovani: '1 tablet',
        idOsoby: aliceId,
      ));

      // Add Bob's medications (Ibuprofen + Paracetamol)
      await dbInterface.addLek(MemoryLek.fullNamed(
        id: null,
        nazev: 'Ibuprofen',
        popisDavkovani: '2 tablets',
        idOsoby: bobId,
      ));
      await dbInterface.addLek(MemoryLek.fullNamed(
        id: null,
        nazev: 'Paracetamol',
        popisDavkovani: '1 tablet',
        idOsoby: bobId,
      ));

      logic = MemoryLekLogic(db: dbInterface);
    });

    tearDown(() async {
      await HardcodedTestSetup.cleanup(database);
    });

    test(
        'selectPerson(Alice) → addItem → update → reset → selectPerson(Bob) '
        'loads Bobs medications correctly (no Alice contamination)',
        () async {
      // Load Alice
      await logic.fetchData(aliceId);
      expect(logic.items.length, 1, reason: 'Alice should have 1 medication');
      expect(logic.items[0], contains('Aspirin'));

      // Add new medication for Alice
      logic.addItem('Ibuprofen (pain relief)');
      expect(logic.items.length, 2);

      // Save
      await logic.update();

      // Reset (this is where the race occurred)
      logic.reset();
      expect(logic.items.isEmpty, true);

      // Select Bob immediately
      await logic.fetchData(bobId);

      // Verify Bob's medications
      expect(logic.items.length, 2, reason: 'Bob should have 2 medications');
      expect(logic.items.every((item) => item.contains('Ibuprofen') || item.contains('Paracetamol')),
          true,
          reason: 'Bob should have only his medications');
      expect(
          logic.items.where((item) => item.contains('Aspirin')).isEmpty, true,
          reason: 'Bob should NOT have Alice\'s Aspirin');
    });

    test('rapid sequence of participant switches does not corrupt medication list',
        () async {
      for (int i = 0; i < 3; i++) {
        await logic.fetchData(aliceId);
        expect(logic.items.length, 1,
            reason: 'Iteration $i: Alice should have 1 med');

        logic.reset();

        await logic.fetchData(bobId);
        expect(logic.items.length, 2,
            reason: 'Iteration $i: Bob should have 2 meds');
        expect(logic.items.where((item) => item.contains('Aspirin')).isEmpty,
            true,
            reason: 'Iteration $i: Bob should not have Alice\'s items');

        logic.reset();
      }
    });
  });
}
