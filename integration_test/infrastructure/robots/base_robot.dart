import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../diagnostics/diagnostics.dart' as diagnostics;
import '../diagnostics/test_route_observer.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import '../helpers/bounded_settle.dart' as bounded_settle;
import '../helpers/bounded_settle.dart' show boundedSettle;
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
  ///
  /// When a sentinel is found, the failure message also includes the visible
  /// on-screen texts, so the actual error ("file not found" vs "PDF rendering"
  /// vs "save error") is named instead of just the icon.
  ///
  /// [Icons.error_outline] icons inside [CenterToast] widgets are excluded —
  /// those are user-facing save-failure messages, not rendering failures.
  void assertNoErrorState({bool allowErrorOutline = false}) {
    final redScreen = find.byType(ErrorWidget);
    if (redScreen.evaluate().isNotEmpty) {
      expect(
        redScreen,
        findsNothing,
        reason:
            'A Flutter ErrorWidget (Red Screen of Death) was detected in the widget tree. '
            'This indicates a widget build or layout exception occurred during the test. '
            'Visible error context: ${visibleErrorTexts()}',
      );
    }

    if (!allowErrorOutline) {
      final allErrors = find.byIcon(Icons.error_outline).evaluate();
      final realErrors = allErrors.where(
        (el) => !_hasAncestorWithKey(el, const Key('CenterToast_container')),
      );
      if (realErrors.isNotEmpty) {
        throw TestFailure(
            'An Icons.error_outline visual error sentinel was detected in the widget tree. '
            'This indicates a visual rendering failure, data loading failure, or toast error occurred. '
            'Visible error context: ${visibleErrorTexts()}');
      }
    }
  }

  /// Returns true if [element] has an ancestor whose widget.key equals [target].
  bool _hasAncestorWithKey(Element element, Key target) {
    bool found = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget.key == target) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  /// Snapshot of the on-screen text, used to identify which error occurred.
  String visibleErrorTexts() {
    final texts = <String>[];
    for (final element in find.byType(Text).evaluate()) {
      final widget = element.widget as Text;
      final text = (widget.data ?? widget.textSpan?.toPlainText() ?? '').trim();
      if (text.isNotEmpty) texts.add(text);
      if (texts.length >= 30) break;
    }
    return texts.join(' | ');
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
  /// Uses waitForCondition so that async data loading (e.g. database query behind
  /// a CircularProgressIndicator) has time to settle deterministically across both
  /// fast desktop and slower emulated mobile environments.
  Future<void> verifyScreenContract({
    String? reason,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    await pumpAndSettle();
    assertNoErrorState();

    final allCheckpointsPresent = await waitForCondition(
      () => screenCheckpoints.every((cp) => cp.finder.evaluate().isNotEmpty),
      timeout: timeout,
    );

    final missing = <String>[];
    for (final checkpoint in screenCheckpoints) {
      if (checkpoint.finder.evaluate().isEmpty) {
        missing.add(checkpoint.label);
      }
    }

    if (!allCheckpointsPresent || missing.isNotEmpty) {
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

    final headingTexts = find
        .descendant(
          of: find.byType(AppBar),
          matching: find.byType(Text),
        )
        .evaluate();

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

  /// Checks whether an EditableText currently holds primary focus.
  /// Delegates to canonical implementation in [bounded_settle.dart].
  bool isEditableTextFocused() => bounded_settle.isEditableTextFocused();

  /// Bounded alternative to pumpAndSettle — safe when SnackBars or other
  /// ongoing animations (toasts, loaders) are still active.
  ///
  /// Pumps frames every [step] until either no pending frames remain, or
  /// [timeout] is reached. Unlike pumpAndSettle() it NEVER hangs.
  /// Delegates to canonical [boundedSettle] implementation.
  Future<void> pumpSettleOrTimeout({
    Duration timeout = const Duration(seconds: 4),
    Duration step = const Duration(milliseconds: 100),
  }) async {
    await boundedSettle(tester, timeout: timeout, step: step);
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

  /// Dismisses the software keyboard and active focus, restoring the viewport.
  Future<void> unfocus() async {
    if (FocusManager.instance.primaryFocus?.hasFocus ?? false) {
      FocusManager.instance.primaryFocus?.unfocus();
      await pumpSettleOrTimeout();
    }
  }

  /// Taps a widget found by [finder] and waits for animations.
  /// If [settle] is not provided, defaults to `!isFastMode`.
  /// Set [settle] to false when the tap triggers an infinite animation (spinner)
  /// that would block settling.
  /// If [autoScroll] is true (default), the widget is scrolled into view first.
  Future<void> tap(Finder finder,
      {bool? settle, bool autoScroll = true}) async {
    if (autoScroll) {
      await ensureVisible(finder);
    }
    if (!isHittable(finder)) {
      throw TestFailure(diagnoseInteractionFailure(finder, 'tap'));
    }
    final shouldSettle = settle ?? !isFastMode;
    await tester.tap(finder);
    if (shouldSettle) {
      await pumpAndSettle();
    } else {
      await pump();
    }
    assertNoErrorState();
  }

  /// Whether [finder]'s center currently receives pointer events (hit-test).
  ///
  /// This is the ground truth for "can I interact with it" — it accounts for
  /// every kind of covering (SnackBars, dialogs, the keyboard, the intake
  /// bottom bar, a horizontal PageView) without modelling any of them.
  bool isHittable(Finder finder) {
    final elements = finder.evaluate();
    if (elements.isEmpty) return false;
    final renderObject = elements.first.renderObject;
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;
    final center =
        renderObject.localToGlobal(renderObject.size.center(Offset.zero));
    final result = HitTestResult();
    tester.binding.hitTestInView(result, center, tester.view.viewId);
    return result.path.any((entry) => entry.target == renderObject);
  }

  bool _isHittable(Finder finder) => isHittable(finder);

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

  /// Enters text into the field found by [finder] and guarantees it landed.
  ///
  /// Ensures the field is hittable, taps it to focus, then types. The explicit
  /// tap is required: [WidgetTester.enterText] alone does not replace existing
  /// text on a field that isn't already focused. Verifies the controller holds
  /// [text] and retries the *type* step once (flutter/flutter#134604: a second
  /// enterText on the same field is silently dropped). Throws otherwise.
  Future<void> enterText(
    Finder finder,
    String text, {
    bool? settle,
    String? expectedText,
  }) async {
    final shouldSettle = settle ?? !isFastMode;
    final verificationText = expectedText ?? text;
    await ensureVisible(finder);
    await _typeInto(finder, text);
    if (!await _waitForFieldText(finder, verificationText)) {
      // Stale IME connection: refocus and retype this field only.
      await unfocus();
      await pumpSettleOrTimeout();
      await ensureVisible(finder);
      await _typeInto(finder, text);
      if (!await _waitForFieldText(finder, verificationText)) {
        final diag = diagnoseInteractionFailure(finder, 'enterText("$text")');
        throw TestFailure(
          'enterText: field did not accept "$text" '
          '(expected "$verificationText", controller holds '
          '"${readFieldText(finder)}")\n$diag',
        );
      }
    }
    if (shouldSettle) {
      // Focused field: bounded settle to allow formatters/listeners to process
      // without burning full pumpAndSettle timeout on cursor blink.
      await pumpSettleOrTimeout(timeout: const Duration(milliseconds: 500));
    } else {
      await pump();
    }
    assertNoErrorState();
  }

  /// Focuses [finder] (tap) and types [text] into it.
  ///
  /// The tap is mandatory: [WidgetTester.enterText] does not replace existing
  /// text on an unfocused field.
  Future<void> _typeInto(Finder finder, String text) async {
    await tester.tap(finder);
    await tester.enterText(finder, text);
  }

  /// Reads the current text of the text field matched by [finder].
  String readFieldText(Finder finder) {
    final editable =
        find.descendant(of: finder, matching: find.byType(EditableText));
    if (editable.evaluate().isNotEmpty) {
      return (editable.evaluate().first.widget as EditableText).controller.text;
    }
    if (finder.evaluate().isNotEmpty) {
      final widget = finder.evaluate().first.widget;
      if (widget is EditableText) return widget.controller.text;
      if (widget is TextField) return widget.controller?.text ?? '';
      if (widget is TextFormField) return widget.controller?.text ?? '';
    }
    return '';
  }

  Future<bool> _waitForFieldText(Finder finder, String expected) {
    return waitForCondition(
      () => finder.evaluate().isNotEmpty && readFieldText(finder) == expected,
      timeout: const Duration(seconds: 2),
      pollInterval: const Duration(milliseconds: 50),
    );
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
  }) {
    return waitForCondition(
      () => finder.evaluate().isNotEmpty && readFieldText(finder).isEmpty,
      timeout: timeout,
      pollInterval: pollInterval,
    );
  }

  /// Unified method for selecting an item from an autocomplete dropdown.
  ///
  /// [inputField] The finder for the text field.
  /// [searchText] The text to type into the field to trigger the dropdown.
  /// [selectionText] The exact text of the dropdown option to tap. Defaults to [searchText].
  Future<void> selectAutocompleteItem(Finder inputField, String searchText,
      {String? selectionText}) async {
    final targetText = selectionText ?? searchText;

    // enterText taps-to-focus and verifies delivery.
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
      final diag = diagnoseInteractionFailure(
        inputField,
        'selectAutocompleteItem("$targetText")',
      );
      throw StateError(
          'BaseRobot: No autocomplete suggestion found for "$targetText" '
          '(typed "$searchText").\n$diag');
    }

    // Tap the suggestion (use .last to get the dropdown, not the input echo).
    // Scroll only if the option is obscured (e.g. by Android soft keyboard).
    final optionFinder = find.text(targetText).last;
    if (!isHittable(optionFinder)) {
      await ensureVisible(optionFinder);
    }
    await tap(optionFinder, settle: false, autoScroll: false);

    // Wait for dropdown to close and value to populate
    await smartSettle();
  }

  /// Generates a rich diagnostic summary of why an interaction failed.
  /// Includes active route, robot screen, viewport dimensions, finder matches,
  /// element bounding boxes, hit-test interception path, and on-screen text snapshot.
  String diagnoseInteractionFailure(Finder finder, String action) {
    final buffer = StringBuffer();
    buffer.writeln('$action failed for $finder:');

    final observer = ZzaAppConfig.testNavigatorObserver as TestRouteObserver?;
    final route = observer?.topRoute ?? 'Unknown route';
    buffer.writeln('  Active Route: $route');
    buffer.writeln('  Robot Screen: $screenName (Heading: "${screenHeadingText ?? 'none'}")');

    final view = tester.view;
    final viewSize = view.physicalSize / view.devicePixelRatio;
    buffer.writeln('  Viewport Size: ${viewSize.width.toStringAsFixed(1)} x ${viewSize.height.toStringAsFixed(1)}');

    final elements = finder.evaluate().toList();
    buffer.writeln('  Found Elements: ${elements.length}');

    if (elements.isEmpty) {
      buffer.writeln('  Cause: Target widget not found in widget tree.');
    } else {
      for (int i = 0; i < elements.length; i++) {
        final el = elements[i];
        final ro = el.renderObject;
        buffer.write('  Element #$i: ${el.widget.runtimeType}');
        if (el.widget.key != null) buffer.write(' key=${el.widget.key}');
        if (ro is RenderBox && ro.hasSize) {
          final origin = ro.localToGlobal(Offset.zero);
          final size = ro.size;
          final center = ro.localToGlobal(size.center(Offset.zero));
          buffer.writeln();
          buffer.writeln('    Bounds: origin=(${origin.dx.toStringAsFixed(1)}, ${origin.dy.toStringAsFixed(1)}), size=(${size.width.toStringAsFixed(1)}, ${size.height.toStringAsFixed(1)})');
          buffer.writeln('    Center: (${center.dx.toStringAsFixed(1)}, ${center.dy.toStringAsFixed(1)})');

          final hitResult = HitTestResult();
          tester.binding.hitTestInView(hitResult, center, view.viewId);
          final hitTargets = hitResult.path
              .map((entry) => entry.target.runtimeType.toString())
              .take(5)
              .toList();
          final hitsSelf = hitResult.path.any((entry) => entry.target == ro);
          buffer.writeln('    Hittable at center: $hitsSelf (Hit path: ${hitTargets.join(' -> ')})');
          if (!hitsSelf) {
            buffer.writeln('    Covered or intercepted by: ${hitTargets.firstOrNull ?? 'none'}');
          }
        } else {
          buffer.writeln(' (no RenderBox or zero size)');
        }
      }
    }

    buffer.writeln('  Visible On-screen Texts:');
    buffer.writeln('    ${visibleErrorTexts()}');
    return buffer.toString();
  }

  /// Brings [finder] into a state where it can actually be interacted with.
  ///
  /// The invariant is **hittability** (via [_isHittable]), not a rectangle:
  /// it loops — dismiss the keyboard, scroll into view, re-check — until the
  /// widget receives pointer events. That handles nested scrollables, the
  /// intake PageView, the on-screen keyboard, bottom bars and lingering
  /// overlays uniformly, and throws loudly if the widget cannot be reached.
  Future<void> ensureVisible(
    Finder finder, {
    double alignment = 0.5,
    bool dismissKeyboard = true,
  }) async {
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    while (DateTime.now().isBefore(deadline)) {
      if (_isHittable(finder)) return;
      await _scrollToward(finder,
          alignment: alignment, dismissKeyboard: dismissKeyboard);
      await pumpSettleOrTimeout();
    }
    if (!_isHittable(finder)) {
      final diag = diagnoseInteractionFailure(finder, 'ensureVisible');
      throw TestFailure(diag);
    }
  }

  /// One scroll step toward making [finder] hittable.
  ///
  /// Dismisses the keyboard first so the full viewport is available, then uses
  /// the framework's [Scrollable.ensureVisible] (which walks *all* enclosing
  /// scrollables). If the widget is not built yet (lazy list) it drags the
  /// nearest vertical scrollable instead.
  Future<void> _scrollToward(
    Finder finder, {
    required double alignment,
    required bool dismissKeyboard,
  }) async {
    if (dismissKeyboard) {
      await unfocus();
    }
    if (finder.evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(
        tester.element(finder.first),
        alignment: alignment,
        duration: const Duration(milliseconds: 200),
      );
      return;
    }
    final verticalScrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    if (verticalScrollable.evaluate().isNotEmpty) {
      final scrollableBox =
          tester.renderObject<RenderBox>(verticalScrollable.first);
      final dragOrigin = Offset(
        scrollableBox.size.width / 2,
        scrollableBox.size.height - 20,
      );
      await tester.dragFrom(dragOrigin, const Offset(0, -150));
    }
  }

  /// Helper to find a widget by its Key String.
  Finder findKey(String key) => find.byKey(Key(key));

  /// Helper to find a widget by Icon data.
  Finder findIcon(IconData icon) => find.byIcon(icon);

  /// Helper to find a widget by Text content.
  Finder findText(String text) => find.text(text);

  /// Generic condition-based wait. Polls [condition] with fixed-interval pumps
  /// (never waits on hasScheduledFrame, so a focused field's cursor blink
  /// cannot starve the loop).
  ///
  /// This is the single waiting primitive: all `waitFor*` helpers delegate here.
  Future<bool> waitForCondition(
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    if (condition()) return true;
    final stopwatch = Stopwatch()..start();
    while (stopwatch.elapsed < timeout) {
      await pump(pollInterval);
      if (condition()) return true;
    }
    return false;
  }

  /// Waits for a widget with the given key to appear.
  ///
  /// Use this instead of pumpAndSettle when there are infinite animations
  /// (like CircularProgressIndicator) that prevent settling.
  ///
  /// Returns true if widget was found within timeout, false otherwise.
  Future<bool> waitForKey(
    String key, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) {
    return waitForCondition(
      () => findKey(key).evaluate().isNotEmpty,
      timeout: timeout,
      pollInterval: pollInterval,
    );
  }

  /// Waits for text to appear in the widget tree.
  Future<bool> waitForText(
    String text, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) {
    return waitForCondition(
      () => findText(text).evaluate().isNotEmpty,
      timeout: timeout,
      pollInterval: pollInterval,
    );
  }

  /// Waits for a widget with the given text to appear.
  ///
  /// Use when the text may appear multiple times or in overlays.
  Future<bool> waitForAnyText(
    String text, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) {
    return waitForCondition(
      () => find.text(text).evaluate().isNotEmpty,
      timeout: timeout,
      pollInterval: pollInterval,
    );
  }

  /// Waits for a widget with the given key to be both present AND enabled.
  ///
  /// For ListTile items, "enabled" means onTap != null. Used when the UI
  /// conditionally disables items based on async state (e.g., AppDrawer items).
  Future<bool> waitForEnabledKey(
    String key, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) {
    bool enabled() {
      final finder = findKey(key);
      if (finder.evaluate().isEmpty) return false;
      final widget = finder.evaluate().first.widget;
      return widget is ListTile && widget.onTap != null;
    }

    return waitForCondition(enabled,
        timeout: timeout, pollInterval: pollInterval);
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
        final scaffoldState =
            (element as StatefulElement).state as ScaffoldState;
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
      throw TestFailure(
          'Drawer not available on active route after navigating back');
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
    await pumpSettleOrTimeout();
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
    await tap(findKey('AppDrawer_priprava'));
    await pumpSettleOrTimeout();
    await tap(findKey('AppDrawer_event_list'));
  }
}
