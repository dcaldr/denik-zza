import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

void main() {
  group('MemoryOsoba birthday and age calculations', () {
    test('calculateAge calculates correct age before and after birthday', () {
      final person = MemoryOsoba.named(
        id: 1,
        jmeno: 'Jan',
        prijmeni: 'Novák',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2010, 5, 15),
      );

      // Same year, before birthday
      expect(person.calculateAge(DateTime(2026, 5, 14)), 15);
      // On birthday
      expect(person.calculateAge(DateTime(2026, 5, 15)), 16);
      // After birthday
      expect(person.calculateAge(DateTime(2026, 5, 16)), 16);
      // Later month
      expect(person.calculateAge(DateTime(2026, 12, 31)), 16);
    });

    test('calculateAge returns null when datumNarozeni is null', () {
      final person = MemoryOsoba.named(
        id: 2,
        jmeno: 'Petr',
        prijmeni: 'Svoboda',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: null,
      );

      expect(person.calculateAge(DateTime(2026, 5, 15)), isNull);
      expect(person.age, isNull);
    });

    test('hasBirthdayOn detects birthday correctly', () {
      final person = MemoryOsoba.named(
        id: 3,
        jmeno: 'Eva',
        prijmeni: 'Dvořáková',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2012, 9, 9),
      );

      expect(person.hasBirthdayOn(DateTime(2026, 9, 9)), isTrue);
      expect(person.hasBirthdayOn(DateTime(2025, 9, 9)), isTrue);
      expect(person.hasBirthdayOn(DateTime(2026, 9, 8)), isFalse);
      expect(person.hasBirthdayOn(DateTime(2026, 9, 10)), isFalse);
      expect(person.hasBirthdayOn(DateTime(2026, 8, 9)), isFalse);
    });

    test('hasBirthdayToday uses DateTime.now()', () {
      final now = DateTime.now();
      final personToday = MemoryOsoba.named(
        id: 4,
        jmeno: 'Marie',
        prijmeni: 'Nováková',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2014, now.month, now.day),
      );
      final personOther = MemoryOsoba.named(
        id: 5,
        jmeno: 'Tomáš',
        prijmeni: 'Marný',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2014, (now.month % 12) + 1, now.day),
      );

      expect(personToday.hasBirthdayToday, isTrue);
      expect(personOther.hasBirthdayToday, isFalse);
    });

    test('hasBirthdayOn handles leap year birthdates on Feb 29', () {
      final leapPerson = MemoryOsoba.named(
        id: 6,
        jmeno: 'Leap',
        prijmeni: 'Year',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2000, 2, 29),
      );

      // In leap year (2024) on Feb 29
      expect(leapPerson.hasBirthdayOn(DateTime(2024, 2, 29)), isTrue);
      // In leap year on Feb 28
      expect(leapPerson.hasBirthdayOn(DateTime(2024, 2, 28)), isFalse);
      // In non-leap year (2025) on Feb 28
      expect(leapPerson.hasBirthdayOn(DateTime(2025, 2, 28)), isFalse);
    });
  });
}
