import 'package:denik_zza/design_system/widgets/empty_state_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EmptyStateCard', () {
    testWidgets('displays icon, title, and subtitle', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyStateCard(
              icon: Icons.event,
              title: 'Žádné akce',
              subtitle: 'Vytvořte první akci',
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.event), findsOneWidget);
      expect(find.text('Žádné akce'), findsOneWidget);
      expect(find.text('Vytvořte první akci'), findsOneWidget);
    });

    testWidgets('displays action button when onPressed provided', (tester) async {
      bool pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyStateCard(
              icon: Icons.event,
              title: 'Žádné akce',
              subtitle: 'Vytvořte první akci',
              actionLabel: 'Vytvořit akci',
              actionKey: const Key('primary_btn'),
              actionIcon: Icons.add,
              onPressed: () => pressed = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('primary_btn')), findsOneWidget);
      expect(find.text('Vytvořit akci'), findsOneWidget);
      await tester.tap(find.byKey(const Key('primary_btn')));
      expect(pressed, isTrue);
    });

    testWidgets('displays secondary action button when onSecondaryPressed provided',
        (tester) async {
      bool secondaryPressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyStateCard(
              icon: Icons.event,
              title: 'Žádné akce',
              subtitle: 'Vytvořte první akci',
              secondaryActionLabel: 'Přidat ručně',
              secondaryActionKey: const Key('secondary_btn'),
              secondaryActionIcon: Icons.person_add,
              onSecondaryPressed: () => secondaryPressed = true,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('secondary_btn')), findsOneWidget);
      expect(find.text('Přidat ručně'), findsOneWidget);
      await tester.tap(find.byKey(const Key('secondary_btn')));
      expect(secondaryPressed, isTrue);
    });

    testWidgets('displays both primary and secondary action buttons in Wrap',
        (tester) async {
      bool primaryTapped = false;
      bool secondaryTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyStateCard(
              icon: Icons.people_outline,
              title: 'Žádní účastníci',
              subtitle: 'Přidejte účastníky',
              actionLabel: 'Nahrát z CSV',
              actionKey: const Key('csv_btn'),
              actionIcon: Icons.file_upload_outlined,
              onPressed: () => primaryTapped = true,
              secondaryActionLabel: 'Přidat ručně',
              secondaryActionKey: const Key('manual_btn'),
              secondaryActionIcon: Icons.person_add_outlined,
              onSecondaryPressed: () => secondaryTapped = true,
            ),
          ),
        ),
      );

      expect(find.byType(Wrap), findsOneWidget);
      expect(find.byKey(const Key('csv_btn')), findsOneWidget);
      expect(find.byKey(const Key('manual_btn')), findsOneWidget);

      await tester.tap(find.byKey(const Key('csv_btn')));
      expect(primaryTapped, isTrue);

      await tester.tap(find.byKey(const Key('manual_btn')));
      expect(secondaryTapped, isTrue);
    });

    testWidgets('hides action buttons when onPressed and onSecondaryPressed are null',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyStateCard(
              icon: Icons.event,
              title: 'Žádné akce',
              subtitle: 'Vytvořte první akci',
            ),
          ),
        ),
      );

      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    });
  });
}
