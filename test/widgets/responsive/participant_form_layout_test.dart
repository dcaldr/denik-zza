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

  double outerMaxScrollExtent(WidgetTester tester) {
    final outerScrollFinder =
        find.byKey(const Key('ParticipantRegistrationPage_scrollable'));
    expect(outerScrollFinder, findsOneWidget);
    final scrollableState = tester.state<ScrollableState>(
      find
          .descendant(
            of: outerScrollFinder,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    return scrollableState.position.maxScrollExtent;
  }

  group('ParticipantRegistrationPage Responsive Tests', () {
    testWidgets('Desktop (900px): Button is visible and fits without scrolling',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1200, 900));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      expect(outerMaxScrollExtent(tester), equals(0.0));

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
        'Tight height (1200x479): Scrolls smoothly and button stays reachable',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1200, 479));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      expect(outerMaxScrollExtent(tester), greaterThan(0.0));

      final buttonFinder =
          find.byKey(const Key('ParticipantRegistrationPage_submit_button'));

      await tester.scrollUntilVisible(
        buttonFinder,
        200.0,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('ParticipantRegistrationPage_scrollable')),
              matching: find.byType(Scrollable),
            )
            .first,
      );

      expect(buttonFinder, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Medium height (1200x599): No overflow and button remains accessible',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1200, 599));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('ParticipantRegistrationPage_submit_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Default Windows Size (1280x720 & 1280x681 client): Fits Without Scrolling',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1280, 681));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      expect(outerMaxScrollExtent(tester), equals(0.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Tall Windows Size (1280x900): Fits Without Scrolling',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1280, 900));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      expect(outerMaxScrollExtent(tester), equals(0.0));
    });

    testWidgets(
        'Laptop Size (1366x768): Fits Without Scrolling',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1366, 768));

      await tester
          .pumpWidget(const MaterialApp(home: ParticipantRegistrationPage()));
      await tester.pumpAndSettle();

      expect(outerMaxScrollExtent(tester), equals(0.0));
    });

    testWidgets(
        'Accessibility textScaleFactor 2.0 on desktop: No overflow',
        (WidgetTester tester) async {
      setTestViewport(tester, size: const Size(1280, 720));

      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(
            size: Size(1280, 720),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(home: ParticipantRegistrationPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
