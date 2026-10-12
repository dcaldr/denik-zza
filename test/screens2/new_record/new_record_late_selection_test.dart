import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../setup_templates/hardcoded_setup.dart';

void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  group('Case 3 (NOW FIX): Late Participant Selection in NewRecordPage', () {
    testWidgets(
      'Typing injury details before selecting a participant should preserve text after participant is picked',
      (tester) async {
        final db = DatabaseWrapper.getDatabase();

        // Ensure a test participant exists in current event
        final testPatient = MemoryOsoba.named(
          id: -1,
          jmeno: 'Matěj',
          prijmeni: 'Dvořák',
          datumNarozeni: DateTime(2011, 4, 15),
          cisloPojisteni: '110415/9999',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        final patientId = (await db.addOsobaAndReturnId(testPatient))!;
        testPatient.id = patientId;

        // Medic opens NewRecordPage without a pre-selected participant
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewRecordPage()),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Medic types title, temperature, and description BEFORE selecting participant
        final titleInput = find.byKey(const Key('NewRecordPage_title_input'));
        final tempInput = find.byKey(const Key('NewRecordPage_temperature_input'));
        final descInput = find.byKey(const Key('NewRecordPage_description_input'));

        expect(titleInput, findsOneWidget);
        expect(tempInput, findsOneWidget);
        expect(descInput, findsOneWidget);

        // Attempting to enter clinical details before patient selection
        await tester.enterText(titleInput, 'Tržná rána na předloktí');
        await tester.enterText(tempInput, '36.7');
        await tester.enterText(descInput, 'Pád ze zídky, vymytí Betadine, sterilní krytí');
        await tester.pumpAndSettle();

        // 2. Medic now selects patient via Autocomplete
        final autocompleteField = find.descendant(
          of: find.byKey(const Key('NewRecordPage_participantAutocomplete')),
          matching: find.byType(TextField),
        );
        expect(autocompleteField, findsOneWidget);

        await tester.enterText(autocompleteField, 'Matěj');
        await tester.pumpAndSettle();

        final suggestion = find.text('Matěj Dvořák');
        expect(suggestion, findsWidgets);
        await tester.tap(suggestion.last);
        await tester.pumpAndSettle();

        // 3. EXPECTED CLINICAL BEHAVIOR:
        // Clinical text and temperature MUST be preserved for this newly selected patient!
        // CURRENT BUG (FAIL): _onParticipantSelected unconditionally calls:
        //   _titleController.clear();
        //   _temperatureController.clear();
        //   _descriptionController.clear();
        // and form fields were disabled (enabled: false), wiping/blocking user input!
        expect(find.text('Tržná rána na předloktí'), findsOneWidget,
            reason: 'Title input must not be wiped when participant is chosen');
        expect(find.text('36.7'), findsOneWidget,
            reason: 'Temperature input must not be wiped when participant is chosen');
        expect(find.text('Pád ze zídky, vymytí Betadine, sterilní krytí'), findsOneWidget,
            reason: 'Description input must not be wiped when participant is chosen');
      },
    );
  });
}
