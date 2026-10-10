import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';
import '../diagnostics/diagnostics.dart' as diagnostics;

/// Robot for interacting with the application drawer (navigation menu).
///
/// Centralizes fragile drawer-opening affordances (icon, tooltip, AppBar
/// leading button) and provides helpers to tap items by key.
class AppDrawerRobot extends BaseRobot {
  AppDrawerRobot(super.tester);

  @override
  String get screenName => 'AppDrawer';

  @override
  String? get expectedRoute => null; // Drawer is UI widget, not a navigable screen

  @override
  Iterable<ScreenCheckpoint> get screenCheckpoints => [
        ScreenCheckpoint('Intake item', findKey('AppDrawer_intake_form')),
      ];

  /// Attempts to open the drawer using multiple affordances.
  Future<void> open() async {
    final menuByIcon = find.byIcon(Icons.menu);
    final menuByTooltip = find.byTooltip('Open navigation menu');

    if (menuByIcon.evaluate().isNotEmpty) {
      await tap(menuByIcon);
    } else if (menuByTooltip.evaluate().isNotEmpty) {
      await tap(menuByTooltip);
    } else {
      final leading = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(IconButton),
      );
      if (leading.evaluate().isNotEmpty) {
        await tap(leading.first);
      } else {
        await diagnostics.captureFailureArtifacts('drawer_open_button_not_found', tester);
        throw TestFailure('Could not find a way to open the app drawer. Captured diagnostics.');
      }
    }

    await pumpSettleOrTimeout();
  }

  Future<void> verifyOpen() async {
    await verifyScreenContract(reason: 'expected app drawer open');
  }

  /// Taps an item inside the drawer by its key string.
  Future<void> tapItem(String key) async {
    final item = findKey(key);
    if (item.evaluate().isEmpty) {
      // The intake item lives under the collapsed "ZDRAVOTNICKÝ FILTR"
      // expansion tile (`AppDrawer_filtr`). Expand first, then check for the item.
      final filtr = findKey('AppDrawer_filtr');
      if (filtr.evaluate().isNotEmpty) {
        await ensureVisible(filtr);
        await tap(filtr);
        await pumpSettleOrTimeout();
      }

      if (item.evaluate().isEmpty) {
        final found = await waitForKey(
          key,
          timeout: const Duration(seconds: 2),
          pollInterval: const Duration(milliseconds: 50),
        );
        if (!found || item.evaluate().isEmpty) {
          // Try a fallback: look for visible Czech label used in drawer
          final fallbackText = find.text('Příjímací formulář');
          if (fallbackText.evaluate().isNotEmpty) {
            await ensureVisible(fallbackText);
            await tap(fallbackText);
            await pumpSettleOrTimeout();
            return;
          }

          await diagnostics.captureFailureArtifacts('drawer_item_not_found_$key', tester);
          throw TestFailure('Drawer item "$key" not found. Captured diagnostics.');
        }
      }
    }

    await ensureVisible(item);

    // A disabled ListTile must not be silently bypassed — a real user cannot
    // tap it either. Fail loudly; callers synchronize with waitForEnabledKey.
    final widget = item.evaluate().first.widget;
    if (widget is ListTile && widget.onTap == null) {
      await diagnostics.captureFailureArtifacts('drawer_item_disabled_$key', tester);
      throw TestFailure(
        'Drawer item "$key" is disabled; wait for it to become enabled before tapping.',
      );
    }

    await tap(item);
    await pumpSettleOrTimeout();
  }

  /// Convenience: open the drawer then tap the item key.
  Future<void> openAndTap(String key) async {
    await open();
    await tapItem(key);
  }
}
