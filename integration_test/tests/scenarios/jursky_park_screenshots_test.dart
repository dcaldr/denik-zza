import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';

import '../../infrastructure/helpers/test_step_logger.dart';
import '../../infrastructure/helpers/screenshot_capture_helper.dart';
import '../../infrastructure/helpers/screen_tracker.dart';
import '../../infrastructure/helpers/teardown_helpers.dart';
import '../../infrastructure/scenarios/jursky_park_workflow.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  IntegrationTestWidgetsFlutterBinding.instance.framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  group('Visual Showcase Generation Suite (E2E)', () {
    setUp(() async {
      final uniqueTestName = 'e2e_showcase_${DateTime.now().millisecondsSinceEpoch}';
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      ScreenTracker.instance.reset();
    });

    tearDown(() async {
      // Keep teardown minimal and non-throwing; delegate tracing to helper.
      ScreenTracker.instance.printReport();
      TestStepLogger.dispose();
      await writeTeardownTrace('tearDown completed');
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
          // Make screenshot run use the same intake selection path as
          // the protected E2E to avoid exercising the autocomplete branch
          // that can cause divergent behaviour.
          useAutocompleteForScreenshot: false,
        );
        print('[Screenshots E2E] workflow done');
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
