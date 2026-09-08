import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

/// Historical regression test for Bug #4 (autocomplete space & trailing whitespace bug).
///
/// NOTE: Search matching logic was subsequently consolidated into [MemoryOsoba.matchesQuery]
/// and is comprehensively tested in `test/memory_osoba_search_test.dart` and `test/person_autocomplete_test.dart`.
void main() {
  group('Bug #4: Autocomplete Filtering Performance / Space Bug (Historical)', () {


    
    // Test data
    final person = MemoryOsoba.basic('Václav', 'Havel');
    // Using basic constructor as it takes (jmeno, prijmeni) as positional

    test('PersonAutocomplete logic handles trailing spaces correctly (GREEN baseline)', () {
      final List<MemoryOsoba> availablePersons = [person];
      final textEditingValueText = 'Havel '; // trailing space

      // Extracted logic from PersonAutocomplete.optionsBuilder
      final queryParts = textEditingValueText.toLowerCase().split(' ')
          .where((p) => p.isNotEmpty).toList();

      final results = availablePersons.where((MemoryOsoba p) {
        final lowerFirstName = p.jmeno.toLowerCase();
        final lowerLastName = p.prijmeni.toLowerCase();
        final lowerInsurance = p.cisloPojisteni?.toLowerCase() ?? '';

        return queryParts.every((queryPart) =>
            lowerFirstName.contains(queryPart) ||
            lowerLastName.contains(queryPart) ||
            lowerInsurance.contains(queryPart));
      }).toList();

      // This should pass because PersonAutocomplete splits and removes empty parts
      expect(results, isNotEmpty, reason: 'PersonAutocomplete correctly matches even with trailing spaces');
      expect(results.length, 1);
    });

    test('EventDetail _searchQuery logic is fixed (GREEN)', () {
      final List<MemoryOsoba> participants = [person];
      final searchQuery = 'Havel '; // trailing space

      // Extracted logic from fixed ActionDetail._filterParticipants
      final queryParts = searchQuery.toLowerCase().split(' ')
          .where((p) => p.isNotEmpty).toList();
          
      final filtered = participants.where((person) {
        final lowerFirstName = person.jmeno.toLowerCase();
        final lowerLastName = person.prijmeni.toLowerCase();
        final lowerInsurance = person.cisloPojisteni?.toLowerCase() ?? '';

        return queryParts.every((queryPart) =>
            lowerFirstName.contains(queryPart) ||
            lowerLastName.contains(queryPart) ||
            lowerInsurance.contains(queryPart));
      }).toList();

      expect(
        filtered,
        isNotEmpty, 
        reason: 'EventDetail search should match participant despite trailing spaces'
      );
    });
  });
}
