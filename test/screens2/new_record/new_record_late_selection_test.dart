import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_history_section.dart';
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

    testWidgets(
      'Switching participant with unsaved changes: transfer action keeps text for new person',
      (tester) async {
        final db = DatabaseWrapper.getDatabase();
        final p1 = MemoryOsoba.named(
          id: -1,
          jmeno: 'Honza',
          prijmeni: 'Novák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        final p2 = MemoryOsoba.named(
          id: -1,
          jmeno: 'Matěj',
          prijmeni: 'Dvořák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        p1.id = (await db.addOsobaAndReturnId(p1))!;
        p2.id = (await db.addOsobaAndReturnId(p2))!;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: NewRecordPage(participant: p1)),
          ),
        );
        await tester.pumpAndSettle();

        // Type clinical text
        final titleInput = find.byKey(const Key('NewRecordPage_title_input'));
        await tester.enterText(titleInput, 'Vymknutý kotník');
        await tester.pumpAndSettle();

        // Switch to Matěj
        final autocompleteField = find.descendant(
          of: find.byKey(const Key('NewRecordPage_participantAutocomplete')),
          matching: find.byType(TextField),
        );
        await tester.enterText(autocompleteField, 'Matěj');
        await tester.pumpAndSettle();

        final suggestion = find.text('Matěj Dvořák');
        await tester.tap(suggestion.last);
        await tester.pumpAndSettle();

        // Dialog pops up -> Tap Transfer button
        final transferBtn = find.byKey(const Key('switch_dialog_transfer_button'));
        expect(transferBtn, findsOneWidget);
        await tester.tap(transferBtn);
        await tester.pumpAndSettle();

        // Verify text remained
        expect(find.text('Vymknutý kotník'), findsOneWidget);
      },
    );

    testWidgets(
      'Switching participant with unsaved changes: discard action clears form for new person',
      (tester) async {
        final db = DatabaseWrapper.getDatabase();
        final p1 = MemoryOsoba.named(
          id: -1,
          jmeno: 'Honza',
          prijmeni: 'Novák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        final p2 = MemoryOsoba.named(
          id: -1,
          jmeno: 'Matěj',
          prijmeni: 'Dvořák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        p1.id = (await db.addOsobaAndReturnId(p1))!;
        p2.id = (await db.addOsobaAndReturnId(p2))!;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: NewRecordPage(participant: p1)),
          ),
        );
        await tester.pumpAndSettle();

        // Type clinical text
        final titleInput = find.byKey(const Key('NewRecordPage_title_input'));
        await tester.enterText(titleInput, 'Popálenina 1. stupně');
        await tester.pumpAndSettle();

        // Switch to Matěj
        final autocompleteField = find.descendant(
          of: find.byKey(const Key('NewRecordPage_participantAutocomplete')),
          matching: find.byType(TextField),
        );
        await tester.enterText(autocompleteField, 'Matěj');
        await tester.pumpAndSettle();

        final suggestion = find.text('Matěj Dvořák');
        await tester.tap(suggestion.last);
        await tester.pumpAndSettle();

        // Dialog pops up -> Tap Discard button
        final discardBtn = find.byKey(const Key('switch_dialog_discard_button'));
        expect(discardBtn, findsOneWidget);
        await tester.tap(discardBtn);
        await tester.pumpAndSettle();

        // Verify text was cleared
        expect(find.text('Popálenina 1. stupně'), findsNothing);
      },
    );

    testWidgets(
      'Switching participant with unsaved changes: cancel action keeps original participant and text',
      (tester) async {
        final db = DatabaseWrapper.getDatabase();
        final p1 = MemoryOsoba.named(
          id: -1,
          jmeno: 'Honza',
          prijmeni: 'Novák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        final p2 = MemoryOsoba.named(
          id: -1,
          jmeno: 'Matěj',
          prijmeni: 'Dvořák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        p1.id = (await db.addOsobaAndReturnId(p1))!;
        p2.id = (await db.addOsobaAndReturnId(p2))!;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: NewRecordPage(participant: p1)),
          ),
        );
        await tester.pumpAndSettle();

        // Type clinical text
        final titleInput = find.byKey(const Key('NewRecordPage_title_input'));
        await tester.enterText(titleInput, 'Tržná rána');
        await tester.pumpAndSettle();

        // Switch to Matěj
        final autocompleteField = find.descendant(
          of: find.byKey(const Key('NewRecordPage_participantAutocomplete')),
          matching: find.byType(TextField),
        );
        await tester.enterText(autocompleteField, 'Matěj');
        await tester.pumpAndSettle();

        final suggestion = find.text('Matěj Dvořák');
        await tester.tap(suggestion.last);
        await tester.pumpAndSettle();

        // Dialog pops up -> Tap Cancel button
        final cancelBtn = find.byKey(const Key('switch_dialog_cancel_button'));
        expect(cancelBtn, findsOneWidget);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();

        // Verify original text remains and dialog closed
        expect(find.text('Tržná rána'), findsOneWidget);
        expect(find.byKey(const Key('switch_dialog_cancel_button')), findsNothing);
      },
    );

    testWidgets(
      'Non-linear entry order: editing note, temperature, custom time, title, and description before participant selection preserves all 5 fields',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = DatabaseWrapper.getDatabase();
        final p = MemoryOsoba.named(
          id: -1,
          jmeno: 'Matěj',
          prijmeni: 'Dvořák',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        p.id = (await db.addOsobaAndReturnId(p))!;

        // 1. Open NewRecordPage without participant
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewRecordPage()),
          ),
        );
        await tester.pumpAndSettle();

        // Verify title hint is informative and does not show obsolete blocker hint
        final titleField = tester.widget<TextField>(
          find.descendant(
            of: find.byKey(const Key('NewRecordPage_title_input')),
            matching: find.byType(TextField),
          ),
        );
        expect(titleField.decoration?.hintText, contains('Povinné - typ úrazu'));
        expect(titleField.decoration?.hintText, isNot(contains('Vyberte účastníka pro pokračování')));

        // 2. Non-linear entry: type note first (which was previously locked!)
        final noteInput = find.byKey(const Key('NewRecordPage_poznamka_input'));
        expect(noteInput, findsOneWidget);
        await tester.enterText(noteInput, 'Dítě si stěžuje od rána, volána matka');

        // Type temperature second
        final tempInput = find.byKey(const Key('NewRecordPage_temperature_input'));
        await tester.enterText(tempInput, '38.2');

        // Set custom date and time third
        final testDateTime = DateTime(2026, 7, 10, 14, 30);
        tester.state<NewRecordPageState>(find.byType(NewRecordPage)).setCustomDateTimeForTesting(testDateTime);

        // Type title and description fourth & fifth
        final titleInput = find.byKey(const Key('NewRecordPage_title_input'));
        await tester.enterText(titleInput, 'Bolest břicha');
        final descInput = find.byKey(const Key('NewRecordPage_description_input'));
        await tester.enterText(descInput, 'Křeče v břiše po obědě, podán čaj');
        await tester.pumpAndSettle();

        // 3. Now select participant Matěj
        final autocompleteField = find.descendant(
          of: find.byKey(const Key('NewRecordPage_participantAutocomplete')),
          matching: find.byType(TextField),
        );
        await tester.enterText(autocompleteField, 'Matěj');
        await tester.pumpAndSettle();
        final suggestion = find.text('Matěj Dvořák');
        await tester.tap(suggestion.last);
        await tester.pumpAndSettle();

        // 4. Verify ALL 5 fields are preserved intact!
        expect(find.text('Bolest břicha'), findsOneWidget, reason: 'Title preserved');
        expect(find.text('38.2'), findsOneWidget, reason: 'Temperature preserved');
        expect(find.text('Křeče v břiše po obědě, podán čaj'), findsOneWidget, reason: 'Description preserved');
        expect(find.text('Dítě si stěžuje od rána, volána matka'), findsOneWidget, reason: 'Custom note preserved');
        expect(find.text('10.07.2026, 14:30'), findsOneWidget, reason: 'Custom date and time preserved');
      },
    );

    testWidgets(
      'Lifecycle and dynamic history progression: saving record updates history and preserves participant note',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = DatabaseWrapper.getDatabase();
        final p = MemoryOsoba.named(
          id: -1,
          jmeno: 'Eliška',
          prijmeni: 'Králová',
          zpusobilost: true,
          bezinfekcnost: true,
        );
        p.id = (await db.addOsobaAndReturnId(p))!;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: NewRecordPage(participant: p)),
          ),
        );
        await tester.pumpAndSettle();

        // Initially 0 records for Eliška Králová
        expect(find.text('Tržná rána na lokti'), findsNothing);

        // Fill form
        await tester.enterText(find.byKey(const Key('NewRecordPage_title_input')), 'Tržná rána na lokti');
        await tester.enterText(find.byKey(const Key('NewRecordPage_description_input')), 'Ošetřeno náplastí');
        await tester.enterText(find.byKey(const Key('NewRecordPage_poznamka_input')), 'Alergická na náplasti bez polštářku');
        await tester.pumpAndSettle();

        // Save record
        final saveBtn = find.byKey(const Key('NewRecordPage_save_button'));
        expect(saveBtn, findsOneWidget);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        // 1. SnackBar shown
        expect(find.text('Záznam úrazu byl úspěšně uložen do deníku!'), findsOneWidget);

        // 2. Form cleared for next entry, but participant note stays
        final titleController = (tester.widget<TextField>(
          find.descendant(of: find.byKey(const Key('NewRecordPage_title_input')), matching: find.byType(TextField)),
        )).controller;
        expect(titleController?.text, isEmpty);

        final descController = (tester.widget<TextField>(
          find.descendant(of: find.byKey(const Key('NewRecordPage_description_input')), matching: find.byType(TextField)),
        )).controller;
        expect(descController?.text, isEmpty);

        expect(find.text('Alergická na náplasti bez polštářku'), findsOneWidget,
            reason: 'Participant note must be retained on screen after save');

        // 3. New record appears in history section above
        expect(find.text('Tržná rána na lokti'), findsOneWidget,
            reason: 'Newly saved record must appear dynamically in history section');
      },
    );

    testWidgets(
      'Back navigation guard (PopScope / Android Back & Cancel button) intercepts unsaved note and prevents accidental exit',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NewRecordPage()),
                    );
                  },
                  child: const Text('Open New Record'),
                ),
              ),
            ),
          ),
        );

        // Open page
        await tester.tap(find.text('Open New Record'));
        await tester.pumpAndSettle();
        expect(find.text('Nový záznam úrazu'), findsOneWidget);

        // Type only note without participant
        await tester.enterText(
          find.byKey(const Key('NewRecordPage_poznamka_input')),
          'Rychlá poznámka před odchodem',
        );
        await tester.pumpAndSettle();

        // 1. Simulate Android system back gesture
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        // Discard confirmation dialog must be shown
        expect(find.text('Neuložené změny'), findsOneWidget);
        expect(find.text('Máte neuložené změny. Opravdu chcete odejít?'), findsOneWidget);

        // Tap "Zrušit" -> stays on page with note intact
        await tester.tap(find.text('Zrušit'));
        await tester.pumpAndSettle();
        expect(find.text('Nový záznam úrazu'), findsOneWidget);
        expect(find.text('Rychlá poznámka před odchodem'), findsOneWidget);

        // 2. Tap desktop "Zavřít" button
        final cancelBtn = find.byKey(const Key('NewRecordPage_cancel_button'));
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();

        // Dialog appears again
        expect(find.text('Neuložené změny'), findsOneWidget);

        // Tap "Odejít" -> pops back to root screen
        await tester.tap(find.text('Odejít'));
        await tester.pumpAndSettle();

        expect(find.text('Open New Record'), findsOneWidget);
        expect(find.text('Nový záznam úrazu'), findsNothing);
      },
    );

    testWidgets(
      'Header routing: tapping participant avatar or name when unselected focuses search field',
      (tester) async {
        final db = DatabaseWrapper.getDatabase();
        final p = MemoryOsoba.basic('Eliška', 'Krásnohorská');
        p.id = (await db.addOsobaAndReturnId(p))!;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewRecordPage()),
          ),
        );
        await tester.pumpAndSettle();

        final autocompleteField = find.descendant(
          of: find.byKey(const Key('NewRecordPage_participantAutocomplete')),
          matching: find.byType(TextField),
        );
        expect(autocompleteField, findsOneWidget);

        // Initially search field is not focused
        final initialFocus = tester.widget<TextField>(autocompleteField).focusNode;
        expect(initialFocus?.hasFocus ?? false, isFalse);

        // Tap avatar button -> transfers focus to search field
        final avatarButton = find.byKey(const Key('NewRecordPage_participant_icon_button'));
        expect(avatarButton, findsOneWidget);
        await tester.tap(avatarButton);
        await tester.pumpAndSettle();

        expect(initialFocus?.hasFocus, isTrue,
            reason: 'Tapping avatar button without participant must focus search');
        expect(find.text('Eliška Krásnohorská'), findsWidgets,
            reason: 'Options dropdown must appear immediately upon focus');

        // Dismiss keyboard/dropdown by unfocusing
        initialFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(initialFocus?.hasFocus ?? false, isFalse);

        // Tap participant name block (participant header) -> also transfers focus to search field
        final nameHeader = find.byKey(const Key('NewRecordPage_participant_header'));
        expect(nameHeader, findsOneWidget);
        await tester.tap(nameHeader);
        await tester.pumpAndSettle();

        expect(initialFocus?.hasFocus, isTrue,
            reason: 'Tapping participant name block without participant must focus search');
        expect(find.text('Eliška Krásnohorská'), findsWidgets,
            reason: 'Options dropdown must appear immediately upon focus');
      },
    );

    testWidgets(
      'Immediate Autocomplete Dropdown: tapping empty search field shows all available options on first focus',
      (tester) async {
        final db = DatabaseWrapper.getDatabase();
        final p1 = MemoryOsoba.basic('Bedřich', 'Smetana');
        p1.id = (await db.addOsobaAndReturnId(p1))!;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewRecordPage()),
          ),
        );
        await tester.pumpAndSettle();

        final searchInput = find.byKey(const Key('NewRecordPage_personSearch_input'));
        expect(searchInput, findsOneWidget);

        // Tap the search input
        await tester.tap(searchInput);
        await tester.pumpAndSettle();

        expect(tester.widget<TextField>(searchInput).focusNode?.hasFocus, isTrue);

        // Dropdown must show available persons immediately
        expect(find.text('Bedřich Smetana'), findsWidgets);
      },
    );

    testWidgets(
      'History sizing & page scroll: compact empty placeholder and no whole-page scroll on 1280x720 desktop',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: NewRecordPage()),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Placeholder is rendered and compact (< 80px high)
        final placeholderText = find.text('Historie úrazů se zobrazí po výběru účastníka');
        expect(placeholderText, findsOneWidget);
        final historySection = find.byType(NewRecordHistorySection);
        expect(historySection, findsOneWidget);
        final sectionSize = tester.getSize(historySection);
        // Minimum height for ~3-4 items (approx 120-160px), not huge (>250px) and not tiny (<100px)
        expect(sectionSize.height, greaterThanOrEqualTo(110.0),
            reason: 'Empty history placeholder must reserve space for ~3-4 records');
        expect(sectionSize.height, lessThan(180.0),
            reason: 'Empty history placeholder must not hog the entire screen');

        // 2. On 1280x720 desktop, page scroll extent must not exist or be 0
        final primaryScrollables = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        for (final scrollable in primaryScrollables.evaluate()) {
          final state = (scrollable as StatefulElement).state;
          if (state is ScrollableState) {
            final position = state.position;
            // The outer/page scrollable (if any) must not overflow
            if (position.viewportDimension >= 500) {
              expect(position.maxScrollExtent, equals(0.0),
                  reason: 'Whole page must not scroll on standard desktop 1280x720 viewport');
            }
          }
        }
      },
    );

    testWidgets(
      'History sizing & overflow: reserves 3-4 item space for 1 item and grows for 10 items until hitting available space without page scroll',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;

        final db = DatabaseWrapper.getDatabase();
        final patient = MemoryOsoba.basic('František', 'Palacký');
        final patientId = (await db.addOsobaAndReturnId(patient))!;
        patient.id = patientId;

        // 1. Add 1 record for František
        final r1 = MemoryZaznam.longer('Oděrka', 'Drobná oděrka', patientId)..idAuthor = 1;
        await db.addZaznam(r1);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NewRecordPage(
                key: const ValueKey('1_record'),
                participant: patient,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Check history section height with 1 item (should hold the ~3-4 item minimum height)
        final historySection = find.byType(NewRecordHistorySection);
        expect(historySection, findsOneWidget);
        final heightWith1 = tester.getSize(historySection).height;
        expect(heightWith1, greaterThanOrEqualTo(110.0));
        expect(heightWith1, lessThan(180.0));

        // 2. Add 9 more records (total 10 items)
        for (int i = 2; i <= 10; i++) {
          final r = MemoryZaznam.longer('Záznam $i', 'Popis $i', patientId)..idAuthor = 1;
          await db.addZaznam(r);
        }

        // Re-pump page with 10 records (distinct key forces fresh state and data load)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NewRecordPage(
                key: const ValueKey('10_records'),
                participant: patient,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final heightWith10 = tester.getSize(historySection).height;

        // Height with 10 grows beyond the 3-4 item minimum up to available flex space
        expect(heightWith10, greaterThan(heightWith1),
            reason: 'History height must grow beyond the 3-4 item baseline when more records exist');

        // Verify there is internal scrollable for history list
        final listScrollables = find.descendant(
          of: historySection,
          matching: find.byType(Scrollable),
        );
        expect(listScrollables, findsWidgets);

        // Verify no RenderFlex overflow and no whole-page scroll extent
        final primaryScrollables = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        for (final scrollable in primaryScrollables.evaluate()) {
          final state = (scrollable as StatefulElement).state;
          if (state is ScrollableState) {
            final position = state.position;
            if (position.viewportDimension >= 500) {
              expect(position.maxScrollExtent, equals(0.0),
                  reason: 'Whole page must never scroll even with 10 records in history');
            }
          }
        }
      },
    );
  });
}

