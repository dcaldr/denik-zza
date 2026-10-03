// Ensures global test configuration is applied before any tests run.
// We suppress Drift's noisy multiple-database warnings in tests.
// See docs/testing-database-setup.md for rationale.

import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:drift/drift.dart';
import 'package:logger/logger.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import '../integration_test/infrastructure/diagnostics/test_route_observer.dart';

class _SilentLogOutput extends LogOutput {
  @override
  void output(OutputEvent event) {}
}

// Per-test-suite route observer instance (matching integration_test setup)
final TestRouteObserver testRouteObserver = TestRouteObserver();

FutureOr<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Ensure binding is initialized for plugins
  TestWidgetsFlutterBinding.ensureInitialized();

  // ===========================================================================
  // MEMORY LEAK TRACKING (package:leak_tracker_flutter_testing)
  // ===========================================================================
  // Opt-in memory leak tracking for widget tests.
  //
  // Supported flags:
  // - `LEAK_TRACKING=true`: Enables leak detection across all widget tests.
  //   Monitors undisposed FocusNode, TextEditingController, ChangeNotifier, etc.
  //   Runs in lightweight detection-only mode by default for maximum test speed.
  // - `LEAK_STACK_TRACE=true`: Captures full allocation stack traces
  //   (`withCreationStackTrace`). Recommended only when troubleshooting a specific
  //   failing test, as stringifying call stacks on every allocation incurs overhead.
  //
  // CLI Usage:
  //   flutter test --dart-define=LEAK_TRACKING=true
  //   flutter test --dart-define=LEAK_TRACKING=true --dart-define=LEAK_STACK_TRACE=true path/to/test.dart
  final enableLeakTracking =
      const bool.fromEnvironment('LEAK_TRACKING', defaultValue: false) ||
      Platform.environment['LEAK_TRACKING'] == 'true';
  if (enableLeakTracking) {
    LeakTesting.enable();

    // Ignore Flutter framework's global image cache handles (documented in leak_tracker repo: DETECT.md)
    LeakTesting.settings = LeakTesting.settings.withIgnored(
      classes: ['_LiveImage', 'ImageStreamCompleterHandle'],
    );

    final enableStackTrace =
        const bool.fromEnvironment('LEAK_STACK_TRACE', defaultValue: false) ||
        Platform.environment['LEAK_STACK_TRACE'] == 'true';
    if (enableStackTrace) {
      LeakTesting.settings = LeakTesting.settings.withCreationStackTrace();
    }
  }

  // Register test route observer so widget tests using robots can verify routes
  ZzaAppConfig.testNavigatorObserver = testRouteObserver;

  // Initialize intl date formatting for all widget and unit tests
  await ZzaAppConfig.initialize();

  // GLOBAL SETUP:
  // Ensure every test starts in a clean "Testing Mode" (in-memory DB, no direct file access).
  // This bypasses the need for mocking path_provider in most unit/widget tests.
  setUp(() {
    ModeCoordinator.setTestingMode();
    CenterToast.configureForTests();
  });

  // Suppress Drift multiple-database warnings globally for tests.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // Silence non-error logs to keep CI output readable.
  AppLogger.configureOutput(_SilentLogOutput());
  AppLogger.configureForTests(level: Level.fatal);

  // UNIVERSAL TEARDOWN:
  // Automatically dispose of any database resources after EVERY test.
  // This ensures no "zombie" databases leak between tests, even if the test
  // itself forgets to clean up.
  //
  // DatabaseWrapper.dispose() is safe to call even if no DB was used.
  tearDown(() async {
    await DatabaseWrapper.dispose();
  });

  return testMain();
}
