import 'package:denik_zza/utils/app_logger.dart';

/// Tracks active async resources (PDF isolates, streams, file I/O) during integration tests.
/// 
/// Enables defensive teardown: teardown can query pending resources, wait with timeout,
/// and gracefully degrade if cleanup takes too long. This prevents "test finished" hangs.
class IntegrationTestResourceManager {
  static final IntegrationTestResourceManager _instance =
      IntegrationTestResourceManager._internal();

  factory IntegrationTestResourceManager() => _instance;
  IntegrationTestResourceManager._internal();

  /// Maps job ID → (name, start time, description)
  final Map<String, _JobInfo> _activePdfJobs = {};

  /// Maps subscription ID → (component name, start time)
  final Map<String, _SubscriptionInfo> _activeSubscriptions = {};

  /// Maps file operation ID → (file path, start time)
  final Map<String, _FileOpInfo> _activeFileOps = {};

  int _nextJobId = 0;

  /// Register a new PDF generation job (isolate-based or sync).
  /// Returns a job ID to be passed to [deregisterPdfJob].
  String registerPdfJob(String name, {String? description}) {
    final jobId = (_nextJobId++).toString();
    _activePdfJobs[jobId] = _JobInfo(
      name: name,
      description: description,
      startTime: DateTime.now(),
    );
    AppLogger.l.i('📋 PDF job registered: $name (ID: $jobId)');
    return jobId;
  }

  /// Deregister a PDF job (called when it completes).
  void deregisterPdfJob(String jobId) {
    final job = _activePdfJobs.remove(jobId);
    if (job != null) {
      final elapsed = DateTime.now().difference(job.startTime).inMilliseconds;
      AppLogger.l.i('✅ PDF job completed: ${job.name} (${elapsed}ms)');
    }
  }

  /// Register a stream subscription.
  String registerSubscription(String componentName) {
    final subId = 'sub_${_nextJobId++}';
    _activeSubscriptions[subId] = _SubscriptionInfo(
      componentName: componentName,
      startTime: DateTime.now(),
    );
    AppLogger.l.i('🔗 Subscription registered: $componentName');
    return subId;
  }

  /// Deregister a stream subscription.
  void deregisterSubscription(String subId) {
    final sub = _activeSubscriptions.remove(subId);
    if (sub != null) {
      AppLogger.l.i('✅ Subscription cancelled: ${sub.componentName}');
    }
  }

  /// Register a file I/O operation.
  String registerFileOp(String filePath) {
    final opId = 'fileop_${_nextJobId++}';
    _activeFileOps[opId] = _FileOpInfo(
      filePath: filePath,
      startTime: DateTime.now(),
    );
    return opId;
  }

  /// Deregister a file I/O operation.
  void deregisterFileOp(String opId) {
    _activeFileOps.remove(opId);
  }

  /// Get a snapshot of pending resources.
  Map<String, dynamic> getPendingResources() {
    return {
      'pdf_jobs': {
        for (var entry in _activePdfJobs.entries)
          entry.key: {
            'name': entry.value.name,
            'description': entry.value.description,
            'elapsed_ms': DateTime.now().difference(entry.value.startTime).inMilliseconds,
          }
      },
      'subscriptions': {
        for (var entry in _activeSubscriptions.entries)
          entry.key: {
            'component': entry.value.componentName,
            'elapsed_ms': DateTime.now().difference(entry.value.startTime).inMilliseconds,
          }
      },
      'file_ops': {
        for (var entry in _activeFileOps.entries)
          entry.key: {
            'path': entry.value.filePath,
            'elapsed_ms': DateTime.now().difference(entry.value.startTime).inMilliseconds,
          }
      },
    };
  }

  /// Check if any resources are pending.
  bool hasPendingResources() {
    return _activePdfJobs.isNotEmpty ||
        _activeSubscriptions.isNotEmpty ||
        _activeFileOps.isNotEmpty;
  }

  /// Get count of pending PDF jobs (useful for diagnostics).
  int get pendingPdfJobCount => _activePdfJobs.length;

  /// Get count of pending subscriptions.
  int get pendingSubscriptionCount => _activeSubscriptions.length;

  /// Get count of pending file operations.
  int get pendingFileOpCount => _activeFileOps.length;

  /// Reset all tracked resources (called at end of teardown).
  void resetAll() {
    if (hasPendingResources()) {
      AppLogger.l.w(
        '⚠️  Resetting ResourceManager with pending resources: '
        'pdf_jobs=${_activePdfJobs.length}, '
        'subscriptions=${_activeSubscriptions.length}, '
        'file_ops=${_activeFileOps.length}',
      );
    }
    _activePdfJobs.clear();
    _activeSubscriptions.clear();
    _activeFileOps.clear();
    _nextJobId = 0;
    AppLogger.l.i('🔄 ResourceManager reset');
  }

  /// Generate a diagnostic summary for logging/debugging.
  String getDiagnosticSummary() {
    final buf = StringBuffer();
    buf.writeln('=== IntegrationTestResourceManager Diagnostics ===');
    buf.writeln('Pending PDF Jobs: ${_activePdfJobs.length}');
    for (var entry in _activePdfJobs.entries) {
      final elapsed = DateTime.now().difference(entry.value.startTime).inMilliseconds;
      buf.writeln(
        '  - ${entry.value.name} (${entry.key}): ${elapsed}ms elapsed'
        '${entry.value.description != null ? ', ${entry.value.description}' : ''}',
      );
    }
    buf.writeln('Pending Subscriptions: ${_activeSubscriptions.length}');
    for (var entry in _activeSubscriptions.entries) {
      final elapsed = DateTime.now().difference(entry.value.startTime).inMilliseconds;
      buf.writeln('  - ${entry.value.componentName} (${entry.key}): ${elapsed}ms elapsed');
    }
    buf.writeln('Pending File Ops: ${_activeFileOps.length}');
    for (var entry in _activeFileOps.entries) {
      final elapsed = DateTime.now().difference(entry.value.startTime).inMilliseconds;
      buf.writeln('  - ${entry.value.filePath} (${entry.key}): ${elapsed}ms elapsed');
    }
    return buf.toString();
  }
}

class _JobInfo {
  final String name;
  final String? description;
  final DateTime startTime;

  _JobInfo({
    required this.name,
    this.description,
    required this.startTime,
  });
}

class _SubscriptionInfo {
  final String componentName;
  final DateTime startTime;

  _SubscriptionInfo({
    required this.componentName,
    required this.startTime,
  });
}

class _FileOpInfo {
  final String filePath;
  final DateTime startTime;

  _FileOpInfo({
    required this.filePath,
    required this.startTime,
  });
}
