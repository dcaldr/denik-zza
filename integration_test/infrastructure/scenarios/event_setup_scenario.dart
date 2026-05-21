import '../robots/event_list_robot.dart';
import '../robots/event_editor_robot.dart';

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
}) async {
  await dashboard.tapCreateNewEvent();
  await dashboard.waitForKey('EventRegistrationForm_nadpis_input');

  await eventEditor.enterEventName(title);
  await eventEditor.enterDescription(description);
  await eventEditor.enterDates(dateFrom, dateTo);
  await eventEditor.submit();
}
