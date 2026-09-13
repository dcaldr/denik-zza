import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/widgets/record_print_toggle_row.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'base_robot.dart';

/// Robot for Print State Management page.
///
/// Keys used (from print_state_management_page.dart / person_print_state_card.dart):
/// - PrintStateManagement_appBar
/// - PrintStateManagement_refresh
/// - PrintStateManagement_list
/// - PrintState_person_{id}
/// - PrintState_record_{recordId}
/// - PrintState_markAll
/// - PrintState_resetAll
/// - PrintState_personBadge_toggle
/// - PrintStateManagement_toggle_badge
class PrintStateRobot extends BaseRobot {
  PrintStateRobot(super.tester);

  Finder get refreshButton => findKey('PrintStateManagement_refresh');

  Finder personCard(int personId) => findKey('PrintState_person_$personId');

  Finder _personCardContainer(int personId) => find.ancestor(
        of: personCard(personId),
        matching: find.byType(Card),
      );

  Finder markAllButton(int personId) => find.descendant(
        of: _personCardContainer(personId),
        matching: findKey('PrintState_markAll'),
      );

  Finder resetAllButton(int personId) => find.descendant(
        of: _personCardContainer(personId),
        matching: findKey('PrintState_resetAll'),
      );

  Future<void> verifyPageShown() async {


    expect(findKey('PrintStateManagement_appBar'), findsOneWidget);
  }

  /// Robust scroll helper that works with lazy-loaded ListView.
  ///
  /// **Why deterministic drag loop instead of scrollUntilVisible?**
  /// 
  /// The Print State page has nested Scrollables:
  /// - Outer: Main ListView (keyed: PrintStateManagement_list)
  /// - Inner: Per-card record list (inside expanded PersonPrintStateCard)
  /// 
  /// Problem with scrollUntilVisible:
  /// - Ambiguous which Scrollable to use (nested context conflict)
  /// - May scroll inner list instead of outer list
  /// - Target widget stays hidden despite scrolling attempts
  /// 
  /// Solution: Deterministic drag on outer list key
  /// - Directly targets outer list key (PrintStateManagement_list)
  /// - No ambiguity - always drags the correct Scrollable
  /// - Up to 100 attempts × 200px drag per attempt
  /// - Guaranteed to find any visible person in list
  /// 
  /// Performance: Quick return if already visible (short-circuit)
  bool _isWithinViewport(Finder finder) {
    final elements = finder.evaluate();
    if (elements.isEmpty) return false;
    final renderBox = elements.first.renderObject as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return false;
    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;
    final windowSize = tester.view.physicalSize / tester.view.devicePixelRatio;
    // Check if the center of the widget is inside the viewport bounds
    final centerY = offset.dy + (size.height / 2);
    final centerX = offset.dx + (size.width / 2);
    return centerY >= 0 && centerY <= windowSize.height &&
           centerX >= 0 && centerX <= windowSize.width;
  }

  Future<void> _scrollToFinder(Finder finder) async {
    // Outer list key - we drag this widget directly to avoid nested-scrollable ambiguity
    final listFinder = find.byKey(const Key('PrintStateManagement_list'));

    // Quick return if already within viewport
    if (_isWithinViewport(finder)) {
      await pump();
      return;
    }

    // Deterministic drag loop (avoids Scrollable.single ambiguity)
    int drags = 0;
    while (!_isWithinViewport(finder) && drags < 100) {
      try {
        // If element exists in tree, drag towards it based on its dy position
        final elements = finder.evaluate();
        double dragDy = -200;
        if (elements.isNotEmpty) {
          final renderBox = elements.first.renderObject as RenderBox?;
          if (renderBox != null && renderBox.hasSize) {
            final offset = renderBox.localToGlobal(Offset.zero);
            if (offset.dy < 0) {
              dragDy = 200; // Drag down to bring top into view
            }
          }
        }

        await tester.drag(listFinder, Offset(0, dragDy));
        await pumpSettleOrTimeout();
        drags++;
      } catch (e) {
        AppLogger.l.e(
          '[SCROLL] Drag failed at attempt #$drags: ${e.runtimeType}',
          error: e,
        );
        throw TestFailure('Scroll drag failed: $e');
      }
    }

    if (!_isWithinViewport(finder)) {
      AppLogger.l.e(
        '[SCROLL] Target not in viewport after $drags drag attempts',
      );
      throw TestFailure(
        'Scroll failed: target not visible in viewport after $drags attempts'
      );
    }

    await pump();
  }

  Future<void> expandPerson(String fullName) async {
    // Scope search to the PrintState list (avoid hitting off-screen widgets)
    final listFinder = findKey('PrintStateManagement_list');
    
    // Create scoped text finder (descendant of list only)
    final nameFinder = find.descendant(
      of: listFinder,
      matching: find.text(fullName),
    );
    
    // Scroll the list until the name becomes visible
    try {
      await _scrollToFinder(nameFinder);
    } catch (e) {
      AppLogger.l.e(
        '[EXPAND] Failed to find person "$fullName": $e',
        error: e,
      );
      throw TestFailure(
        'Person "$fullName" not found in PrintState page after scrolling.'
      );
    }
    
    // Verify it's now visible
    if (nameFinder.evaluate().isEmpty) {
      AppLogger.l.e('[EXPAND] Person "$fullName" not visible after scrolling');
      throw TestFailure('Person "$fullName" not visible after scrolling');
    }
    
    // Tap to expand
    await tap(nameFinder.first);
  }

  Future<void> toggleRecordPrinted(int recordIndex) async {
    final row = find.byType(RecordPrintToggleRow).at(recordIndex);
    final toggle = find.descendant(
      of: row,
      matching: findKey('PrintStateManagement_toggle_badge'),
    );
    
    if (toggle.evaluate().isEmpty) {
      AppLogger.l.e('[TOGGLE] Toggle not found at record index $recordIndex');
      throw TestFailure('Toggle badge not found at record index $recordIndex');
    }
    
    await _scrollToFinder(toggle);
    await tap(toggle);
  }

  Future<void> tapMarkAll(int personId) async {
    final button = markAllButton(personId);
    if (button.evaluate().isEmpty) {
      throw TestFailure('Mark all button not found for person $personId');
    }
    await _scrollToFinder(button);
    await tap(button);
  }

  Future<void> tapResetAll(int personId) async {
    final button = resetAllButton(personId);
    if (button.evaluate().isEmpty) {
      throw TestFailure('Reset all button not found for person $personId');
    }
    await _scrollToFinder(button);
    await tap(button);
  }

  Future<void> verifyPersonPrintedBadge(String fullName, bool expected) async {


    final nameFinder = find.text(fullName);
    expect(nameFinder, findsOneWidget);

    final cardFinder = find.ancestor(
      of: nameFinder,
      matching: find.byType(Card),
    );
    expect(cardFinder, findsOneWidget);

    final badgeFinder = find.descendant(
      of: cardFinder,
      matching: find.byKey(const Key('PrintState_personBadge_toggle')),
    );
    expect(badgeFinder, findsOneWidget);

    final label = expected ? 'Vytištěno' : 'Nevytištěno';
    expect(find.descendant(of: badgeFinder, matching: find.text(label)),
        findsOneWidget);
  }

  Future<void> tapPersonBadge(String fullName) async {
    final nameFinder = find.text(fullName);
    final cardFinder = find.ancestor(
      of: nameFinder,
      matching: find.byType(Card),
    );
    final badgeFinder = find.descendant(
      of: cardFinder,
      matching: find.byKey(const Key('PrintState_personBadge_toggle')),
    );
    await _scrollToFinder(badgeFinder);
    await tap(badgeFinder);
  }

  Future<void> verifyRecordPrintedBadge(int recordIndex, bool expected) async {
    final row = find.byType(RecordPrintToggleRow).at(recordIndex);
    final badgeFinder = find.descendant(
      of: row,
      matching: find.byKey(const Key('PrintStateManagement_toggle_badge')),
    );
    expect(badgeFinder, findsOneWidget);

    final label = expected ? 'Vytištěno' : 'Nevytištěno';
    expect(find.descendant(of: badgeFinder, matching: find.text(label)),
        findsOneWidget);
  }

  Future<void> tapRefresh() async {
    await tap(refreshButton);
  }
}
