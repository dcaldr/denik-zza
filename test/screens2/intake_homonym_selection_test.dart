import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/intake_form_improved.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';
import '../utils/widget_test_helpers.dart';

void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  group('Case 2: Autocomplete Homonym Participant Disambiguation', () {
    testWidgets('Selecting between two participants with identical names strictly binds selected person by ID', (tester) async {
      final db = DatabaseWrapper.getDatabase();

      // Create two participants with identical names but different birthdates, IDs, and insurance numbers
      final person1 = MemoryOsoba.named(
        id: -1,
        jmeno: 'Jan',
        prijmeni: 'Novák',
        datumNarozeni: DateTime(2010, 5, 12),
        cisloPojisteni: '100512/1234',
        zpusobilost: true,
        bezinfekcnost: true,
      )..prisel = false;
      final person2 = MemoryOsoba.named(
        id: -1,
        jmeno: 'Jan',
        prijmeni: 'Novák',
        datumNarozeni: DateTime(2012, 8, 24),
        cisloPojisteni: '120824/5678',
        zpusobilost: true,
        bezinfekcnost: true,
      )..prisel = false;

      final id1 = (await db.addOsobaAndReturnId(person1))!;
      final id2 = (await db.addOsobaAndReturnId(person2))!;
      person1.id = id1;
      person2.id = id2;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: NewIntakeFormImproved()),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('IntakeForm_personSearch_input')));

      // Type "Jan" to trigger autocomplete suggestions
      final searchInput = find.byKey(const Key('IntakeForm_personSearch_input'));
      await tester.enterText(searchInput, 'Jan');
      await tester.pumpAndSettle();

      // Find the second homonym suggestion (Person 2 with ID id2 and birthdate 24.08.2012)
      final subtitleFinder2 = find.textContaining('24.08.2012 | ID: $id2');
      expect(subtitleFinder2, findsOneWidget);

      await tester.tap(subtitleFinder2);
      await tester.pumpAndSettle();

      // Verify that the form loaded Person 2's specific insurance number and birth date
      final insuranceInput = find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input'));
      expect(tester.widget<TextFormField>(insuranceInput).controller?.text, '120824/5678');

      // Save and mark as arrived in intake
      final saveAndArrivedBtn = find.byKey(const Key('IntakeForm_saveAndArrived_button'));
      expect(saveAndArrivedBtn, findsOneWidget);
      await tester.tap(saveAndArrivedBtn);
      await tester.pumpAndSettle();

      // Verify DB state: Person 2 is marked as arrived, Person 1 is untouched
      final allPersons = await db.getParticipantsByCurrentEvent();
      final freshPerson1 = allPersons.firstWhere((p) => p.id == id1);
      final freshPerson2 = allPersons.firstWhere((p) => p.id == id2);

      expect(freshPerson2.prisel, isTrue, reason: 'Person 2 (id: $id2) should be updated to arrived');
      expect(freshPerson1.prisel, isFalse, reason: 'Person 1 (id: $id1) must remain untouched');
    });
  });
}
