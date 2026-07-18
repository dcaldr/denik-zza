import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/design_system/widgets/fatal_error_screen.dart';
import 'package:denik_zza/shared/app_initializer.dart';

void main() {
  Widget wrapInApp(Widget child) {
    return MaterialApp(home: child);
  }

  group('FatalErrorScreen', () {
    testWidgets('renders error title from result', (tester) async {
      const result = BootstrapResult.failure('Titulek chyby', null);
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.text('Titulek chyby'), findsOneWidget);
    });

    testWidgets('renders error message from result', (tester) async {
      const result = BootstrapResult.failure('Chyba', 'Podrobnosti');
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.text('Podrobnosti'), findsOneWidget);
    });

    testWidgets('shows default title when errorTitle is null', (tester) async {
      const result = BootstrapResult.failure(null, null);
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.text('Chyba inicializace'), findsOneWidget);
    });

    testWidgets('hides message section when errorMessage is null',
        (tester) async {
      const result = BootstrapResult.failure('Titulek', null);
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.text('Titulek'), findsOneWidget);
      // Only one Text widget (title), no second one for message
      expect(find.byType(Text), findsOneWidget);
    });

    testWidgets('shows error icon', (tester) async {
      const result = BootstrapResult.failure('T', 'M');
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('does not show retry button', (tester) async {
      const result = BootstrapResult.failure('T', 'M');
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('renders both title and message when both provided',
        (tester) async {
      const result = BootstrapResult.failure('Chyba init', 'DB se nepodarilo');
      await tester.pumpWidget(wrapInApp(FatalErrorScreen(result)));
      await tester.pumpAndSettle();

      expect(find.text('Chyba init'), findsOneWidget);
      expect(find.text('DB se nepodarilo'), findsOneWidget);
      expect(find.byType(Text), findsNWidgets(2));
    });
  });
}
