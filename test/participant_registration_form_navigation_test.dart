import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    DatabaseWrapper.setTestMode();
    DatabaseWrapper.useTestDriftDatabase(AppDatabase.testInMemory());
    FileManager(isTesting: true);
  });

  group('ParticipantRegistrationPage Navigation Tests', () {
    testWidgets('Shows BackButton when pushed to Navigator and can pop', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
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

      // Open page via Navigator.push
      await tester.tap(find.text('Open Registration'));
      await tester.pumpAndSettle();

      // Verify back button is present
      final backButton = find.byKey(const Key('ParticipantRegistrationPage_back_button'));
      expect(backButton, findsOneWidget);
      expect(find.byTooltip('Zpět'), findsOneWidget);

      // Tap back button and verify pop back to home
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.text('Open Registration'), findsOneWidget);
      expect(find.byKey(const Key('ParticipantRegistrationPage_back_button')), findsNothing);
    });

    testWidgets('Does not show BackButton when page is at root of navigation', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ParticipantRegistrationPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Root route cannot pop, so back button should not appear
      expect(
        find.byKey(const Key('ParticipantRegistrationPage_back_button')),
        findsNothing,
      );
    });
  });
}
