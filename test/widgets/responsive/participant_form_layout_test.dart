// Feature Test: Responsive Participant Form Layout (Sticky Footer)
//
// Description:
// Verifies that the ParticipantRegistrationPage layout behaves correctly on different screen sizes:
// 1. Desktop (Tall): Button is PINNED to bottom (via Spacer).
// 2. Mobile (Short/Dead Zone 650px): Button is SCROLLABLE (via SingleChildScrollView).

import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../setup_templates/hardcoded_setup.dart';
import '../../utils/widget_test_helpers.dart';


void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
  });

  group('ParticipantRegistrationPage Responsive Tests', () {
    testWidgets('Desktop (900px): Button is visible and page is pumped',
        (WidgetTester tester) async {
      // 1. Set Desktop Size
      setTestViewport(tester, size: const Size(1200, 900));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      // 2. Assertions
      // Wrapper should NOT be a ScrollView (Fit to Screen)
      // We expect a Column with Expanded form
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(CustomScrollView), findsNothing);

      // Button should be visible (Page level button)
      final buttonFinder =
          find.byKey(const Key('ParticipantRegistrationPage_submit_button'));
      expect(buttonFinder, findsOneWidget);

      // Date picker with suffix icon must match adjacent text field height
      final dateHeight = tester
          .getSize(find.byKey(
              const Key('ParticipantRegistrationForm_datumNarozeni_input')))
          .height;
      final genderHeight = tester
          .getSize(
              find.byKey(const Key('ParticipantRegistrationForm_pohlavi_input')))
          .height;
      expect(dateHeight, equals(genderHeight));
    });

    testWidgets(
        'Compact (600px - Mobile Limit): Button is accessible via scroll',
        (WidgetTester tester) async {
      // 1. Set Critical "dead zone" Size (just at the limit or below)
      // Breakpoint is 600. So 599 should trigger scroll.
      setTestViewport(tester, size: const Size(1200, 599));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      // 2. Assertions
      // Should be wrapped in SingleChildScrollView now
      expect(find.byType(SingleChildScrollView), findsOneWidget);

      // In scrollable mode, the FORM renders its own button (not Page)
      // Key: ParticipantRegistrationForm_submit_button (not Page)
      final buttonFinder =
          find.byKey(const Key('ParticipantRegistrationForm_submit_button'));

      // Attempt to scroll to it
      await tester.scrollUntilVisible(
        buttonFinder,
        500.0,
        scrollable: find.byType(Scrollable).first,
      );

      expect(buttonFinder, findsOneWidget);
    });

    // UPDATED TEST: Verify default window size (1280x720) fits WITHOUT SCROLLING
    testWidgets(
        'Default Windows Size (1280x720): Fits Without Scrolling',
        (WidgetTester tester) async {
      // 1. Set Default Windows Size
      setTestViewport(tester, size: const Size(1280, 720));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      // 2. Expect No ScrollView (Fit to Screen) because 720 > 700 (Compact Height Breakpoint)
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(CustomScrollView), findsNothing);
    });

    // NEW TEST: Verify Tall Window (1280x900) fits WITHOUT SCROLLING
    testWidgets(
        'Tall Windows Size (1280x900): Uses Standard Mode (No Scroll)',
        (WidgetTester tester) async {
      // 1. Set Tall Windows Size
      setTestViewport(tester, size: const Size(1280, 900));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      // 2. Expect No ScrollView (Fit to Screen)
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(CustomScrollView), findsNothing);
    });
    
    // Laptop Size (1366x768): Fits Without Scrolling (712px height > 700px threshold)
    testWidgets(
        'Laptop Size (1366x768): Fits Without Scrolling',
        (WidgetTester tester) async {
      // 1. Set Laptop Size
      setTestViewport(tester, size: const Size(1366, 768));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      // 2. Expect no ScrollView (Fit to Screen) because 712 > 700 (Compact Height Breakpoint)
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(CustomScrollView), findsNothing);
    });
  });
}
