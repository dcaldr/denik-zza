import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';

class AggregatedPrintRobot extends BaseRobot {
  AggregatedPrintRobot(super.tester);

  Finder get selectAllCheckbox => findKey('Aggregated_selectAll');
  Finder get printButton => findKey('Aggregated_printButton');

  Finder _currentRouteSelectAllCheckbox() {
    final candidates = find
        .byKey(const Key('Aggregated_selectAll'), skipOffstage: false)
        .evaluate()
        .toList();

    for (final element in candidates) {
      final route = ModalRoute.of(element);
      if (route != null && route.isCurrent) {
        return find.byElementPredicate((e) => identical(e, element));
      }
    }

    return selectAllCheckbox;
  }

  Finder _currentRoutePrintButton() {
    final candidates = find
        .byKey(const Key('Aggregated_printButton'), skipOffstage: false)
        .evaluate()
        .toList();

    for (final element in candidates) {
      final route = ModalRoute.of(element);
      if (route != null && route.isCurrent) {
        return find.byElementPredicate((e) => identical(e, element));
      }
    }

    return printButton;
  }

  Future<void> verifyPageShown() async {
    await pumpSettleOrTimeout();
    expect(find.text('Tisk vybraných – agregace'), findsOneWidget,
        reason: 'Aggregated print page title missing');
    expect(selectAllCheckbox, findsOneWidget,
        reason: 'Aggregated_selectAll checkbox missing');
    expect(printButton, findsOneWidget,
        reason: 'Aggregated_printButton missing');
  }

  Future<void> toggleSelectAll() async {
    final finder = _currentRouteSelectAllCheckbox();
    await ensureVisible(finder);
    await pumpSettleOrTimeout();

    final valueBefore = tester.widget<Checkbox>(finder).value ?? false;

    await tap(finder, settle: false);
    await pump();

    final valueAfter = tester.widget<Checkbox>(finder).value ?? false;
    expect(valueAfter, isNot(valueBefore),
        reason: 'Select-all checkbox did not toggle on a real tap');
    await pumpSettleOrTimeout();
  }

  Future<void> toggleParticipant(int participantId) async {
    final finder = findKey('Aggregated_participant_$participantId');
    await ensureVisible(finder);
    expect(finder, findsOneWidget,
        reason: 'Participant $participantId not found in aggregated list');

    final valueBefore = tester.widget<CheckboxListTile>(finder).value ?? false;

    await tap(finder, settle: false);
    await pump();

    final valueAfter = tester.widget<CheckboxListTile>(finder).value ?? false;
    expect(valueAfter, isNot(valueBefore),
        reason: 'Participant checkbox did not toggle on a real tap');
    await pumpSettleOrTimeout();
  }

  Future<void> tapPrintButton() async {
    const timeout = Duration(seconds: 15);

    final enabled = await waitForCondition(() {
      final finder = _currentRoutePrintButton();
      if (finder.evaluate().isEmpty) return false;
      final widget = tester.widget(finder);
      return widget is FilledButton && widget.onPressed != null;
    }, timeout: timeout);
    if (!enabled) {
      throw TestFailure(
        'Aggregated print button did not become enabled within ${timeout.inSeconds}s.',
      );
    }

    await tap(_currentRoutePrintButton(), settle: false);

    final dialogShown = await waitForCondition(
      () => find.text('Potvrzení hromadného tisku').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 5),
    );
    if (!dialogShown) {
      throw TestFailure(
        'Aggregated print confirmation dialog did not appear after tapping print',
      );
    }
  }

  // Dialog interactions
  Future<void> verifyConfirmationDialogShown() async {
    await pumpSettleOrTimeout();
    expect(find.text('Potvrzení hromadného tisku'), findsOneWidget,
        reason: 'Confirmation dialog should be visible');
  }

  Future<void> abandonConfirmationDialog() async {
    await verifyConfirmationDialogShown();
    await tap(find.text('Zrušit (nic neměnit)'), settle: false);
    await pumpSettleOrTimeout();
  }

  Future<void> confirmSuccessDialog() async {
    await verifyConfirmationDialogShown();
    await tap(find.text('Potvrdit úspěšný tisk'), settle: false);
    await pumpSettleOrTimeout();
    await _waitForConfirmOutcome();
  }

  Future<void> _waitForConfirmOutcome() async {
    const successText = 'Hromadný tisk potvrzen a uložen.';
    const partialFailurePrefix = 'Tisk byl potvrzen, ale nepodařilo se uložit';

    for (var i = 0; i < 80; i++) {
      final success = find.text(successText).evaluate().isNotEmpty;
      final partialFailure =
          find.textContaining(partialFailurePrefix).evaluate().isNotEmpty;
      final dialogGone = find.byType(AlertDialog).evaluate().isEmpty;

      if ((success || partialFailure) && dialogGone) {
        await pumpSettleOrTimeout();
        return;
      }

      await pumpSettleOrTimeout();
    }
  }
}
