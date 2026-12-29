// Global configuration for integration tests.
// Ensures all integration tests start with proper mode setup.

import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:integration_test/integration_test.dart';
import 'package:drift/drift.dart';
import 'package:logger/logger.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/services/pdf_isolate_runner.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:path/path.dart' as path;

import '../test/utils/capturing_system_interface.dart';
import 'infrastructure/helpers/teardown_registry.dart';
import 'infrastructure/diagnostics/test_route_observer.dart';
import 'infrastructure/resource_manager.dart';

// Per-suite test route observer instance. Tests can access this via
// `ZzaAppConfig.testNavigatorObserver` being set below so the app will
// include it in `MaterialApp.navigatorObservers` during test runs.
final TestRouteObserver testRouteObserver = TestRouteObserver();

FutureOr<void> testExecutable(FutureOr<void> Function() testMain) async {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Generate and set run ID ONCE per test suite execution (format: 241221_211900)
  // This ensures all tests in this suite share the same runId for folder grouping.
  final runId = DateFormat('yyMMdd_HHmmss').format(DateTime.now());
  ModeCoordinator.initializeRunId(runId);

  // Suppress Drift multiple-database warnings globally for tests
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // Silence non-error logs to keep CI output readable
  AppLogger.configureForTests(level: Level.error);

  // Locale initialization (matches main.dart)
  Intl.defaultLocale = 'cs_CZ';
  await initializeDateFormatting('cs_CZ', null);

  // Register test route observer so the app uses it when MaterialApp is built.
  ZzaAppConfig.testNavigatorObserver = testRouteObserver;

  // Setup resource manager callback so PdfIsolateRunner can register PDF jobs
  // Use minimal function hooks installed into production code so that tests
  // can observe background PDF work without polluting lib/ with test types.
  final resourceMgr = IntegrationTestResourceManager();
  PdfIsolateRunner.installTestHooks(
    register: (name, {String? description}) => resourceMgr.registerPdfJob(name, description: description),
    deregister: (jobId) => resourceMgr.deregisterPdfJob(jobId),
  );

  // Cleanup old runs (keep last 5 per category)
  await ModeCoordinator.cleanupOldRuns();

  // Clear hardware keyboard state before each test to avoid stray key events
  setUp(() {
    HardwareKeyboard.instance.clearState();
  });

  // Global tearDown - ensures no database leaks between tests
  tearDown(() async {
    try {
      // Wait briefly for any background PDF isolates to finish to avoid
      // blocking DatabaseWrapper.dispose() on long-running Isolate.run tasks.
        try {
        // Platform-aware timeout: longer on CI, shorter locally.
        final isCi = Platform.environment['CI'] == 'true';
        final timeout = isCi ? const Duration(seconds: 15) : const Duration(seconds: 10);
        final deadline = DateTime.now().add(timeout);
        while (PrintCenterController.activePdfIsolates > 0 && DateTime.now().isBefore(deadline)) {
          if (kDebugMode) AppLogger.l.d('Waiting for ${PrintCenterController.activePdfIsolates} active PDF isolates...');
          await Future.delayed(const Duration(milliseconds: 100));
        }
        if (PrintCenterController.activePdfIsolates > 0) {
          TeardownRegistry.instance.recordPhase('active_pdf_isolates_timeout', 'failed');
          AppLogger.l.e('Active PDF isolates did not finish before timeout (${PrintCenterController.activePdfIsolates} remain)');
        }

        // Also check resource manager for any pending jobs; fail the test if orphans exist
        if (resourceMgr.hasPendingResources()) {
          final summary = resourceMgr.getDiagnosticSummary();
          AppLogger.l.e(summary);
          TeardownRegistry.instance.recordPhase('pending_resources_detected', 'failed');
          // Fail early so CI surfaces the leak.
          throw StateError('Orphaned test resources detected:\n$summary');
        }
      } catch (e) {
        // Non-fatal diagnostic; proceed with disposal regardless
        AppLogger.l.w('Error while waiting for active PDF isolates: $e');
      }
      // Guard database disposal with ownership check
      if (TeardownRegistry.instance.claimOwnership('database', TeardownScope.suiteLevel)) {
        try {
          final verboseTeardown =
              const bool.fromEnvironment('VERBOSE_TEARDOWN') ||
                  Platform.environment['VERBOSE'] == '1';
          if (verboseTeardown) {
            debugPrint('[flutter_test_config] Starting DatabaseWrapper.dispose()...');
          }
          final stopwatch = Stopwatch()..start();
          await DatabaseWrapper.dispose().timeout(const Duration(seconds: 20));
          stopwatch.stop();
          if (verboseTeardown) {
            debugPrint('[flutter_test_config] DatabaseWrapper.dispose() completed in ${stopwatch.elapsedMilliseconds}ms');
          }
        } on TimeoutException {
          TeardownRegistry.instance.recordPhase('database_dispose_timeout', 'failed');
          // Dump teardown registry for debugging long-lived resources
          final dump = TeardownRegistry.instance.getDiagnosticDump();
          debugPrint('DATABASE DISPOSE TIMEOUT (>20s) - TeardownRegistry dump:\n$dump');
        }
      }
    } catch (error) {
      TeardownRegistry.instance.recordPhase('database_dispose_error', 'failed');
      rethrow;
    }

    final testDir = ModeCoordinator.currentTestDirectory;
    if (testDir != null) {
      // Guard PDF artifacts cleanup with ownership check
      if (TeardownRegistry.instance.claimOwnership('pdf_artifacts', TeardownScope.suiteLevel)) {
        final artifactsDir = path.join(testDir.path, 'pdf_artifacts');
        try {
          try {
            await CapturingSystemInterface.cleanupOldFiles(
              baseDir: artifactsDir,
              keepLast: ModeCoordinator.defaultKeepLast,
            ).timeout(const Duration(seconds: 10));
          } on TimeoutException {
            TeardownRegistry.instance.recordPhase('pdf_artifacts_cleanup_timeout', 'failed');
            final dump = TeardownRegistry.instance.getDiagnosticDump();
            debugPrint('PDF ARTIFACTS CLEANUP TIMEOUT - TeardownRegistry dump:\n$dump');
          }
        } catch (error) {
          TeardownRegistry.instance.recordPhase('pdf_artifacts_cleanup_error', 'failed');
          rethrow;
        }
      }
    }

    // Reset teardown registry for next test
    try {
      await TeardownRegistry.instance.reset().timeout(const Duration(seconds: 3));
    } on TimeoutException {
      TeardownRegistry.instance.recordPhase('teardown_registry_reset_timeout', 'failed');
      final dump = TeardownRegistry.instance.getDiagnosticDump();
      debugPrint('TEARDOWN REGISTRY RESET TIMEOUT - TeardownRegistry dump:\n$dump');
    }
    
    // Reset resource manager for next test
    resourceMgr.resetAll();
  });

  return testMain();
}

// No adapter class needed; tests install hooks directly via
// `installPrintCenterTestHooks(register: ..., deregister: ...)`.
