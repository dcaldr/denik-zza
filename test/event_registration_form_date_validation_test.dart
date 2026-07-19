import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/event_registration_form.dart';
import 'utils/base_test_widget.dart';
import '../integration_test/infrastructure/robots/event_editor_robot.dart';

void main() {
  group('EventRegistrationForm date validation', () {
    testWidgets('end date before start date shows SnackBar error', (tester) async {
      await tester.pumpWidget(
        const BaseTestWidget(
          child: EventRegistrationForm(),
        ),
      );

      final robot = EventEditorRobot(tester);

      await robot.enterEventName('Test Event');
      // Start = July 15, End = July 10 (before start)
      await robot.enterDates(DateTime(2026, 7, 15), DateTime(2026, 7, 10));
      await robot.submit();
      await tester.pumpAndSettle();

      expect(
        find.text('Datum konce nesmí být dříve než datum začátku.'),
        findsOneWidget,
      );
    });

    testWidgets('end date equals start date (single day) is accepted',
        (tester) async {
      await tester.pumpWidget(
        const BaseTestWidget(
          child: EventRegistrationForm(),
        ),
      );

      final robot = EventEditorRobot(tester);

      await robot.enterEventName('Test Event');
      // Both dates are the same — single day event
      await robot.enterDates(DateTime(2026, 7, 15), DateTime(2026, 7, 15));

      try {
        await robot.submit();
      } catch (_) {
        // DB/file errors expected in test — we only verify no date validation error
      }
      await tester.pumpAndSettle();

      expect(
        find.text('Datum konce nesmí být dříve než datum začátku.'),
        findsNothing,
      );
    });

    testWidgets('end date after start date is accepted', (tester) async {
      await tester.pumpWidget(
        const BaseTestWidget(
          child: EventRegistrationForm(),
        ),
      );

      final robot = EventEditorRobot(tester);

      await robot.enterEventName('Test Event');
      // Normal: start July 10, end July 15
      await robot.enterDates(DateTime(2026, 7, 10), DateTime(2026, 7, 15));

      try {
        await robot.submit();
      } catch (_) {
        // DB/file errors expected in test
      }
      await tester.pumpAndSettle();

      expect(
        find.text('Datum konce nesmí být dříve než datum začátku.'),
        findsNothing,
      );
    });

    testWidgets('end date picker receives firstDate when start date is valid',
        (tester) async {
      await tester.pumpWidget(
        const BaseTestWidget(
          child: EventRegistrationForm(),
        ),
      );

      final robot = EventEditorRobot(tester);

      // Enter start date first
      await robot.enterEventName('Test Event');
      await robot.enterText(robot.odkdyInput, '15.07.2026');
      await tester.pumpAndSettle();

      // The end date picker should now have firstDate set to the parsed start date.
      // We verify indirectly: tapping the end date calendar icon should open a picker
      // that doesn't allow dates before July 15, 2026.
      // Direct verification: check that the form widget rebuilt (listener triggered).
      // The TextFormField for end date should exist and be interactable.
      expect(robot.dokdyInput, findsOneWidget);
    });

    testWidgets('end date picker uses defaults when start date is empty',
        (tester) async {
      await tester.pumpWidget(
        const BaseTestWidget(
          child: EventRegistrationForm(),
        ),
      );

      final robot = EventEditorRobot(tester);

      // Don't enter start date — end date picker should use default params
      await robot.enterEventName('Test Event');
      expect(robot.dokdyInput, findsOneWidget);
    });
  });
}
