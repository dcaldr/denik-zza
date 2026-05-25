import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/intake_form_improved.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Bug #12: Intake Form Double-Tap', () {
    testWidgets('Scenario 12a: Two rapid saves create duplicate participants (RED)', (WidgetTester tester) async {
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();

      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: NewIntakeFormImproved()),
      ));
      await tester.pumpAndSettle();

      // Enter data to validate the form
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')), 'Rychlý');
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')), 'Klikac');
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')), '990101/1234');
      await tester.pumpAndSettle();

      // Tap save twice rapidly
      final saveButton = find.byKey(const Key('IntakeBottomRow_save_button'));
      await tester.tap(saveButton);
      await tester.tap(saveButton); // Second tap before navigation/async completion
      
      await tester.pumpAndSettle();

      // Verify how many participants with this name exist
      final allOsoby = await db.getParticipantsByCurrentEvent();
      final added = allOsoby.where((o) => o.jmeno == 'Rychlý' && o.prijmeni == 'Klikac').toList();

      // TDD RED TEST: This expects only 1 participant. Currently it fails because 2 are created.
      expect(
        added.length, 
        1, 
        reason: 'Rapid double-tap should only create 1 participant. Current behavior creates 2 (or more).'
      );
    });
  });
}
