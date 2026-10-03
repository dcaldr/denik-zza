import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/utils/app_logger.dart';

/// Pumps frames until the widget defined by [finder] is no longer present in the widget tree.
///
/// This is a robust way to wait for transient UI elements (like loading spinners)
/// to disappear without using brittle [Future.delayed] or potentially hanging [pumpAndSettle].
///
/// [timeout] defaults to 10 seconds.
/// Throws a [TestFailure] if the widget is still present after the timeout.
Future<void> pumpUntilGone(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  AppLogger.l.d('pumpUntilGone START finder=$finder timeout=${timeout.inMilliseconds}ms');
  bool found = finder.evaluate().isNotEmpty;

  int loop = 0;
  while (found && DateTime.now().isBefore(end)) {
    // Pump a single frame with duration to advance clock and process timers (e.g. Drift)
    await tester.pump(const Duration(milliseconds: 100));
    found = finder.evaluate().isNotEmpty;
    loop++;
    if (loop % 20 == 0) {
      AppLogger.l.t('pumpUntilGone looping ($loop) hasScheduledFrame=${tester.binding.hasScheduledFrame}');
    }
  }


  if (found) {
    AppLogger.l.w('pumpUntilGone TIMED OUT finder=$finder after ${timeout.inSeconds}s');
    throw TestFailure('Timed out waiting for $finder to disappear');
  }
}

/// Pumps frames until the widget defined by [finder] is present in the widget tree.
///
/// This is a robust, dynamic way to wait for delayed UI population
/// (like Drift stream emissions) without brittle loops or [Future.delayed].
///
/// [timeout] defaults to 10 seconds.
/// Throws a [TestFailure] if the widget is not present after the timeout.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  AppLogger.l.d('pumpUntilFound START finder=$finder timeout=${timeout.inMilliseconds}ms');
  bool found = finder.evaluate().isNotEmpty;

  int loop = 0;
  while (!found && DateTime.now().isBefore(end)) {
    // Drift Streams cross isolate/asynchronous boundaries. We MUST yield to the real 
    // Dart event loop to prevent FakeAsync from starving the database read operations!
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
    found = finder.evaluate().isNotEmpty;
    loop++;
    if (loop % 20 == 0) {
      AppLogger.l.t('pumpUntilFound looping ($loop) hasScheduledFrame=${tester.binding.hasScheduledFrame}');
    }
  }


  if (!found) {
    AppLogger.l.w('pumpUntilFound TIMED OUT finder=$finder after ${timeout.inSeconds}s');
    throw TestFailure('Timed out waiting for $finder to appear');
  }
}

/// A "Drift-safe" replacement for [WidgetTester.pumpAndSettle].
///
/// Standard [pumpAndSettle] may hang if background timers (Drift isolates)
/// are waiting for time to pass, as [pump] without duration freezes the clock.
///
/// This helper pumps with a 100ms duration step.
Future<int> pumpAndSettleWithDuration(
  WidgetTester tester, {
  Duration duration = const Duration(milliseconds: 100),
  EnginePhase phase = EnginePhase.sendSemanticsUpdate,
  Duration timeout = const Duration(seconds: 5),
}) async {
  int count = 0;
  final end = DateTime.now().add(timeout);
  AppLogger.l.d('pumpAndSettleWithDuration START duration=${duration.inMilliseconds}ms timeout=${timeout.inSeconds}s');
  
  // Initial pump
  await tester.pump(duration, phase);
  count++;

  while (tester.binding.hasScheduledFrame && DateTime.now().isBefore(end)) {
    await tester.pump(duration, phase);
    count++;
    if (count % 20 == 0) {
      AppLogger.l.t('pumpAndSettleWithDuration loop count=$count hasScheduledFrame=${tester.binding.hasScheduledFrame} elapsedMs=${DateTime.now().difference(end).inMilliseconds.abs()}');
    }
  }

  if (tester.binding.hasScheduledFrame) {
    AppLogger.l.w('pumpAndSettleWithDuration TIMED OUT after ${timeout.inSeconds}s with scheduled frames still pending');
    throw TestFailure('pumpAndSettleWithDuration timed out after ${timeout.inSeconds}s; frames are still scheduled (active ticker/animation).');
  }

  AppLogger.l.d('pumpAndSettleWithDuration COMPLETE count=$count');
  
  return count;
}

/// A centralized emergency fallback for setting explicitly dimensioned surfaces.
/// 
/// ⚠️ ANTI-PATTERN WARNING: Hardcoding surface sizes in Widget tests is generally 
/// a bad practice and should be avoided. Tests should ideally be responsive and 
/// agnostic to absolute pixel coordinates.
/// 
/// 🚨 USE CASE: This is meant STRICTLY as an emergency bypass for the `printing` 
/// package's `PdfPreview` widget, which enters catastrophic infinite Measure 
/// loops when rendered in headless test zones without explicit geometric bounds.
/// DO NOT use this to fix generic layout overflows.
Future<void> applyPdfPreviewSurfaceWorkaround(WidgetTester tester) async {
  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });

  // 1280x720 is the standard Flutter desktop `run` default. We define it once 
  // here to prevent scattering magic numbers across the codebase.
  await tester.binding.setSurfaceSize(const Size(1280, 720));
  
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('net.nfet.printing'),
    (MethodCall call) async {
      if (call.method == 'printingInfo') {
        return {
          'directPrint': true,
          'dynamicLayout': true,
          'canPrint': true,
          'canConvertHtml': false,
          'canShare': true,
          'canRaster': false,
        };
      }
      return null;
    },
  );
}

/// Systematically drags a [Scrollable] until the [finder] is visible on screen.
///
/// Replaces the brittle `scrollUntilVisible` which fails on lazy-loaded lists
/// or complex sliver-based layouts.
Future<void> dragUntilVisibleRobustly(
  WidgetTester tester, {
  required Finder finder,
  required Offset dragOffset,
  int maxIterations = 10,
  Duration pumpDuration = const Duration(milliseconds: 100),
}) async {
  for (int i = 0; i < maxIterations; i++) {
    if (finder.evaluate().isNotEmpty) {
      return;
    }
    // Try to find the first scrollable to drag. 
    // Usually there is only one relevant scrollable in the main view.
    final scrollable = find.byType(Scrollable).first;
    if (scrollable.evaluate().isEmpty) {
      throw TestFailure('No Scrollable found to drag');
    }
    await tester.drag(scrollable, dragOffset);
    await tester.pump(pumpDuration);
  }
  if (finder.evaluate().isEmpty) {
    throw TestFailure('Failed to find ${finder.toString()} after $maxIterations drags.');
  }
}

/// Sets test viewport dimensions and automatically registers clean teardown.
///
/// Uses Flutter's official [tester.view.reset] in [addTearDown] to restore
/// physicalSize, devicePixelRatio, and view constraints to default values.
void setTestViewport(
  WidgetTester tester, {
  required Size size,
  double devicePixelRatio = 1.0,
}) {
  addTearDown(tester.view.reset);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = devicePixelRatio;
}
