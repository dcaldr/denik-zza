import 'dart:async';
import 'dart:isolate';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/utils/app_logger.dart';

typedef RegisterPdfJobHook = String Function(String jobName, {String? description});
typedef DeregisterPdfJobHook = void Function(String jobId);

/// Isolated execution service for background PDF generation.
///
/// Dispatches PDF rendering to a background [Isolate] in production and
/// integration testing modes to keep the Flutter UI loop 60fps responsive.
/// Runs synchronously in unit test mode ([DatabaseMode.testing]) to prevent
/// un-cancellable isolate tasks from hanging test harness teardown.
class PdfIsolateRunner {
  static int _activePdfIsolates = 0;
  static RegisterPdfJobHook? _testRegisterPdfJob;
  static DeregisterPdfJobHook? _testDeregisterPdfJob;

  /// Returns the current number of active PDF rendering isolates running.
  static int get activePdfIsolates => _activePdfIsolates;

  /// Install test hooks for resource tracking in integration tests.
  static void installTestHooks({
    required RegisterPdfJobHook register,
    required DeregisterPdfJobHook deregister,
  }) {
    _testRegisterPdfJob = register;
    _testDeregisterPdfJob = deregister;
  }

  /// Uninstall test hooks.
  static void uninstallTestHooks() {
    _testRegisterPdfJob = null;
    _testDeregisterPdfJob = null;
  }

  /// Executes heavy [work] (like saving PDF bytes) safely in a background isolate.
  static Future<T> run<T>(
    Future<T> Function() work, {
    required String jobName,
    String? description,
  }) async {
    if (DatabaseWrapper.getCurrentMode() == DatabaseMode.testing) {
      return await work();
    }

    _activePdfIsolates++;

    String? jobId;
    if (DatabaseWrapper.getCurrentMode() == DatabaseMode.integrationTest) {
      try {
        jobId = _registerPdfJobWithTestManager(jobName, description);
      } catch (e) {
        AppLogger.l.d('Could not register PDF job with test manager: $e');
      }
    }

    AppLogger.l.d(
      'PdfIsolateRunner: starting Isolate.run (active=$_activePdfIsolates, job=$jobName)',
    );
    try {
      return await Isolate.run(work);
    } finally {
      _activePdfIsolates--;
      if (jobId != null) {
        try {
          _deregisterPdfJobWithTestManager(jobId);
        } catch (e) {
          AppLogger.l.d('Could not deregister PDF job: $e');
        }
      }
      AppLogger.l.d(
        'PdfIsolateRunner: finished Isolate.run (active=$_activePdfIsolates, job=$jobName)',
      );
    }
  }

  static String _registerPdfJobWithTestManager(
      String jobName, String? description) {
    try {
      if (_testRegisterPdfJob != null) {
        return _testRegisterPdfJob!(jobName, description: description);
      }
    } catch (e) {
      AppLogger.l.w('installPrintCenterTestHooks register callback threw: $e');
    }
    return 'unknown';
  }

  static void _deregisterPdfJobWithTestManager(String jobId) {
    try {
      if (_testDeregisterPdfJob != null) {
        _testDeregisterPdfJob!(jobId);
      }
    } catch (e) {
      AppLogger.l.w('installPrintCenterTestHooks deregister callback threw: $e');
    }
  }
}
