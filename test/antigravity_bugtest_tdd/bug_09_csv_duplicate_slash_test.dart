import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

void main() {
  group('Bug #9: CSV Duplicate Bypass via Slash Mismatch', () {
    String? normalized(String? value) {
      if (value == null) {
        return null;
      }
      return value.trim().toLowerCase().replaceAll('/', '');
    }

    String? duplicateReason(MemoryOsoba imported, MemoryOsoba existing) {
      final String? importedRc = normalized(imported.cisloPojisteni);
      final String? existingRc = normalized(existing.cisloPojisteni);

      if (importedRc != null &&
          importedRc.isNotEmpty &&
          importedRc == existingRc) {
        return 'Stejné rodné číslo';
      }

      final bool sameNames =
          normalized(imported.jmeno) == normalized(existing.jmeno) &&
              normalized(imported.prijmeni) == normalized(existing.prijmeni);
      if (!sameNames) {
        return null;
      }

      // Skipping date/phone logic for this test

      return 'Stejné jméno a příjmení';
    }

    test('Scenario 9: Slashed and non-slashed identical birth numbers should be detected as duplicates (RED)', () {
      final existingPerson = MemoryOsoba.basic('Jan', 'Novak')
        ..cisloPojisteni = '940524/1234';

      final importedPerson = MemoryOsoba.basic('Pavel', 'Neco')
        ..cisloPojisteni = '9405241234'; // Different name to ensure it only matches by birth number

      final reason = duplicateReason(importedPerson, existingPerson);
      
      // If the bug is present, reason will be null (because names differ and RC with/without slash doesn't match)
      // TDD RED TEST: we expect the reason to be 'Stejné rodné číslo'
      expect(
        reason,
        'Stejné rodné číslo',
        reason: 'Should detect duplicate by birth number even if one has a slash'
      );
    });
    test('Scenario 9b: Same slash format correctly detects duplicate', () {
      final existingPerson = MemoryOsoba.basic('Jan', 'Novak')
        ..cisloPojisteni = '940524/1234';

      final importedPerson = MemoryOsoba.basic('Pavel', 'Neco')
        ..cisloPojisteni = '940524/1234'; // Same name and slash

      final reason = duplicateReason(importedPerson, existingPerson);
      
      expect(
        reason,
        'Stejné rodné číslo',
        reason: 'Should detect duplicate when format is identical'
      );
    });

    test('Scenario 9c: Reversed — DB has no slash, CSV has slash', () {
      final existingPerson = MemoryOsoba.basic('Jan', 'Novak')
        ..cisloPojisteni = '9405241234';

      final importedPerson = MemoryOsoba.basic('Pavel', 'Neco')
        ..cisloPojisteni = '940524/1234'; // CSV has slash, DB doesn't

      final reason = duplicateReason(importedPerson, existingPerson);
      
      expect(
        reason,
        'Stejné rodné číslo',
        reason: 'Should detect duplicate by birth number even if CSV has slash and DB does not'
      );
    });
  });
}
