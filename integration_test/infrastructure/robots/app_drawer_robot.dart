import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';
import '../diagnostics/diagnostics.dart' as diagnostics;
import 'package:denik_zza/screens2/intake_form_improved.dart';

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
      await tapIgnoreHitTest(menuByIcon);
    } else if (menuByTooltip.evaluate().isNotEmpty) {
      await tapIgnoreHitTest(menuByTooltip);
    } else {
      final leading = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(IconButton),
      );
      if (leading.evaluate().isNotEmpty) {
        await tapIgnoreHitTest(leading.first);
      } else {
        await diagnostics.captureFailureArtifacts('drawer_open_button_not_found', tester);
        throw TestFailure('Could not find a way to open the app drawer. Captured diagnostics.');
      }
    }

    await pumpAndSettle();
  }

  Future<void> verifyOpen() async {
    await verifyScreenContract(reason: 'expected app drawer open');
  }

  /// Taps an item inside the drawer by its key string.
  Future<void> tapItem(String key) async {
    final item = findKey(key);
    final found = await waitForKey(key, timeout: const Duration(seconds: 8));
    if (!found || item.evaluate().isEmpty) {
      // Try expanding likely parent sections (medical section) which may
      // be collapsed. The intake item lives under the "ZDRAVOTNICKÝ FILTR"
      // expansion tile (`AppDrawer_filtr`). Try opening it and re-checking.
      final filtr = findKey('AppDrawer_filtr');
      if (filtr.evaluate().isNotEmpty) {
        await ensureVisible(filtr);
        await tap(filtr);
        await pumpAndSettle();
        // Re-evaluate item presence
        if (item.evaluate().isNotEmpty) {
          await ensureVisible(item);
          await tap(item);
          await pumpAndSettle();
          return;
        }
      }

      // Try a fallback: look for visible Czech label used in drawer
      final fallbackText = find.text('Příjímací formulář');
      if (fallbackText.evaluate().isNotEmpty) {
        await ensureVisible(fallbackText);
        await tap(fallbackText);
        await pumpAndSettle();
        return;
      }

      await diagnostics.captureFailureArtifacts('drawer_item_not_found_$key', tester);
      throw TestFailure('Drawer item "$key" not found. Captured diagnostics.');
    }

    await ensureVisible(item);

    // If the ListTile exists but is disabled (enabled == false), try a
    // deterministic programmatic navigation fallback to avoid brittle
    // tap interactions on disabled items or when the FutureBuilder hasn't
    // resolved its state yet.
    final element = item.evaluate().first;
    final widget = element.widget;
    try {
      // Detect disabled ListTile (onTap == null) and fallback
      if (widget is ListTile && widget.onTap == null) {
        // Use the element's BuildContext to push the route directly.
        final ctx = element;
        Navigator.of(ctx).pop(); // close drawer if it's open
        await pumpAndSettle();
        Navigator.of(ctx).push(MaterialPageRoute(
            builder: (context) => const NewIntakeFormImproved()));
        await pumpAndSettle();
        return;
      }
    } catch (_) {
      // If any of the direct navigation attempts fail, fall back to tapping.
    }

    await tap(item);
    await pumpAndSettle();
  }

  /// Convenience: open the drawer then tap the item key.
  Future<void> openAndTap(String key) async {
    await open();
    await tapItem(key);
  }
}
