import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/intake_form_improved.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Bug 2: Intake Autocomplete Re-sync on Cancel Discard', () {
    setUp(() async {
      await HardcodedTestSetup.setupTestData();
    });

    testWidgets(
      'Cancelling person switch in discard dialog retains active person in form AND restores active person name in autocomplete input',
      (WidgetTester tester) async {
        final db = DatabaseWrapper.getDatabase();

        // Create two participants in the current event
        final personA = MemoryOsoba.named(
          id: -1,
          jmeno: 'Jan',
          prijmeni: 'Novák',
          cisloPojisteni: '110101/1111',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        final personB = MemoryOsoba.named(
          id: -1,
          jmeno: 'Petr',
          prijmeni: 'Svoboda',
          cisloPojisteni: '120202/2222',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        final idA = (await db.addOsobaAndReturnId(personA))!;
        final idB = (await db.addOsobaAndReturnId(personB))!;
        personA.id = idA;
        personB.id = idB;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewIntakeFormImproved()),
          ),
        );
        await tester.pumpAndSettle();

        // Search for and select Person A in autocomplete
        final searchInput = find.byKey(const Key('IntakeForm_personSearch_input'));
        expect(searchInput, findsOneWidget);

        await tester.enterText(searchInput, 'Jan');
        await tester.pumpAndSettle();

        // Tap Person A suggestion in the dropdown
        final suggestionA = find.text('Jan Novák');
        expect(suggestionA, findsWidgets);
        await tester.tap(suggestionA.last);
        await tester.pumpAndSettle();

        // Verify Person A is loaded in the form and in autocomplete search field
        expect(
          tester.widget<TextField>(searchInput).controller?.text,
          'Jan Novák',
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is TextField && w.controller?.text == 'Novák',
          ),
          findsOneWidget,
        );

        // Edit a field in the form to make it dirty (e.g. note or parent phone)
        final phoneInput = find.byKey(const Key('ParticipantRegistrationForm_telefonRodice_input'));
        await tester.enterText(phoneInput, '+420777123456');
        await tester.pumpAndSettle();

        // Now select Person B from autocomplete
        await tester.enterText(searchInput, 'Petr');
        await tester.pumpAndSettle();

        final suggestionB = find.text('Petr Svoboda');
        expect(suggestionB, findsWidgets);
        await tester.tap(suggestionB.last);
        await tester.pumpAndSettle();

        // Discard confirmation dialog must appear
        expect(find.text('Přepnout účastníka?'), findsOneWidget);

        // User chooses "Zrušit" to keep current edits
        final cancelBtn = find.text('Zrušit');
        expect(cancelBtn, findsOneWidget);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();

        // Dialog closes
        expect(find.text('Přepnout účastníka?'), findsNothing);

        // Form must STILL have Jan Novák and the edited telephone
        expect(
          find.byWidgetPredicate(
            (w) => w is TextField && w.controller?.text == 'Novák',
          ),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is TextField && w.controller?.text == '+420777123456',
          ),
          findsOneWidget,
        );

        // CRITICAL BUG 2 FIX: Search field must NOT remain on "Petr" or blank, it must display active person "Jan Novák"
        final restoredSearchInput = find.byKey(const Key('IntakeForm_personSearch_input'));
        expect(
          tester.widget<TextField>(restoredSearchInput).controller?.text,
          'Jan Novák',
        );
      },
    );
  });
}
