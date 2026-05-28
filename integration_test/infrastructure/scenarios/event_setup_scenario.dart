import '../robots/event_list_robot.dart';
import '../robots/event_editor_robot.dart';

typedef ScreenshotCallback = Future<void> Function(String filename, String screenName);

/// Scenario: Event Setup
///
/// Encapsulates the high-level event creation UI actions.
/// Follows the Scenario-Based Calling Schema by avoiding direct WidgetTester usage.
Future<void> runEventSetupScenario({
  required EventListRobot dashboard,
  required EventEditorRobot eventEditor,
  required String title,
  required String description,
  required DateTime dateFrom,
  required DateTime dateTo,
  ScreenshotCallback? onScreenshot,
}) async {
  await dashboard.tapCreateNewEvent();
  await dashboard.waitForKey('EventRegistrationForm_nadpis_input');

  if (onScreenshot != null) {
    await onScreenshot('02_event_editor_empty', 'EventEditorScreen');
  }

  await eventEditor.enterEventName(title);
  await eventEditor.enterDescription(description);
  await eventEditor.enterDates(dateFrom, dateTo);

  if (onScreenshot != null) {
    await onScreenshot('03_event_editor_filled', 'EventEditorScreen');
  }

  await eventEditor.submit();
}
