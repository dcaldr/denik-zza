import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';
import 'package:denik_zza/screens2/intake_form_improved.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Bug 1: Intake Save Double-Tap Protection', () {
    setUp(() async {
      await HardcodedTestSetup.setupTestData();
    });

    tearDown(() {
      CenterToast.configureForTests();
    });

    testWidgets(
      'Rapid double-tap on "Uložit a přišel" does not trigger false red error toast and marks arrival once',
      (WidgetTester tester) async {
        CenterToast.configureForTests(disableTimers: false);
        final db = DatabaseWrapper.getDatabase();

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewIntakeFormImproved()),
          ),
        );
        await tester.pumpAndSettle();

        // Fill participant fields
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
          'Petr',
        );
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
          'Dvojklik',
        );
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
          '010101/1234',
        );
        await tester.pumpAndSettle();

        // Rapid double tap on "Uložit a přišel" button
        final saveAndArrivedBtn = find.byKey(const Key('IntakeForm_saveAndArrived_button'));
        expect(saveAndArrivedBtn, findsOneWidget);

        await tester.tap(saveAndArrivedBtn);
        await tester.tap(saveAndArrivedBtn);

        await tester.pump(const Duration(milliseconds: 50));

        // Must NOT show false negative error toast
        expect(
          find.textContaining('neuložen'),
          findsNothing,
          reason: 'Double tap must not trigger false "Účastník neuložen" error toast.',
        );

        // Green success toast should be shown
        expect(find.text('Petr Dvojklik přišel'), findsOneWidget);

        // Advance timers so CenterToast auto-dismiss completes cleanly
        await tester.pump(const Duration(seconds: 3));

        // Verify participant is saved and marked as arrived in DB
        final allParticipants = await db.getParticipantsByCurrentEvent();
        final saved = allParticipants.where((p) => p.jmeno == 'Petr' && p.prijmeni == 'Dvojklik');
        expect(saved.length, 1);
        expect(saved.first.prisel, true);
      },
    );
  });
}
