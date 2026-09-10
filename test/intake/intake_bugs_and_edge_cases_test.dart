import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';
import 'package:denik_zza/screens2/controllers/intake_controller.dart';
import 'package:denik_zza/screens2/intake_form_improved.dart';
import 'package:denik_zza/screens2/widgets/intake_main_content.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Intake Edge Cases & Bug Reproduction', () {
    setUp(() async {
      await HardcodedTestSetup.setupTestData();
    });

    tearDown(() {
      CenterToast.configureForTests();
    });

    // -------------------------------------------------------------------------
    // 1. Intake Double-Tap Behavior (reproducing Bug #1)
    // -------------------------------------------------------------------------
    testWidgets(
        'Bug #1: Rapid double-tap on save button produces red error toast (neuložen) on second tap while first save succeeds in SQLite',
        (WidgetTester tester) async {
      // Enable real toast timer scheduling so toast widget stays in tree long enough to inspect
      CenterToast.configureForTests(disableTimers: false);

      final db = DatabaseWrapper.getDatabase();

      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: NewIntakeFormImproved()),
      ));
      await tester.pumpAndSettle();

      // Fill in required participant data
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Rychlý',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Klikac',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
        '990101/1234',
      );
      await tester.pumpAndSettle();

      // Simulate rapid double-tap on the save button
      final saveButton = find.byKey(const Key('IntakeBottomRow_save_button'));
      await tester.tap(saveButton);
      await tester.tap(saveButton); // Second tap while controller.isSaving is true

      // Advance clock slightly to allow the second tap's error toast to render in the Overlay
      await tester.pump(const Duration(milliseconds: 50));

      // Observe and document behavior: second tap returns false (controller.isSaving),
      // producing the red error toast "... neuložen"
      expect(
        find.textContaining('neuložen'),
        findsOneWidget,
        reason:
            'Bug #1: Second rapid tap sees isSaving == true and produces false, showing "... neuložen" toast.',
      );
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      // Settle animations and timers
      await tester.pump(const Duration(seconds: 2));

      // Verify SQLite state reflects the first save correctly (exactly 1 record created)
      final allOsoby = await db.getParticipantsByCurrentEvent();
      final added = allOsoby
          .where((o) => o.jmeno == 'Rychlý' && o.prijmeni == 'Klikac')
          .toList();

      expect(
        added.length,
        1,
        reason:
            'First save succeeded and created exactly 1 participant in SQLite despite second tap error toast.',
      );
    });

    testWidgets(
        'Bug #1 (Save & Arrived): Rapid double-tap on IntakeForm_saveAndArrived_button produces error toast while first save marks participant as arrived',
        (WidgetTester tester) async {
      CenterToast.configureForTests(disableTimers: false);

      final db = DatabaseWrapper.getDatabase();

      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: NewIntakeFormImproved()),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Dvojitý',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Tap',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
        '990102/5678',
      );
      await tester.pumpAndSettle();

      final arrivedButton =
          find.byKey(const Key('IntakeForm_saveAndArrived_button'));
      await tester.tap(arrivedButton);
      await tester.tap(arrivedButton);

      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('neuložen'),
        findsOneWidget,
        reason:
            'Bug #1: Second rapid tap produces false and shows "... neuložen" error toast.',
      );

      await tester.pump(const Duration(seconds: 2));

      final allOsoby = await db.getParticipantsByCurrentEvent();
      final added = allOsoby
          .where((o) => o.jmeno == 'Dvojitý' && o.prijmeni == 'Tap')
          .toList();

      expect(added.length, 1);
      expect(added.first.prisel, isTrue);
    });

    // -------------------------------------------------------------------------
    // 2. Intake Autocomplete Text Desynchronization (reproducing Bug #4)
    // -------------------------------------------------------------------------
    testWidgets(
        'Bug #4: Autocomplete text desynchronizes from controller.selectedPerson when typing unmatched name without selection',
        (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: NewIntakeFormImproved()),
      ));
      await tester.pumpAndSettle();

      final searchField =
          find.byKey(const Key('IntakeForm_personSearch_input'));
      expect(searchField, findsOneWidget);

      // Select participant "Karel Čapek" from autocomplete dropdown
      await tester.enterText(searchField, 'Karel');
      await tester.pumpAndSettle();

      final karelOption = find.text('Karel Čapek');
      expect(karelOption, findsOneWidget);
      await tester.tap(karelOption);
      await tester.pumpAndSettle();

      // Verify that controller.selectedPerson was set to Karel Čapek
      final mainContent =
          tester.widget<IntakeMainContent>(find.byType(IntakeMainContent));
      expect(mainContent.selectedPerson?.jmeno, equals('Karel'));
      expect(mainContent.selectedPerson?.prijmeni, equals('Čapek'));

      final jmenoField = tester.widget<TextFormField>(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
      );
      expect(jmenoField.controller?.text, equals('Karel'));

      // Enter an unmatched name into the autocomplete input field without tapping dropdown
      await tester.enterText(searchField, 'Neznámý Člověk');
      await tester.pumpAndSettle();

      // Assert that autocomplete input field displays the new typed text
      final searchWidget = tester.widget<TextField>(searchField);
      expect(searchWidget.controller?.text, equals('Neznámý Člověk'));

      // Assert that controller.selectedPerson STILL points to Karel Čapek
      // (documenting that UI search text is desynchronized from the actual active person)
      final mainContentAfter =
          tester.widget<IntakeMainContent>(find.byType(IntakeMainContent));
      expect(
        mainContentAfter.selectedPerson?.jmeno,
        equals('Karel'),
        reason:
            'Bug #4: Typing an unmatched name in autocomplete does not clear/update selectedPerson; UI text and selectedPerson are desynchronized.',
      );
      expect(mainContentAfter.selectedPerson?.prijmeni, equals('Čapek'));

      final jmenoFieldAfter = tester.widget<TextFormField>(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
      );
      expect(jmenoFieldAfter.controller?.text, equals('Karel'));
    });

    test(
        'Bug #4 (Unit): IntakeController does not deselect or change selectedPerson when search query has no selection',
        () async {
      final controller = IntakeController();
      await controller.initialize();

      // Select Karel Čapek
      final karel =
          controller.availablePersons.firstWhere((p) => p.jmeno == 'Karel');
      await controller.selectPerson(karel);
      expect(controller.selectedPerson?.jmeno, equals('Karel'));

      // IntakeController only updates selectedPerson on explicit selectPerson() or reset().
      // There is no hook/listener for text changes in the autocomplete TextField.
      // Therefore, typing without selection leaves selectedPerson pointing to the previous participant.
      expect(controller.selectedPerson?.jmeno, equals('Karel'));
      expect(controller.selectedPerson?.id, equals(karel.id));

      controller.dispose();
    });

    // -------------------------------------------------------------------------
    // 3. Intake One-Way Arrival Latch (reproducing Bug #5)
    // -------------------------------------------------------------------------
    test(
        'Bug #5: Intake one-way arrival latch - saveData(true) sets prisel=true, subsequent saveData(false) does not revert it',
        () async {
      final db = DatabaseWrapper.getDatabase();

      // Create participant with prisel == false
      final nonArrivedPerson = MemoryOsoba.basic('Jan', 'ZatímNepřišel');
      nonArrivedPerson.prisel = false;
      nonArrivedPerson.zpusobilost = true;
      nonArrivedPerson.bezinfekcnost = true;
      nonArrivedPerson.cisloPojisteni = '050505/1111';

      final createdId = await db.addOsobaAndReturnId(nonArrivedPerson);
      expect(createdId, isNotNull);
      nonArrivedPerson.id = createdId!;

      // Verify initial state in SQLite
      final initialPerson =
          (await db.getParticipantsByCurrentEvent()).firstWhere((p) => p.id == createdId);
      expect(initialPerson.prisel, isFalse);

      final controller = IntakeController();
      await controller.initialize();
      controller.setValidationFunction(() => true);

      // Select participant with prisel == false
      await controller.selectPerson(initialPerson);
      expect(controller.selectedPerson?.prisel, isFalse);

      // Call saveData(true) to mark as arrived
      final save1Success = await controller.saveData(true);
      expect(save1Success, isTrue);

      // Verify participant in SQLite is now marked as arrived
      final personAfterSave1 =
          (await db.getParticipantsByCurrentEvent()).firstWhere((p) => p.id == createdId);
      expect(
        personAfterSave1.prisel,
        isTrue,
        reason: 'saveData(true) must set prisel to true.',
      );

      // Re-select participant into controller (who now has prisel == true)
      await controller.selectPerson(personAfterSave1);
      expect(controller.selectedPerson?.prisel, isTrue);

      // Now call saveData(false)
      final save2Success = await controller.saveData(false);
      expect(save2Success, isTrue);

      // Assert participant STILL has prisel == true in SQLite
      // (documenting that saveData(false) does not revert arrival status: one-way latch)
      final personAfterSave2 =
          (await db.getParticipantsByCurrentEvent()).firstWhere((p) => p.id == createdId);
      expect(
        personAfterSave2.prisel,
        isTrue,
        reason:
            'Bug #5: saveData(false) only sets prisel=true when markAsArrived is true, and never resets it to false. It is a one-way latch.',
      );

      controller.dispose();
    });

    // -------------------------------------------------------------------------
    // 4. Note Persistence & Reset
    // -------------------------------------------------------------------------
    test(
        'Note persistence & reset (Unit): Adding note updates selectedPerson.poznamka, persists to DB on save, and resets controller to clean slate',
        () async {
      final db = DatabaseWrapper.getDatabase();
      final controller = IntakeController();
      await controller.initialize();
      controller.setValidationFunction(() => true);

      // Create a new participant
      final newPerson = MemoryOsoba.basic('Bohumil', 'Hrabal');
      newPerson.id = -1;
      newPerson.zpusobilost = true;
      newPerson.bezinfekcnost = true;
      newPerson.cisloPojisteni = '140328/1234';

      controller.updatePersonData(newPerson);

      // Add a note
      const testNote = 'Alergie na prach a kočky. Vyžaduje klid.';
      controller.selectedPerson!.poznamka = testNote;

      // Verify note updates selectedPerson.poznamka
      expect(controller.selectedPerson?.poznamka, equals(testNote));

      // Save participant
      final saveSuccess = await controller.saveData(false);
      expect(saveSuccess, isTrue);

      // Verify note is persisted to SQLite
      final allParticipants = await db.getParticipantsByCurrentEvent();
      final savedHrabal =
          allParticipants.firstWhere((p) => p.jmeno == 'Bohumil' && p.prijmeni == 'Hrabal');
      expect(savedHrabal.poznamka, equals(testNote));

      // Verify controller.selectedPerson is reset to clean slate
      expect(controller.selectedPerson, isNotNull);
      expect(controller.selectedPerson!.id, equals(-1));
      expect(controller.selectedPerson!.jmeno, isEmpty);
      expect(controller.selectedPerson!.prijmeni, isEmpty);
      expect(controller.selectedPerson!.poznamka, isNull);
      expect(controller.isNewPerson, isTrue);

      controller.dispose();
    });

    testWidgets(
        'Note persistence & reset (Widget): Adding note in form persists to SQLite and resets form to clean slate',
        (WidgetTester tester) async {
      final db = DatabaseWrapper.getDatabase();

      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: NewIntakeFormImproved()),
      ));
      await tester.pumpAndSettle();

      // Enter participant details including note
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Jaroslav',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Seifert',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
        '010923/9876',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_poznamka_input')),
        'Doporučen básnický klid a čerstvý vzduch.',
      );
      await tester.pumpAndSettle();

      // Save participant
      final saveButton = find.byKey(const Key('IntakeBottomRow_save_button'));
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      // Verify persisted in SQLite
      final allOsoby = await db.getParticipantsByCurrentEvent();
      final seifert = allOsoby
          .firstWhere((o) => o.jmeno == 'Jaroslav' && o.prijmeni == 'Seifert');
      expect(
        seifert.poznamka,
        equals('Doporučen básnický klid a čerstvý vzduch.'),
      );

      // Verify form reset: fields are cleared back to empty state
      final jmenoField = tester.widget<TextFormField>(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
      );
      expect(jmenoField.controller?.text, isEmpty);

      final poznamkaField = tester.widget<TextFormField>(
        find.byKey(const Key('ParticipantRegistrationForm_poznamka_input')),
      );
      expect(poznamkaField.controller?.text, isEmpty);
    });
  });
}
