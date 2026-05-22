// Lightweight bootstrap for integration tests that enables automatic diagnostics.
// Import this instead of `package:integration_test/integration_test.dart` in tests
// to get `testWidgetsWithDiagnostics` helper.

export 'package:integration_test/integration_test.dart';

import 'package:denik_zza/utils/app_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'diagnostics.dart' as diagnostics;

/// Wrapper around `testWidgets` that captures diagnostics (screenshot/widget tree)
/// automatically when the test body throws.
void testWidgetsWithDiagnostics(
  String description,
  Future<void> Function(WidgetTester) body,
  {Timeout? timeout}
) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } catch (e, _) {
      // Best-effort capture
      try {
        await diagnostics.captureFailureArtifacts(description, tester);
      } catch (e2, _) {
        // ignore - we want to rethrow original error
        AppLogger.l.w('[Diagnostics] capture failed: $e2');
      }
      rethrow;
    }
  }, timeout: timeout);
}
