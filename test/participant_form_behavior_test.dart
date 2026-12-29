import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:drift/drift.dart';
import 'utils/base_test_widget.dart';

/// Tests for ParticipantRegistrationForm behavior:
/// - Form clearing after successful submit
/// - Validation errors prevent clearing
/// - Multiple people entry flow
/// - DB verification after submit
void main() {
  late AppDatabase database;

  // Use taller surface to fit entire form without scrolling
  const testSurfaceSize = Size(1200, 1000);

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() async {
    database = AppDatabase.testInMemory();
    DatabaseWrapper.useTestDriftDatabase(database);

    final eventId = await database.addZzaAction(ZzaActionsCompanion(
      actionTitle: const Value('Test Event'),
      actionDescription: const Value('Test'),
      dateFrom: Value(DateTime.now()),
      dateTo: Value(DateTime.now().add(const Duration(days: 7))),
    ));

    await database.updateCache(CacheCompanion(
      id: const Value(1),
      currentActionID: Value(eventId),
    ));
  });

  tearDown(() async {
  });

  group('Form Validation', () {
    testWidgets('renders required marker for required fields (Jméno * (povinné), Příjmení * (povinné))',
        (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jméno * (povinné)'), findsOneWidget);
      expect(find.text('Příjmení * (povinné)'), findsOneWidget);
      expect(find.text('Číslo Pojištěnce'), findsOneWidget);
    });

    testWidgets('empty Jméno shows error and prevents submit', (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Testovic',
      );

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jméno je povinné pole'), findsOneWidget);
      expect(await database.getAllParticipants(), isEmpty);
    });

    testWidgets('empty Příjmení shows error and prevents submit',
        (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Test',
      );

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Příjmení je povinné pole'), findsOneWidget);
      expect(await database.getAllParticipants(), isEmpty);
    });

    testWidgets('both fields empty shows both errors', (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jméno je povinné pole'), findsOneWidget);
      expect(find.text('Příjmení je povinné pole'), findsOneWidget);
      expect(await database.getAllParticipants(), isEmpty);
    });
  });

  group('Successful Submit + DB Verification', () {
    testWidgets('valid data saves to DB and clears form', (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Jan',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Novák',
      );

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      final participants = await database.getAllParticipants();
      expect(participants.length, 1);
      expect(participants.first.firstName, 'Jan');
      expect(participants.first.lastName, 'Novák');

      // Verify form cleared
      final jmenoField = tester.widget<TextFormField>(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
      );
      expect(jmenoField.controller?.text, isEmpty);
    });

    testWidgets('success snackbar shown after save', (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Marie',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Svobodová',
      );

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pump();

      expect(find.text('Marie Svobodová byl úspěšně přidán'), findsOneWidget);
    });
  });

  group('Multiple People Entry', () {
    testWidgets('can add multiple people sequentially', (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      // Add first person
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Petr',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Černý',
      );
      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();
      // Verify inline success message (immediate, no occlusion)
      expect(find.text('Petr Černý byl úspěšně přidán'), findsOneWidget);
      await tester.pumpAndSettle();

      var participants = await database.getAllParticipants();
      expect(participants.length, 1);
      expect(participants.first.firstName, 'Petr');

      // Add second person (form should be cleared)
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Eva',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Bílá',
      );
      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      participants = await database.getAllParticipants();
      expect(participants.length, 2);
      expect(
          participants.map((p) => p.firstName), containsAll(['Petr', 'Eva']));
    });
  });

  group('Autocomplete Logic', () {
    testWidgets('safety guard: existing gender selection is NOT overridden by RC and saves correctly',
        (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Jan',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Novák',
      );

      // 1. Manually select "Muž" (Male)
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_pohlavi_input')),
        'Muž',
      );
      await tester.pumpAndSettle();

      // 2. Enter Female RC (855512/0006 -> Female)
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
        '855512/0006',
      );
      await tester.pumpAndSettle();

      // 3. Assert Gender is STILL visible as "Muž" and persists to DB on submit
      expect(find.text('Muž'), findsOneWidget,
          reason: 'Existing gender selection should be protected from autofill');

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      final participants = await database.getAllParticipants();
      expect(participants.single.gender, 1);
    });

    testWidgets('preservation: manual change after autofill is preserved and saved to DB',
        (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Eva',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Nováková',
      );

      // 1. Enter Female RC (855512/0006) into EMPTY form -> autofills "Žena"
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
        '855512/0006',
      );
      await tester.pumpAndSettle();
      expect(find.text('Žena'), findsOneWidget,
          reason: 'Should autofill Female for this RC');

      // 2. Manually Override to "Muž"
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_pohlavi_input')),
        'Muž',
      );
      await tester.pumpAndSettle();
      expect(find.text('Muž'), findsOneWidget,
          reason: 'Manual override should persist');

      // 3. Submit and verify DB saved the overridden gender
      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      final participants = await database.getAllParticipants();
      expect(participants.single.gender, 1);
    });

    testWidgets(
        'gender shortcut and backspace: typing "1" expands to "Muž", Backspace deletes cleanly without snapback, and retyping "2" saves Female to DB',
        (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Klara',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Svobodová',
      );

      final pohlaviFinder =
          find.byKey(const Key('ParticipantRegistrationForm_pohlavi_input'));

      // 1. Type '1' -> autocompletes to 'Muž'
      await tester.enterText(pohlaviFinder, '1');
      await tester.pump();
      expect(find.text('Muž'), findsOneWidget);

      // 2. Backspace 'Muž' -> 'Mu' -> 'M' -> '' without snapping back to 'Muž'
      await tester.enterText(pohlaviFinder, 'Mu');
      await tester.pump();
      expect(find.text('Mu'), findsOneWidget);
      expect(find.text('Muž'), findsNothing);

      await tester.enterText(pohlaviFinder, 'M');
      await tester.pump();
      expect(
        find.text('M'),
        findsOneWidget,
        reason: 'Deleting down to "M" must not re-trigger autocomplete to "Muž"',
      );
      expect(find.text('Muž'), findsNothing);

      await tester.enterText(pohlaviFinder, '');
      await tester.pump();
      expect(find.text('M'), findsNothing);

      // 3. Type '2' -> autocompletes to 'Žena' and saves to DB
      await tester.enterText(pohlaviFinder, '2');
      await tester.pump();
      expect(find.text('Žena'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      final participants = await database.getAllParticipants();
      expect(participants.single.gender, 2);
    });

    testWidgets(
        'gender letter typing: typing "m" expands to "Muž" and continuing to type "u" and "ž" does not produce "Mužuž" and saves Male to DB',
        (tester) async {
      await tester.binding.setSurfaceSize(testSurfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const BaseTestWidget(child: ParticipantRegistrationForm()),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
        'Karel',
      );
      await tester.enterText(
        find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
        'Čapek',
      );

      final pohlaviFinder =
          find.byKey(const Key('ParticipantRegistrationForm_pohlavi_input'));

      await tester.enterText(pohlaviFinder, 'm');
      await tester.pump();
      expect(find.text('Muž'), findsOneWidget);

      // User didn't notice autocomplete and continues typing 'u' -> 'Mužu'
      await tester.enterText(pohlaviFinder, 'Mužu');
      await tester.pump();
      expect(find.text('Muž'), findsOneWidget);
      expect(find.text('Mužu'), findsNothing);

      // User continues typing 'ž' -> 'Mužž'
      await tester.enterText(pohlaviFinder, 'Mužž');
      await tester.pump();
      expect(find.text('Muž'), findsOneWidget);

      // Submit and verify DB saved Male (1)
      await tester.tap(
        find.byKey(const Key('ParticipantRegistrationForm_submit_button')),
      );
      await tester.pumpAndSettle();

      final participants = await database.getAllParticipants();
      expect(participants.single.gender, 1);
    });
  });
}
