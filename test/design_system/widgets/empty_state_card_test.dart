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
              onPressed: () => pressed = true,
            ),
          ),
        ),
      );

      expect(find.text('Vytvořit akci'), findsOneWidget);
      await tester.tap(find.text('Vytvořit akci'));
      expect(pressed, isTrue);
    });

    testWidgets('hides action button when onPressed is null', (tester) async {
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
    });
  });
}
