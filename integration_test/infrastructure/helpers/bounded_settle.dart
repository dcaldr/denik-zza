import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Checks if an EditableText currently holds primary focus.
/// FocusNode does not inherit from EditableText; we inspect its attached BuildContext.
bool isEditableTextFocused() {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null || !focus.hasFocus) return false;
  final context = focus.context;
  if (context == null || !context.mounted) return false;
  try {
    return context.widget is EditableText ||
        context.findAncestorStateOfType<EditableTextState>() != null ||
        context.findAncestorWidgetOfExactType<EditableText>() != null;
  } catch (_) {
    return false;
  }
}

Future<void> boundedSettle(
  WidgetTester tester, {
  Duration timeout = const Duration(seconds: 4),
  Duration step = const Duration(milliseconds: 100),
}) async {
  // A focused text field schedules a frame on every cursor blink, so
  // hasScheduledFrame may never settle. Pump one frame in that case instead
  // of burning the full timeout (mirrors BaseRobot.pumpSettleOrTimeout).
  final endTime = DateTime.now().add(timeout);
  do {
    await tester.pump(step);
  } while ((tester.binding.transientCallbackCount > 0 ||
          (!isEditableTextFocused() && tester.binding.hasScheduledFrame)) &&
      DateTime.now().isBefore(endTime));
}