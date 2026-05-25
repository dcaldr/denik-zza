import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Bug #11: Medication Data Accumulation & Detail Discard', () {
    test('Scenario 11: MemoryLekLogic.fetchData discards dosage information (RED)', () async {
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      
      // 1. Create a person
      final person = MemoryOsoba.basic('Jan', 'Lekavy');
      final pId = await db.addOsobaAndReturnId(person);

      // 2. Add a medication with dosage
      final lek = MemoryLek.fullNamed(
        nazev: 'Brufen',
        popisDavkovani: '1-0-1',
        idOsoby: pId!,
        id: null,
      );
      await db.addLek(lek);

      // 3. Use MemoryLekLogic to fetch data
      final logic = MemoryLekLogic();
      await logic.fetchData(pId);

      // 4. Verify that items contain BOTH the name and the dosage
      // Currently, it only adds `e.nazev`, so the dosage is lost.
      // If we expect the UI to show "Brufen (1-0-1)", it should contain both.
      
      expect(logic.items.length, 1, reason: 'Should have 1 medication');
      
      // TDD RED TEST: this will fail because items currently contains only "Brufen"
      expect(
        logic.items.first,
        'Brufen (1-0-1)',
        reason: 'The fetched item string should include the dosage so it can be parsed correctly later'
      );
    });
  });
}
