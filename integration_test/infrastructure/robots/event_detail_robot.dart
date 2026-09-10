import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';
import '../diagnostics/diagnostics.dart' as diagnostics;
import 'participant_detail_robot.dart';
import 'app_drawer_robot.dart';
import 'intake_robot.dart';
import 'event_list_robot.dart';

class EventDetailRobot extends BaseRobot {
  EventDetailRobot(super.tester);

  @override
  String get screenName => 'EventDetail';

  @override
  String? get expectedRoute => 'ActionDetailScreen';

  @override
  Iterable<ScreenCheckpoint> get screenCheckpoints => [
        ScreenCheckpoint('EventDetail add button', addParticipantButton),
        ScreenCheckpoint('EventDetail search field', findKey('EventDetail_searchField')),
      ];

  Future<void> verifyPageShown() async {
    await verifyScreenContract(
      reason: 'expected EventDetail participant list screen',
    );
  }

  Future<void> verifyParticipantPresent(String name) async {
    await pumpSettleOrTimeout();
    expect(find.text(name), findsOneWidget);
  }

  Future<void> tapParticipant(String name) async {
    // Guard: ensure EventDetail page is visible before interacting
    await verifyPageShown();
    final participantFinder = find.text(name);
    if (participantFinder.evaluate().isNotEmpty) {
      await tap(participantFinder);
      return;
    }

    // If participant isn't visible, capture diagnostics to help debugging
    await diagnostics.captureFailureArtifacts('participant_not_found_$name', tester);
    throw TestFailure('Participant "$name" not found on EventDetail page. Captured diagnostics.');
  }

  Future<void> tapParticipantDetailButtonByIndex(int index) async {
    // Guard: ensure EventDetail page is visible before interacting
    await verifyPageShown();
    final buttonKey = 'ParticipantListItem_${index}_detailButton';
    await verifyNavigationTo(
      () => tap(findKey(buttonKey)),
      ParticipantDetailRobot(tester),
      reason: 'after tapping detail button for participant #$index',
    );
  }

  Finder get editButton => findKey('EventDetail_editButton');

  Future<void> tapEditEvent() async {
    await waitForKey('EventDetail_editButton', timeout: const Duration(seconds: 5));
    await tap(editButton);
  }

  Finder get addParticipantButton => findKey('EventDetail_addButton');

  Future<void> tapAddParticipant() async {
    // Wait for button to exist in widget tree
    final found = await waitForKey('EventDetail_addButton',
        timeout: const Duration(seconds: 5));
    if (!found) {
      throw StateError('EventDetail_addButton not found after waiting 5s');
    }
    await ensureVisible(addParticipantButton);
    await tap(addParticipantButton);
  }

  /// Searches for a participant by typing in the search field.
  Future<void> searchParticipant(String query) async {
    final searchField = findKey('EventDetail_searchField');
    await waitForKey('EventDetail_searchField', timeout: const Duration(seconds: 3));
    await enterText(searchField, query, settle: false);
    // Wait until the search input reflects the query and one frame processes filtering.
    await waitForFieldText('EventDetail_searchField', query);
    await pump();
  }

  /// Clears the search field.
  Future<void> clearSearch() async {
    final searchField = findKey('EventDetail_searchField');
    await enterText(searchField, '', settle: false);
    await waitForFieldText('EventDetail_searchField', '');
    await pump();
  }

  /// Verifies empty-state label rendered by EventDetail search filtering.
  Future<void> verifyNoSearchResults(String query) async {
    final label = 'Žádné výsledky pro "$query"';
    final found = await waitForText(label, timeout: const Duration(seconds: 3));
    expect(found, isTrue, reason: 'Expected EventDetail empty state for query "$query"');
  }

  Future<void> waitForFieldText(String fieldKey, String expectedText,
      {Duration timeout = const Duration(seconds: 3)}) async {
    final fieldFinder = findKey(fieldKey);
    final sw = Stopwatch()..start();
    while (sw.elapsed < timeout) {
      if (fieldFinder.evaluate().isNotEmpty) {
        final widget = fieldFinder.evaluate().first.widget;
        if (widget is TextField && (widget.controller?.text ?? '') == expectedText) {
          return;
        }
      }
      await pumpSettleOrTimeout();
    }
    throw TestFailure('Field "$fieldKey" did not reach expected text "$expectedText" within timeout');
  }

  /// Opens the app drawer and navigates to the intake form.
  /// Requires: Event and participants to be loaded (drawer button enabled).
  Future<void> tapIntakeFormFromDrawer() async {
    await verifyPageShown();

    // Try opening the drawer directly; if the current screen does not expose
    // a drawer (some scaffolds replace it), navigate back to the dashboard
    // and open the drawer there.
    Future<void> openDrawerAction() async {
      try {
        await AppDrawerRobot(tester).openAndTap('AppDrawer_intake_form');
        return;
      } catch (e) {
        // Probably no drawer on this scaffold — try navigating back to EventList
        final eventListRobot = EventListRobot(tester);
        var attempts = 0;
        while (attempts < 3) {
          attempts++;
          if (find.byIcon(Icons.arrow_back).evaluate().isNotEmpty) {
            await tapIgnoreHitTest(find.byIcon(Icons.arrow_back));
          } else if (find.byTooltip('Back').evaluate().isNotEmpty) {
            await tapIgnoreHitTest(find.byTooltip('Back'));
          } else {
            // Nothing to press - break and try opening drawer anyway
            break;
          }

          await pumpSettleOrTimeout();

          try {
            await eventListRobot.verifyPageShown();
            // We're back on EventList — open drawer there
            await AppDrawerRobot(tester).openAndTap('AppDrawer_intake_form');
            return;
          } catch (_) {
            // Not yet on EventList — loop and try again
          }
        }

        // If we reach here, fallback to attempt opening drawer in current scaffold
        await AppDrawerRobot(tester).openAndTap('AppDrawer_intake_form');
      }
    }

    await verifyNavigationTo(
      openDrawerAction,
      IntakeRobot(tester),
      reason: 'open intake via drawer (back-to-dashboard fallback)',
    );
  }
}
