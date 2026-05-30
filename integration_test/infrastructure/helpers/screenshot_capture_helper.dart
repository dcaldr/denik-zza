import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/app_logger.dart';

import 'screen_tracker.dart';

/// Passive screenshot capture helper.
/// Bypasses VM channels and extracts PNG bytes directly from the root RepaintBoundary.
/// Strictly non-intrusive (performs no tester.pump() calls to avoid state/focus disruption).
Future<void> captureShowcasePng(
  String suiteName,
  String filename,
  String screenName,
  WidgetTester tester,
) async {
  ui.Image? image;
  try {
    final boundary = app.MyApp.rootRepaintBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      AppLogger.l.w('[Visual Capture] Root RepaintBoundary not found');
      return;
    }

    image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      AppLogger.l.w('[Visual Capture] Failed to retrieve byte data for $filename');
      return;
    }

    final bytes = byteData.buffer.asUint8List();
    final file = File('test_outputs/screenshots/$suiteName/$filename.png');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);

    AppLogger.l.i('[Visual Capture] Successfully saved: ${file.path}');

    // Record captured screenshot
    ScreenTracker.instance.recordScreenshot(screenName, filename);
  } catch (e, st) {
    AppLogger.l.e('[Visual Capture] Error capturing $filename', error: e, stackTrace: st);
  } finally {
    image?.dispose();
  }
}
