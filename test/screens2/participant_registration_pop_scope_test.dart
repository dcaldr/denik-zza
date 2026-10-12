import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    DatabaseWrapper.useTestDriftDatabase(AppDatabase.testInMemory());
    FileManager(isTesting: true);
  });

  group('Bug 3: ParticipantRegistrationPage PopScope Guard', () {
    testWidgets(
      'Empty form pops immediately without confirmation dialog',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ParticipantRegistrationPage(),
                      ),
                    );
                  },
                  child: const Text('Open Registration'),
                ),
              ),
            ),
          ),
        );

        // Open registration page
        await tester.tap(find.text('Open Registration'));
        await tester.pumpAndSettle();

        expect(find.text('Registrace Účastníka'), findsOneWidget);

        // Tap back button
        final backBtn = find.byKey(const Key('ParticipantRegistrationPage_back_button'));
        await tester.tap(backBtn);
        await tester.pumpAndSettle();

        // Must pop immediately without showing discard dialog
        expect(find.text('Neuložené změny'), findsNothing);
        expect(find.text('Open Registration'), findsOneWidget);
        expect(find.text('Registrace Účastníka'), findsNothing);
      },
    );

    testWidgets(
      'Form with unsaved text triggers discard dialog, cancelling stays, confirming pops',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ParticipantRegistrationPage(),
                      ),
                    );
                  },
                  child: const Text('Open Registration'),
                ),
              ),
            ),
          ),
        );

        // Open registration page
        await tester.tap(find.text('Open Registration'));
        await tester.pumpAndSettle();

        // Enter unsaved name
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
          'Jindřich',
        );
        await tester.pumpAndSettle();

        // Tap back button
        final backBtn = find.byKey(const Key('ParticipantRegistrationPage_back_button'));
        await tester.tap(backBtn);
        await tester.pumpAndSettle();

        // Discard dialog must be displayed
        expect(find.text('Neuložené změny'), findsOneWidget);
        expect(find.text('Máte neuložené změny. Opravdu chcete odejít?'), findsOneWidget);

        // Tap "Zrušit"
        final cancelBtn = find.text('Zrušit');
        expect(cancelBtn, findsOneWidget);
        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();

        // Page must remain open with unsaved text intact
        expect(find.text('Registrace Účastníka'), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (w) => w is TextField && w.controller?.text == 'Jindřich',
          ),
          findsOneWidget,
        );

        // Tap back button again
        await tester.tap(backBtn);
        await tester.pumpAndSettle();

        // Discard dialog appears again
        expect(find.text('Neuložené změny'), findsOneWidget);

        // Tap "Odejít"
        final confirmBtn = find.text('Odejít');
        expect(confirmBtn, findsOneWidget);
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        // Page must now be popped, back at root
        expect(find.text('Open Registration'), findsOneWidget);
        expect(find.text('Registrace Účastníka'), findsNothing);
      },
    );

    testWidgets(
      'Form with only checkbox toggled triggers discard dialog on back navigation',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ParticipantRegistrationPage(),
                      ),
                    );
                  },
                  child: const Text('Open Registration'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Registration'));
        await tester.pumpAndSettle();

        // Toggle bezinfekcnost checkbox
        final bezinfekcnostFinder = find.byKey(const Key('ParticipantRegistrationForm_bezinfekcnost_checkbox'));
        await tester.ensureVisible(bezinfekcnostFinder);
        await tester.tap(bezinfekcnostFinder);
        await tester.pumpAndSettle();

        // Tap back button
        final backBtn = find.byKey(const Key('ParticipantRegistrationPage_back_button'));
        await tester.tap(backBtn);
        await tester.pumpAndSettle();

        // Discard dialog must be displayed
        expect(find.text('Neuložené změny'), findsOneWidget);

        // Confirm discard
        await tester.tap(find.text('Odejít'));
        await tester.pumpAndSettle();

        expect(find.text('Open Registration'), findsOneWidget);
      },
    );
  });
}
