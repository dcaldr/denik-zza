import 'package:flutter_test/flutter_test.dart';
import 'bounded_settle.dart';

/// Pop the current route and settle frames.
/// Use after operations that push a route you need to leave.
Future<void> popRoute(WidgetTester tester, {String? reason}) async {
  final handled = await tester.binding.handlePopRoute();
  expect(handled, isTrue, reason: reason ?? 'Route pop should succeed');
  await boundedSettle(tester);
}
