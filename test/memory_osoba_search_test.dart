import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

/// Unit tests for [MemoryOsoba.matchesQuery].
///
/// Tests participant search matching behavior:
/// - Order-independent multi-word name search
/// - Delimiter-insensitive birth/insurance number matching (with or without '/')
/// - Trailing and leading whitespace tolerance
/// - Case-insensitive matching
void main() {
  group('MemoryOsoba.matchesQuery', () {
    final person = MemoryOsoba.basic('Václav', 'Havel');
    final personWithSlash = MemoryOsoba.basic('Jan', 'Novák')
      ..cisloPojisteni = '940524/1234';
    final personWithoutSlash = MemoryOsoba.basic('Petr', 'Svoboda')
      ..cisloPojisteni = '9501011234';

    test('matches full and partial names case-insensitively', () {
      expect(person.matchesQuery('václav'), isTrue);
      expect(person.matchesQuery('HAVEL'), isTrue);
      expect(person.matchesQuery('vác'), isTrue);
      expect(person.matchesQuery('Karel'), isFalse);
    });

    test('handles trailing and extra whitespace cleanly', () {
      expect(person.matchesQuery('Havel '), isTrue);
      expect(person.matchesQuery('  Václav   Havel  '), isTrue);
    });

    test('order-independent multi-token matching', () {
      expect(person.matchesQuery('Havel Václav'), isTrue);
      expect(person.matchesQuery('Václav Havel'), isTrue);
      expect(person.matchesQuery('Havel Jiný'), isFalse);
    });

    test('birth number search matches regardless of slash in query or stored data', () {
      // 1. Query without slash matches person stored with slash
      expect(personWithSlash.matchesQuery('9405241234'), isTrue,
          reason: 'Searching 9405241234 should match 940524/1234');

      // 2. Query with slash matches person stored without slash
      expect(personWithoutSlash.matchesQuery('950101/1234'), isTrue,
          reason: 'Searching 950101/1234 should match 9501011234');

      // 3. Partial birth number search works both ways
      expect(personWithSlash.matchesQuery('940524'), isTrue);
      expect(personWithSlash.matchesQuery('1234'), isTrue);
      expect(personWithoutSlash.matchesQuery('950101'), isTrue);
    });

    test('empty or whitespace-only query matches all persons', () {
      expect(person.matchesQuery(''), isTrue);
      expect(person.matchesQuery('   '), isTrue);
    });
  });
}
