import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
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

  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    if (details.exception is UnimplementedError &&
        details.exception.toString().contains('screenshot is not implemented')) {
      return;
    }
    originalOnError?.call(details);
  };

  group('Visual Showcase Generation Suite (E2E)', () {
    setUp(() async {
      final uniqueTestName = 'e2e_showcase_${DateTime.now().millisecondsSinceEpoch}';
      await ModeCoordinator.setIntegrationTestMode(testName: uniqueTestName);
      ScreenTracker.instance.reset();
      ScreenTracker.instance.archivePreviousRun(suiteName: 'jursky_park');
    });

    tearDown(() async {
      // Keep teardown minimal and non-throwing; delegate tracing to helper.
      ScreenTracker.instance.printReport();
      await ScreenTracker.instance.generateHtmlGallery(suiteName: 'jursky_park');
      TestStepLogger.dispose();
      await writeTeardownTrace('tearDown completed');
    });

    testWidgets(
      'Generate all E2E milestone showcase screenshots',
      (tester) async {
        // Workflow handles app.main() + tester.pump() internally — do NOT
        // launch the app here; double runApp() causes non-deterministic race
        // conditions (duplicate medications, stale autocomplete data).
        final logger = TestStepLogger();
        await runJurskyParkWorkflow(
          tester: tester,
          logger: logger,
          onScreenshot: (filename, screenName) async {
            await captureShowcasePng('jursky_park', filename, screenName, tester);
          },
          // Enable autocomplete screenshot path to capture the full dropdown
          // showcase (screenshot 12). Previously disabled as a workaround for
          // the double app.main() race condition — now safe with single launch.
          useAutocompleteForScreenshot: true,
        );
      },
      timeout: const Timeout(Duration(minutes: 15)),
    );
  });
}
