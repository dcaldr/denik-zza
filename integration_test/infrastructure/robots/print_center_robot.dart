import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';

/// Robot for interacting with Print Center landing page.
///
/// Keys used (from print_center.dart):
/// - PrintCenter_personMode
/// - PrintCenter_aggregated
/// - PrintCenter_firstPrint
/// - PrintCenter_stateManagement
class PrintCenterRobot extends BaseRobot {
  PrintCenterRobot(super.tester);

  Finder get personModeCard => findKey('PrintCenter_personMode');
  Finder get aggregatedCard => findKey('PrintCenter_aggregated');
  Finder get firstPrintCard => findKey('PrintCenter_firstPrint');
  Finder get stateManagementCard => findKey('PrintCenter_stateManagement');

  Future<void> verifyPageShown() async {
    // Bounded settle — SnackBars from record saves may still be animating.
    await pumpSettleOrTimeout();
    expect(find.text('Tisk Centrum – Nové'), findsOneWidget,
      reason: 'Print Center title missing — wrong page or navigation failed');
    expect(personModeCard, findsOneWidget,
      reason: 'PrintCenter_personMode card missing — check key in print_center.dart');
    expect(aggregatedCard, findsOneWidget,
      reason: 'PrintCenter_aggregated card missing — check key in print_center.dart');
    expect(firstPrintCard, findsOneWidget,
      reason: 'PrintCenter_firstPrint card missing — check key in print_center.dart');
    expect(stateManagementCard, findsOneWidget,
      reason: 'PrintCenter_stateManagement card missing — check key in print_center.dart');
  }

  Future<void> _scrollToCard(Finder finder) async {
    // Uses the card's own scrollable; no silent failures.
    await ensureVisible(finder);
  }

  Future<void> tapPersonModeCard() async {
    await _scrollToCard(personModeCard);
    await waitForCardEnabled('PrintCenter_personMode');
    await tap(personModeCard);
  }

  Future<void> tapAggregatedCard() async {
    await _scrollToCard(aggregatedCard);
    await waitForCardEnabled('PrintCenter_aggregated');
    await tap(aggregatedCard);
  }

  Future<void> tapFirstPrintCard() async {
    await _scrollToCard(firstPrintCard);
    await waitForCardEnabled('PrintCenter_firstPrint');
    await tap(firstPrintCard);
  }

  Future<void> tapStateManagementCard() async {
    await _scrollToCard(stateManagementCard);
    await tap(stateManagementCard);
  }

  Future<void> waitForCardEnabled(String key, {Duration timeout = const Duration(seconds: 5)}) async {
    final cardFinder = findKey(key);
    final enabled = await waitForCondition(() {
      if (cardFinder.evaluate().isEmpty) return false;
      final inkWellFinder = find.descendant(
        of: cardFinder,
        matching: find.byType(InkWell),
      );
      if (inkWellFinder.evaluate().isEmpty) return false;
      return tester.widget<InkWell>(inkWellFinder.first).onTap != null;
    }, timeout: timeout);
    if (!enabled) {
      throw TestFailure('Card "$key" did not become enabled within $timeout');
    }
  }

  Future<void> verifyCardEnabled(String key) async {
    final cardFinder = findKey(key);
    expect(cardFinder, findsOneWidget,
        reason: 'Expected card "$key" to be present');

    final inkWellFinder = find.descendant(
      of: cardFinder,
      matching: find.byType(InkWell),
    );
    expect(inkWellFinder, findsOneWidget,
        reason: 'Card "$key" should have InkWell');

    final inkWell = tester.widget<InkWell>(inkWellFinder);
    expect(inkWell.onTap, isNotNull,
        reason: 'Card "$key" should be enabled');
  }

}
