import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/app_logger.dart';

import 'screen_tracker.dart';

/// Pre-screenshot stabilization: dismisses active virtual keyboards, clears stale
/// snackbars, and pumps until layout and transitions (AnimatedSwitcher, PageView, Hero) settle.
Future<void> stabilizeForScreenshot(WidgetTester tester, {required String filename}) async {
  try {
    // 1. Unfocus active input so virtual keyboard closes and viewInsets return to 0,
    // EXCEPT when deliberately capturing an open autocomplete dropdown or active input state.
    final isInteractiveInputState = filename.contains('autocomplete') || filename.contains('chip_input');
    if (!isInteractiveInputState) {
      FocusManager.instance.primaryFocus?.unfocus();
    }

    // 2. Dismiss any surviving SnackBars from previous flow actions.
    final rootContext = app.MyApp.rootRepaintBoundaryKey.currentContext;
    if (rootContext != null) {
      ScaffoldMessenger.maybeOf(rootContext)?.clearSnackBars();
    }

    // 3. Settle animations (transitions, fade-ins, scrolling, keyboard dismiss).
    // Bounded pump cycle avoids hanging on infinite loaders.
    int cycles = 0;
    while (cycles < 15 && tester.binding.hasScheduledFrame) {
      await tester.pump(const Duration(milliseconds: 50));
      cycles++;
    }
    await tester.pump(const Duration(milliseconds: 50));
  } catch (e) {
    AppLogger.l.w('[Visual Capture] Notice during pre-screenshot stabilization: $e');
  }
}

/// Screenshot capture helper.
/// Stabilizes the widget tree (unfocus, settles transitions, removes snackbars)
/// and extracts PNG bytes directly from the root RepaintBoundary.
Future<File?> captureShowcasePng(
  String suiteName,
  String filename,
  String screenName,
  WidgetTester tester, {
  bool stabilize = true,
}) async {
  ui.Image? image;
  try {
    if (stabilize) {
      await stabilizeForScreenshot(tester, filename: filename);
    }

    final boundary = app.MyApp.rootRepaintBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      AppLogger.l.w('[Visual Capture] Root RepaintBoundary not found');
      return null;
    }

    image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      AppLogger.l.w('[Visual Capture] Failed to retrieve byte data for $filename');
      return null;
    }

    final bytes = byteData.buffer.asUint8List();

    if (Platform.isAndroid && (Directory.current.path == '/' || !Directory.current.existsSync())) {
      try {
        final appDir = await getApplicationDocumentsDirectory();
        Directory.current = appDir.parent;
      } catch (_) {
        Directory.current = Directory('/data/user/0/com.github.dcaldr.denik_zza');
      }
    }

    final file = File('test_outputs/screenshots/${Platform.operatingSystem}/$suiteName/$filename.png');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);

    AppLogger.l.i('[Visual Capture] Successfully saved: ${file.path}');

    // Record captured screenshot
    ScreenTracker.instance.recordScreenshot(screenName, filename);
    return file;
  } catch (e, st) {
    AppLogger.l.e('[Visual Capture] Error capturing $filename', error: e, stackTrace: st);
    return null;
  } finally {
    image?.dispose();
  }
}
