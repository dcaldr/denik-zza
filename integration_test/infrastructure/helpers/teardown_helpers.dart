import 'dart:io';

/// Write a short, idempotent teardown trace to a file useful for post-mortem.
Future<void> writeTeardownTrace(String message) async {
  final traceFile = File('test_outputs/screenshots/debug/teardown_trace.txt');
  try {
    await traceFile.create(recursive: true);
    await traceFile.writeAsString('$message\n', mode: FileMode.append);
  } catch (_) {
    // Don't let tracing interfere with test teardown.
  }
}
