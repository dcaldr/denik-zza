import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../diagnostics/diagnostics.dart' as diagnostics;
import '../diagnostics/test_route_observer.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import '../helpers/screen_tracker.dart';

class ScreenCheckpoint {
  final String label;
  final Finder finder;

  const ScreenCheckpoint(this.label, this.finder);
}

/// Base class for all Page Object Robots.
/// Provides common interaction methods wrapped with [pumpAndSettle].
class BaseRobot {
  final WidgetTester tester;

  // --- Speed Control ---
  int _interactionRound = 0;
  
  /// Number of rounds to run at human-observable speed before switching to fast mode.
  int get slowRounds => 2;
  
  /// Returns whether the robot should interact at machine speed now.
  bool get isFastMode => _interactionRound >= slowRounds;
  
  /// Call this when a repetitive transaction/form submission completes.
  void incrementRound() => _interactionRound++;
  
  /// Injects a human-observable delay ONLY if not in fast mode.
  Future<void> humanObservationDelay() async {
    if (!isFastMode) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }
  // --------------------

  BaseRobot(this.tester);

  /// Asserts that no global or visual error states are present in the active widget tree.
  /// 
  /// This checks for:
  /// 1. [ErrorWidget] (the Flutter Red Screen of Death, which happens when a build fails)
  /// 2. [Icons.error_outline] (our standard error icon rendered during file viewer loading failures,
  ///    database transaction failures, CSV validation failures, or calibration failures)
  /// 
  /// If [allowErrorOutline] is true, ignores [Icons.error_outline] (useful for negative/error path tests).
  void assertNoErrorState({bool allowErrorOutline = false}) {
    expect(
      find.byType(ErrorWidget),
      findsNothing,
      reason: 'A Flutter ErrorWidget (Red Screen of Death) was detected in the widget tree. '
              'This indicates a widget build or layout exception occurred during the test.',
    );
    
    if (!allowErrorOutline) {
      expect(
        find.byIcon(Icons.error_outline),
        findsNothing,
        reason: 'An Icons.error_outline visual error sentinel was detected in the widget tree. '
                'This indicates a visual rendering failure, data loading failure, or toast error occurred.',
      );
    }
  }

  /// Logical name of the screen the robot expects to control.
  String get screenName => runtimeType.toString();

  /// Optional visible heading used to identify the current screen.
  /// Subclasses can override when they have a stable top-level title.
  String? get screenHeadingText => _readAppBarHeading();

  /// Expected route name for route-aware assertion (integration tests only).
  ///
  /// Auto-derived from robot class name using convention:
  /// - `EventListRobot` → `'EventListScreen'`
  /// - `ParticipantEditorRobot` → `'ParticipantEditorScreen'`
  /// - `IntakeRobot` → `'IntakeScreen'`
  ///
  /// **Convention**: Robot class name minus `'Robot'` suffix + `'Screen'` suffix.
  ///
  /// **Override if needed**: For robots with unconventional screen names:
  /// ```dart
  /// class MyRobot extends BaseRobot {
  ///   @override
  ///   String? get expectedRoute => 'CustomScreenName';
  /// }
  /// ```
  ///
  /// **Returns `null`** if class name doesn't follow naming convention,
  /// allowing tests to skip route verification (graceful degradation).
  String? get expectedRoute {
    final className = runtimeType.toString();
    if (className.endsWith('Robot')) {
      // Convert: EventListRobot → EventListScreen
      return className.replaceAll('Robot', 'Screen');
    }
    return null; // Doesn't follow convention, skip route check
  }

  /// Minimal set of widgets that must be visible for this robot's screen.
  /// Subclasses override this with 1-3 stable sentinels.
  Iterable<ScreenCheckpoint> get screenCheckpoints => const [];

  /// Compact fingerprint of the currently visible screen.
  Map<String, Object?> screenFingerprint({String? expectedScreen}) {
    final presentKeys = <String>[];
    final missingKeys = <String>[];
    for (final checkpoint in screenCheckpoints) {
      if (checkpoint.finder.evaluate().isEmpty) {
        missingKeys.add(checkpoint.label);
      } else {
        presentKeys.add(checkpoint.label);
      }
    }

    return {
      'expectedScreen': expectedScreen ?? screenName,
      'actualScreen': screenName,
      'visibleHeading': screenHeadingText,
      'presentKeys': presentKeys,
      'missingKeys': missingKeys,
    };
  }

  /// Asserts that the current route name matches the expected route.
  /// 
  /// This enables route-aware integration testing: tests loudly fail if the actual
  /// route differs from what the code and test expect.
  /// 
  /// Normalizes route names by stripping common suffixes (Page, PageScreen, Screen)
  /// to tolerate naming variance across the app (e.g., 'PrintCenterPage' matches
  /// 'PrintCenterScreen'). Keeps exact names in diagnostics for clarity.
  /// 
  /// Requires `testRouteObserver` to be registered in the app's `navigatorObservers`
  /// (set up in `integration_test/flutter_test_config.dart`).
  /// 
  /// **Returns normally** if normalized route names match.
  /// **Throws TestFailure** if they differ, with diagnostics captured.
  Future<void> assertCurrentRoute() async {
    if (expectedRoute == null) {
      // Convention not followed; skip check gracefully
      return;
    }

    final observer = ZzaAppConfig.testNavigatorObserver as TestRouteObserver?;
    if (observer == null) {
      throw TestFailure(
        'testRouteObserver not registered. '
        'Ensure ZzaAppConfig.testNavigatorObserver is set in flutter_test_config.dart',
      );
    }

    final actualRoute = observer.topRoute ?? 'UNNAMED';
    
    // Normalize both names: strip Page/PageScreen/Screen suffixes and compare base names
    String normalize(String name) {
      var s = name;
      // Strip suffixes in order (longest first to avoid partial matches)
      s = s.replaceAll('PageScreen', '');
      s = s.replaceAll('Page', '');
      s = s.replaceAll('Screen', '');
      return s.toLowerCase();
    }
    
    final normalizedExpected = normalize(expectedRoute!);
    final normalizedActual = normalize(actualRoute);
    
    if (normalizedActual != normalizedExpected) {
      await diagnostics.captureFailureArtifacts(
        'route_mismatch_${screenName}_expected_$expectedRoute',
        tester,
        extraData: {
          'expectedRoute': expectedRoute,
          'actualRoute': actualRoute,
          'normalizedExpected': normalizedExpected,
          'normalizedActual': normalizedActual,
          'robotScreenName': screenName,
          'routeHistory': observer.getHistory(limit: 10),
        },
      );
      throw TestFailure(
        'Route mismatch for $screenName: '
        'expected "$expectedRoute" (normalized: "$normalizedExpected") '
        'but got "$actualRoute" (normalized: "$normalizedActual"); '
        'route history: ${observer.getHistory(limit: 5)}',
      );
    }
  }

  /// Verifies the current screen contract and captures diagnostics if it fails.
  Future<void> verifyScreenContract({String? reason}) async {
    await pumpAndSettle();
    assertNoErrorState();

    final missing = <String>[];
    for (final checkpoint in screenCheckpoints) {
      if (checkpoint.finder.evaluate().isEmpty) {
        missing.add(checkpoint.label);
      }
    }

    if (missing.isNotEmpty) {
      await diagnostics.captureFailureArtifacts(
        'wrong_screen_$screenName',
        tester,
        extraData: screenFingerprint(),
      );
      throw TestFailure(
        '$screenName screen contract failed${reason == null ? '' : ' ($reason)'}; '
        'missing: ${missing.join(', ')}',
      );
    }

    // Passive screen visit tracking
    ScreenTracker.instance.recordVisit(screenName);
  }

  /// Verifies that a navigation action reached the expected target screen.
  /// Consolidates: execute action → pump → verify route name → verify screen → fail with diagnostics if wrong.
  ///
  /// This helper reduces duplication in all navigation actions across robots.
  /// Uses both route name verification (via `assertCurrentRoute()`) and screen contract
  /// verification to provide comprehensive, loud route-aware testing.
  ///
  /// Use like: `await verifyNavigationTo(() => tap(button), targetRobot);`
  Future<void> verifyNavigationTo(
    Future<void> Function() action,
    BaseRobot targetRobot, {
    String? reason,
  }) async {
    await action();
    // Verify both route name and screen contract
    await targetRobot.assertCurrentRoute();
    await targetRobot.verifyScreenContract(reason: reason);
  }

  String? _readAppBarHeading() {
    final appBars = find.byType(AppBar).evaluate();
    if (appBars.isEmpty) {
      return null;
    }

    final headingTexts = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(Text),
    ).evaluate();

    for (final element in headingTexts) {
      final widget = element.widget;
      if (widget is Text) {
        final text = widget.data ?? widget.textSpan?.toPlainText();
        if (text != null && text.trim().isNotEmpty) {
          return text.trim();
        }
      }
    }

    return null;
  }

  /// Helper to wait for animations to complete.
  /// Delegates to pumpSettleOrTimeout with a 10-second timeout to ensure
  /// consistent bounded behavior across all shared settle paths.
  Future<void> pumpAndSettle() async {
    await pumpSettleOrTimeout(
      timeout: const Duration(seconds: 10),
      step: const Duration(milliseconds: 100),
    );
  }

  /// Pumps a single frame without waiting for animations to settle.
  ///
  /// Use this instead of pumpAndSettle when:
  /// - You need control over timing
  /// - There are infinite animations (loaders) that prevent settling
  /// - You want faster test execution for simple operations
  Future<void> pump([Duration? duration]) async {
    await tester.pump(duration);
  }

  /// Bounded alternative to pumpAndSettle — safe when SnackBars or other
  /// ongoing animations (toasts, loaders) are still active.
  ///
  /// Pumps frames every [step] until either no pending frames remain, or
  /// [timeout] is reached. Unlike pumpAndSettle() it NEVER hangs.
  ///
  /// Use this after navigation steps where SnackBar residue from prior actions
  /// may prevent settling (e.g., after saving records, after print confirmation).
  Future<void> pumpSettleOrTimeout({
    Duration timeout = const Duration(seconds: 4),
    Duration step = const Duration(milliseconds: 100),
  }) async {
    final deadline = DateTime.now().add(timeout);
    do {
      await tester.pump(step);
    } while (DateTime.now().isBefore(deadline) && tester.binding.hasScheduledFrame);
  }

  /// Helper that uses bounded pumpSettleOrTimeout in normal mode and pump in fast mode.
  /// Use this to replace hardcoded explicit pumpAndSettle() calls.
  /// Ensures all settle paths are bounded and cannot hang indefinitely.
  Future<void> smartSettle() async {
    if (isFastMode) {
      await pump();
    } else {
      await pumpSettleOrTimeout();
    }
  }

  /// Taps a widget found by [finder] and waits for animations.
  /// If [settle] is not provided, defaults to `!isFastMode`.
  /// Set [settle] to false if tapping triggers an infinite animation (e.g., a loading spinner)
  /// to prevent pumpAndSettle from hanging indefinitely.
  Future<void> tap(Finder finder, {bool? settle}) async {
    final shouldSettle = settle ?? !isFastMode;
    await tester.tap(finder);
    if (shouldSettle) {
      await pumpAndSettle();
    } else {
      await pump();
    }
    assertNoErrorState();
  }

  /// Taps a widget but suppresses hit-test warnings. Use when the widget
  /// may be overlapped by a visual-only element that still accepts taps.
  Future<void> tapIgnoreHitTest(Finder finder, {bool? settle}) async {
    final shouldSettle = settle ?? !isFastMode;
    await tester.tap(finder, warnIfMissed: false);
    if (shouldSettle) {
      await pumpAndSettle();
    } else {
      await pump();
    }
    assertNoErrorState();
  }

  /// Dismisses the changelog dialog if present, with a brief observation
  /// delay so the dialog is visually observable during early test rounds.
  Future<void> dismissChangelogIfPresent() async {
    await pumpAndSettle();
    final continueButton = find.byKey(const Key('ChangelogDialog_continue'));
    if (continueButton.evaluate().isNotEmpty) {
      await humanObservationDelay();
      await tester.tap(continueButton.first);
      await pumpAndSettle();
    }
  }

  /// Enters text into a widget found by [finder] and waits.
  /// If [settle] is not provided, defaults to `!isFastMode`.
  /// Set [settle] to false if typing triggers an infinite animation.
  Future<void> enterText(Finder finder, String text, {bool? settle}) async {
    final shouldSettle = settle ?? !isFastMode;
    await tester.enterText(finder, text);
    if (shouldSettle) {
      await pumpAndSettle();
    } else {
      await pump();
    }
    assertNoErrorState();
  }

  /// Waits for a text field to be completely cleared after an async save operation.
  /// 
  /// This is critical for repeating forms (like Intake or New Record) that 
  /// clear controllers in-place instead of popping the route. Otherwise, 
  /// robot loops race the async form clearing.
  Future<bool> waitForFieldToClear(
    Finder finder, {
    Duration timeout = const Duration(seconds: 5),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsed < timeout) {
      final widgets = finder.evaluate();
      if (widgets.isNotEmpty) {
        final widget = widgets.first.widget;
        if (widget is TextField) {
          if ((widget.controller?.text ?? '').isEmpty) return true;
        } else if (widget is TextFormField) {
          if ((widget.controller?.text ?? '').isEmpty) return true;
        }
      }
      await pump(pollInterval);
    }
    return false;
  }

  /// Unified method for selecting an item from an autocomplete dropdown.
  /// 
  /// [inputField] The finder for the text field.
  /// [searchText] The text to type into the field to trigger the dropdown.
  /// [selectionText] The exact text of the dropdown option to tap. Defaults to [searchText].
  Future<void> selectAutocompleteItem(
    Finder inputField, 
    String searchText, 
    {String? selectionText}
  ) async {
    final targetText = selectionText ?? searchText;
    
    await tap(inputField, settle: false);
    
    // Use the smart enterText wrapper (with settle: false) to respect human observation speed
    await enterText(inputField, searchText, settle: false);

    var dropdownFound = await waitForAnyText(
      targetText,
      timeout: const Duration(seconds: 3),
      pollInterval: const Duration(milliseconds: 50),
    );

    if (!dropdownFound) {
      await enterText(inputField, '', settle: false);
      await pump(const Duration(milliseconds: 50));
      dropdownFound = await waitForAnyText(
        targetText,
        timeout: const Duration(seconds: 5),
        pollInterval: const Duration(milliseconds: 50),
      );
    }

    if (!dropdownFound) {
      throw StateError('BaseRobot: No autocomplete suggestion found for "$targetText"');
    }


    // Tap the suggestion (use .last to get dropdown, not any input echo).
    await tester.tap(find.text(targetText).last);
    
    // Wait for dropdown to close and value to populate
    await smartSettle();
  }

  /// Scrolls to make a widget visible before interaction.
  ///
  /// Use this before tapping widgets that may be off-screen due to
  /// responsive layout changes (e.g., restrictions list expanding).
  Future<void> ensureVisible(Finder finder) async {
    await tester.ensureVisible(finder);
    await pump();
  }

  /// Helper to find a widget by its Key String.
  Finder findKey(String key) => find.byKey(Key(key));

  /// Helper to find a widget by Icon data.
  Finder findIcon(IconData icon) => find.byIcon(icon);

  /// Helper to find a widget by Text content.
  Finder findText(String text) => find.text(text);

  /// Waits for a widget with the given key to appear.
  ///
  /// Use this instead of pumpAndSettle when there are infinite animations
  /// (like CircularProgressIndicator) that prevent settling.
  ///
  /// Returns true if widget was found within timeout, false otherwise.
  ///
  /// Example:
  /// ```dart
  /// final found = await waitForKey('ParticipantList_container');
  /// expect(found, isTrue);
  /// ```
  Future<bool> waitForKey(
    String key, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    final finder = findKey(key);

    // Check immediately before pumping (avoids wasting one poll cycle
    // when widget is already present).
    if (finder.evaluate().isNotEmpty) return true;

    while (stopwatch.elapsed < timeout) {
      await pump(pollInterval);
      if (finder.evaluate().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  /// Waits for text to appear in the widget tree.
  ///
  /// Use this instead of pumpAndSettle when there are infinite animations
  /// (like CircularProgressIndicator) that prevent settling.
  ///
  /// Returns true if text was found within timeout, false otherwise.
  ///
  /// Example:
  /// ```dart
  /// final found = await waitForText('Karel Čapek');
  /// expect(found, isTrue, reason: 'Participant should appear in list');
  /// ```
  Future<bool> waitForText(
    String text, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    final finder = findText(text);

    if (finder.evaluate().isNotEmpty) return true;

    while (stopwatch.elapsed < timeout) {
      await pump(pollInterval);
      if (finder.evaluate().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  /// Waits for a widget with the given text to appear.
  ///
  /// Use when the text may appear multiple times or in overlays.
  /// Returns true if at least one widget is found within timeout.
  Future<bool> waitForAnyText(
    String text, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    final finder = find.text(text);

    if (finder.evaluate().isNotEmpty) return true;

    while (stopwatch.elapsed < timeout) {
      await pump(pollInterval);
      if (finder.evaluate().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  /// Waits for a widget with the given key to be both present AND enabled.
  ///
  /// For ListTile items, "enabled" means onTap != null.
  /// Use this when UI conditionally disables menu items based on async state
  /// (e.g., AppDrawer intake item disabled until event+participants load).
  ///
  /// Returns true if widget found with onTap != null, false if timeout/not found.
  ///
  /// Example: Drawer intake item disabled until FutureBuilder resolves
  /// ```dart
  /// final enabled = await waitForEnabledKey('AppDrawer_intake_form');
  /// expect(enabled, isTrue, reason: 'Intake should be enabled after event loads');
  /// ```
  Future<bool> waitForEnabledKey(
    String key, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    final finder = findKey(key);

    // Check immediately before entering poll loop
    if (finder.evaluate().isNotEmpty) {
      final widget = finder.evaluate().first.widget;
      if (widget is ListTile && widget.onTap != null) {
        return true;
      }
    }

    while (stopwatch.elapsed < timeout) {
      await pump(pollInterval);
      if (finder.evaluate().isNotEmpty) {
        final widget = finder.evaluate().first.widget;
        if (widget is ListTile && widget.onTap != null) {
          return true;
        }
      }
    }
    return false;
  }

  /// Helper to confirm date picker dialogs.
  Future<void> confirmDatePicker() async {
    // Try standard material "OK" (English/Default)
    if (find.text('OK').evaluate().isNotEmpty) {
      await tap(find.text('OK'));
      await pumpAndSettle();
      return;
    }
    // Try "Uložit"
    if (find.text('Uložit').evaluate().isNotEmpty) {
      await tap(find.text('Uložit'));
      await pumpAndSettle();
      return;
    }
    // Try "Vybrat"
    if (find.text('Vybrat').evaluate().isNotEmpty) {
      await tap(find.text('Vybrat'));
      await pumpAndSettle();
      return;
    }
  }

  // ==================== DRAWER NAVIGATION ====================

  /// Opens the app drawer strictly on the currently active route.
  ///
  /// Prevents opening drawers on inactive background routes which would lead
  /// to hidden UI and stalled animations (robotic tests failing silently).
  Future<void> openDrawer() async {
    await dismissChangelogIfPresent();
    final scaffoldElements = find.byType(Scaffold).evaluate().toList();
    for (var element in scaffoldElements.reversed) {
      final route = ModalRoute.of(element);
      if (route != null && route.isCurrent) {
        final scaffoldState = (element as StatefulElement).state as ScaffoldState;
        scaffoldState.openDrawer();
        await pumpAndSettle();
        return;
      }
    }

    // Fallback: tap menu icon if ScaffoldState approach fails
    final menuIcon = find.byIcon(Icons.menu);
    if (menuIcon.evaluate().isNotEmpty) {
      await tester.tap(menuIcon.first);
      await pumpAndSettle();
      return;
    }

    throw TestFailure('No active topmost Scaffold found to open drawer');
  }

  /// Ensures a Drawer is available by popping routes if needed.
  ///
  /// Some flows (e.g., Print Center) use sub-screens without a Drawer.
  /// This navigates back until the *active top-most* Scaffold has a Drawer.
  Future<void> ensureDrawerAvailable({int maxBack = 3}) async {
    for (int i = 0; i < maxBack; i++) {
      final scaffoldFinder = find.byType(Scaffold);
      if (scaffoldFinder.evaluate().isNotEmpty) {
        // Only check if the TOPMOST ACTIVE route's Scaffold has a drawer
        bool topHasDrawer = false;
        for (var element in scaffoldFinder.evaluate().toList().reversed) {
          final route = ModalRoute.of(element);
          if (route != null && route.isCurrent) {
            final widget = element.widget as Scaffold;
            if (widget.drawer != null) {
              topHasDrawer = true;
            }
            break; // Found the topmost scaffold, no need to look further
          }
        }
        
        if (topHasDrawer) {
          return;
        }
      }
      
      try {
        await tester.pageBack();
      } catch (_) {
        final handled = await tester.binding.handlePopRoute();
        if (!handled) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        }
      }
      await pumpAndSettle();
    }
    
    // Final check
    final scaffolds = find.byType(Scaffold).evaluate().toList();
    bool finalHasDrawer = false;
    for (var element in scaffolds.reversed) {
      final route = ModalRoute.of(element);
      if (route != null && route.isCurrent) {
        final widget = element.widget as Scaffold;
        if (widget.drawer != null) {
          finalHasDrawer = true;
        }
        break;
      }
    }
    if (!finalHasDrawer) {
      throw TestFailure('Drawer not available on active route after navigating back');
    }
  }

  /// Taps the Intake Form item in the drawer.
  ///
  /// Requires drawer to be open first.
  Future<void> tapDrawerIntakeForm() async {
    await tap(findKey('AppDrawer_intake_form'));
  }

  /// Taps the New Record item in the drawer.
  Future<void> tapDrawerNewRecord() async {
    await tap(findKey('AppDrawer_new_record'));
  }

  /// Taps the Print Center item in the drawer.
  Future<void> tapDrawerPrintCenter() async {
    await tap(findKey('AppDrawer_print_center'));
  }

  /// Navigates to Intake Form via drawer.
  ///
  /// Opens drawer, expands the medical section, and taps intake form button.
  /// IntakeForm is inside a collapsed ExpansionTile (ZDRAVOTNICKÝ FILTR).
  Future<void> navigateToIntakeForm() async {
    await ensureDrawerAvailable();
    await openDrawer();
    // Expand the medical section first (intake form is inside this ExpansionTile)
    await tap(findKey('AppDrawer_filtr'));
    await pumpAndSettle();
    await tapDrawerIntakeForm();
  }

  /// Navigates to New Record Page via drawer.
  Future<void> navigateToNewRecordPage() async {
    await ensureDrawerAvailable();
    await openDrawer();
    await tapDrawerNewRecord();
  }

  /// Navigates to Print Center via drawer.
  Future<void> navigateToPrintCenter() async {
    await ensureDrawerAvailable();
    await openDrawer();
    await tapDrawerPrintCenter();
  }

  /// Navigates to Event List via drawer.
  ///
  /// Expands the "PŘÍPRAVA AKCE" section first, then taps Event List.
  Future<void> navigateToEventList() async {
    await ensureDrawerAvailable();
    await openDrawer();
    // Expand the preparation section first (event list is inside this ExpansionTile)
    await tap(findKey('AppDrawer_priprava'));
    await pumpAndSettle();
    await tap(findKey('AppDrawer_event_list'));
  }
}
