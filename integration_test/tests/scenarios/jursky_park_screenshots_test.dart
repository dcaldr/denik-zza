import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';

import '../../infrastructure/helpers/test_step_logger.dart';
import '../../infrastructure/helpers/screenshot_capture_helper.dart';
import '../../infrastructure/helpers/screen_tracker.dart';
import '../../infrastructure/scenarios/jursky_park_workflow.dart';

Future<void> _traceTearDown(String message) async {
  final traceFile = File('test_outputs/screenshots/debug/teardown_trace.txt');
  await traceFile.create(recursive: true);
  await traceFile.writeAsString('$message\n', mode: FileMode.append);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  IntegrationTestWidgetsFlutterBinding.instance.framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  group('Visual Showcase Generation Suite (E2E)', () {
    setUp(() async {
      await DatabaseWrapper.dispose(); // Systemic safety: clear any stale database connection cache
      final uniqueTestName = 'e2e_showcase_${DateTime.now().millisecondsSinceEpoch}';
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      ScreenTracker.instance.reset();
    });

    tearDown(() async {
      print('[Screenshots E2E] tearDown start');
      await _traceTearDown('tearDown start');
      // Print automated coverage report
      ScreenTracker.instance.printReport();
      print('[Screenshots E2E] printReport done');
      await _traceTearDown('printReport done');
      print('[Screenshots E2E] before TestStepLogger.dispose');
      await _traceTearDown('before TestStepLogger.dispose');
      TestStepLogger.dispose();
      print('[Screenshots E2E] after TestStepLogger.dispose');
      await _traceTearDown('after TestStepLogger.dispose');
      print('[Screenshots E2E] before DatabaseWrapper.dispose');
      await _traceTearDown('before DatabaseWrapper.dispose');
      await DatabaseWrapper.dispose();
      print('[Screenshots E2E] DatabaseWrapper.dispose done');
      await _traceTearDown('DatabaseWrapper.dispose done');
    });

    testWidgets('Generate all E2E milestone showcase screenshots', (tester) async {
      // 1. Launch App
      app.main();
      await tester.pumpAndSettle();

      try {
        // 2. Execute Jurský Park E2E workflow with passive callbacks
        final logger = TestStepLogger();
        await runJurskyParkWorkflow(
          tester: tester,
          logger: logger,
          onScreenshot: (filename, screenName) async {
            await captureShowcasePng(filename, screenName, tester);
          },
        );
        print('[Screenshots E2E] workflow done');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
