import 'package:flutter_test/flutter_test.dart';

/// Polling helper: pump in small intervals until [finder] is present or timeout.
///
/// Use this instead of fixed, arbitrary pumps. Default timeout is 1s and
/// interval is 50ms (adjust to your test needs). Throws [TestFailure] when
/// the finder isn't found within the timeout.
Future<void> pumpUntilFound(WidgetTester tester, Finder finder,
    {Duration timeout = const Duration(seconds: 1),
    Duration interval = const Duration(milliseconds: 50)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(interval);
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('pumpUntilFound: ${finder} not found after $timeout');
}

/// Polling helper: pump in small intervals until [finder] is gone or timeout.
Future<void> pumpUntilGone(WidgetTester tester, Finder finder,
    {Duration timeout = const Duration(seconds: 1),
    Duration interval = const Duration(milliseconds: 50)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(interval);
    if (finder.evaluate().isEmpty) return;
  }
  throw TestFailure('pumpUntilGone: ${finder} still present after $timeout');
}
