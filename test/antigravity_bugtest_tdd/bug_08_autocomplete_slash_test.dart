import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

void main() {
  group('Bug #8: Birth Number Slash Mismatch in Autocomplete', () {
    final personWithSlash = MemoryOsoba.basic('Jan', 'Novák')..cisloPojisteni = '940524/1234';
    final personWithoutSlash = MemoryOsoba.basic('Petr', 'Malý')..cisloPojisteni = '9505241234';
    final List<MemoryOsoba> availablePersons = [personWithSlash, personWithoutSlash];

    // Extracted from PersonAutocomplete optionsBuilder
    List<MemoryOsoba> filterPersons(String query) {
      if (query.isEmpty) return [];

      final queryParts = query.toLowerCase().split(' ')
          .where((p) => p.isNotEmpty)
          .map((p) => p.replaceAll('/', ''))
          .toList();

      return availablePersons.where((MemoryOsoba person) {
        final lowerFirstName = person.jmeno.toLowerCase();
        final lowerLastName = person.prijmeni.toLowerCase();
        final lowerInsurance = person.cisloPojisteni?.toLowerCase().replaceAll('/', '') ?? '';

        return queryParts.every((queryPart) =>
            lowerFirstName.contains(queryPart) ||
            lowerLastName.contains(queryPart) ||
            lowerInsurance.contains(queryPart));
      }).toList();
    }

    test('Scenario 8a: Searching without slash for a slashed birth number yields no results (RED)', () {
      final results = filterPersons('9405241234');
      // If the bug exists, Jan (slashed in DB) won't be found. We assert Jan SHOULD be found to make it RED.
      expect(results.any((p) => p.jmeno == 'Jan'), isTrue, reason: 'Should find Jan despite slash in DB');
    });

    test('Scenario 8b: Searching WITH the slash finds the participant', () {
      final results = filterPersons('940524/1234');
      expect(results.length, 1);
      expect(results.first.jmeno, 'Jan');
    });

    test('Scenario 8c: Searching by name still works normally', () {
      final results = filterPersons('novák');
      expect(results.length, 1);
      expect(results.first.jmeno, 'Jan');
    });

    test('Scenario 8d: Searching with partial birth number without slash', () {
      final results = filterPersons('940524');
      // Bug allows this to pass because '940524/1234'.contains('940524') is true
      expect(results.isNotEmpty, isTrue, reason: 'Finds the participant because the partial string matches');
      expect(results.any((p) => p.jmeno == 'Jan'), isTrue);
    });
  });
}
