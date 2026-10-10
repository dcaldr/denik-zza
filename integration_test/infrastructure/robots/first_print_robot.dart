
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';

/// Robot for navigating the Nastavení a průvodce před prvním tiskem
/// (First Print Calibration Wizard).
class FirstPrintRobot extends BaseRobot {
  FirstPrintRobot(super.tester);

  Future<void> verifyPageShown() async {
    await waitForKey('FirstPrint_stepBadges');
    expect(find.text('Nastavení prvního tisku'), findsOneWidget);
  }

  Future<void> tapNext() async {
    final found = await waitForKey('FirstPrint_next', timeout: const Duration(seconds: 5));
    expect(found, isTrue, reason: 'FirstPrint_next not found');
    final finder = findKey('FirstPrint_next');
    await ensureVisible(finder);
    await tap(finder);
  }

  Future<void> tapInitialPrint() async {
    await waitForKey('FirstPrint_initial_print', timeout: const Duration(seconds: 5));
    final finder = findKey('FirstPrint_initial_print');
    if (finder.evaluate().isNotEmpty) {
      await ensureVisible(finder);
    }
    await tap(finder, settle: false);
    
    // Test print proceeds automatically to the next step (evaluation) upon success
    final loaded = await waitForKey('FirstPrint_page1_on_top', timeout: const Duration(seconds: 10));
    expect(loaded, isTrue, reason: 'Should transition to evaluation step after initial print');
    await pumpSettleOrTimeout(); // Ensure any residual animations finish
  }

  Future<void> tapPage1OnTop() async {
    await waitForKey('FirstPrint_page1_on_top', timeout: const Duration(seconds: 5));
    final finder = findKey('FirstPrint_page1_on_top');
    await ensureVisible(finder);
    await tap(finder);
  }

  Future<void> tapAppendPrint() async {
    await waitForKey('FirstPrint_append_print', timeout: const Duration(seconds: 5));
    final finder = findKey('FirstPrint_append_print');
    if (finder.evaluate().isNotEmpty) {
      await ensureVisible(finder);
    }
    await tap(finder, settle: false);
  }

  Future<void> confirmAppendInstruction() async {
    final found = await waitForKey('AppendInstruction_continue', timeout: const Duration(seconds: 5));
    expect(found, isTrue, reason: 'AppendInstruction dialog should appear');
    await tap(findKey('AppendInstruction_continue'), settle: false);
  }

  Future<void> confirmPrintDialogSuccess() async {
    final found = await waitForKey('PrintConfirm_success', timeout: const Duration(seconds: 5));
    expect(found, isTrue, reason: 'Print confirmation dialog should appear');
    await tap(findKey('PrintConfirm_success'), settle: false);
    
    final completeFound = await waitForKey('FirstPrint_complete', timeout: const Duration(seconds: 5));
    expect(completeFound, isTrue, reason: 'Should transition to confirmation step');
    await pumpSettleOrTimeout();
  }

  Future<void> tapComplete() async {
    await waitForKey('FirstPrint_complete', timeout: const Duration(seconds: 5));
    final finder = findKey('FirstPrint_complete');
    if (finder.evaluate().isNotEmpty) {
      await ensureVisible(finder);
    }
    await tap(finder);
    await pumpSettleOrTimeout();
  }
}
