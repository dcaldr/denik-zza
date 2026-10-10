import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';
import 'event_detail_robot.dart';

/// Robot for EventList screen interactions (home/dashboard).
///
/// Provides methods for:
/// - Verifying event list is displayed
/// - Finding and tapping events
/// - Creating new events
class EventListRobot extends BaseRobot {
  EventListRobot(super.tester);

  @override
  String get screenName => 'EventList';

  @override
  Iterable<ScreenCheckpoint> get screenCheckpoints => [
        ScreenCheckpoint('EventList header', findKey('EventList_title')),
        ScreenCheckpoint('EventList add button', addEventButton),
      ];

  Finder get addEventButton => findKey('EventList_add_button');

  /// Override tap to dismiss changelog dialog before any tap interaction.
  /// The dialog is fire-and-forget async from EventList.initState() and can
  /// appear at an unpredictable time. Auto-dismissing here keeps the dialog
  /// realistic (shows once, dismissed on first interaction) while preventing
  /// the modal barrier from absorbing taps on underlying widgets.
  @override
  Future<void> tap(Finder finder, {bool? settle, bool autoScroll = true}) async {
    await dismissChangelogIfPresent();
    await super.tap(finder, settle: settle, autoScroll: autoScroll);
  }

  Future<void> verifyPageShown() async {
    await dismissChangelogIfPresent();
    await verifyScreenContract(
      reason: 'expected EventList landing screen',
    );
  }

  Future<void> verifyEventPresent(String eventName) async {
    await pumpSettleOrTimeout();
    final textFinder = find.text(eventName);
    await ensureVisible(textFinder);
    expect(find.text(eventName), findsOneWidget);
  }

  Future<void> tapEvent(String name) async {
    // Guard: ensure we're on the EventList page before interacting.
    await verifyPageShown();
    final textFinder = find.text(name);
    final listTileFinder = find.ancestor(
      of: textFinder,
      matching: find.byType(ListTile),
    );

    // Event list is a lazy ListView: bring the tile into view before tapping.
    if (textFinder.evaluate().isEmpty) {
      await ensureVisible(textFinder.first);
    }

    await verifyNavigationTo(
      () => tap(listTileFinder.first),
      EventDetailRobot(tester),
      reason: 'after tapping event "$name"',
    );
  }

  Future<void> tapCreateNewEvent() async {
    await tap(addEventButton);
  }

  Future<void> selectEvent(int id) async {
    await verifyNavigationTo(
      () => tap(findKey('EventList_select_action_$id')),
      EventDetailRobot(tester),
      reason: 'after selecting event #$id',
    );
  }
}
