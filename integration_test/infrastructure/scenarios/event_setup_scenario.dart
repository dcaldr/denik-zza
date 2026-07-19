import '../robots/event_list_robot.dart';
import '../robots/event_editor_robot.dart';

typedef ScreenshotCallback = Future<void> Function(String filename, String screenName);

/// Scenario: Event Setup
///
/// Encapsulates the high-level event creation UI actions.
/// Follows the Scenario-Based Calling Schema by avoiding direct WidgetTester usage.
///
/// After submit, the app navigates to ActionDetail (event detail screen).
Future<void> runEventSetupScenario({
  required EventListRobot dashboard,
  required EventEditorRobot eventEditor,
  required String title,
  String? description,
  DateTime? dateFrom,
  DateTime? dateTo,
  ScreenshotCallback? onScreenshot,
}) async {
  final effectiveDescription = description ?? 'E2E test event';
  final effectiveDateFrom = dateFrom ?? DateTime.now().add(const Duration(days: 1));
  final effectiveDateTo = dateTo ?? DateTime.now().add(const Duration(days: 3));

  await dashboard.tapCreateNewEvent();
  await dashboard.waitForKey('EventRegistrationForm_nadpis_input');

  if (onScreenshot != null) {
    await onScreenshot('02_event_editor_empty', 'EventEditorScreen');
  }

  await eventEditor.enterEventName(title);
  await eventEditor.enterDescription(effectiveDescription);
  await eventEditor.enterDates(effectiveDateFrom, effectiveDateTo);

  if (onScreenshot != null) {
    await onScreenshot('03_event_editor_filled', 'EventEditorScreen');
  }

  await eventEditor.submit();
}
