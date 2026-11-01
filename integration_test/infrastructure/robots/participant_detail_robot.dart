import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';
import '../diagnostics/diagnostics.dart' as diagnostics;
import 'participant_editor_robot.dart';

/// Robot for interacting with [ParticipantDetailPage].
///
/// This robot provides methods to:
/// - Verify participant details are shown
/// - Navigate to edit participant
/// - Add new medical records
/// - Print records
///
/// ## Keys Used (from `participant_detail.dart`):
/// - `ParticipantDetail_edit_button`
/// - `ParticipantDetail_newRecord_button`
/// - `ParticipantDetail_print_button`
class ParticipantDetailRobot extends BaseRobot {
  ParticipantDetailRobot(super.tester);

  @override
  Iterable<ScreenCheckpoint> get screenCheckpoints => [
        ScreenCheckpoint('ParticipantDetail personal info section', find.text('Osobní údaje')),
        ScreenCheckpoint('ParticipantDetail edit button', editButton),
        ScreenCheckpoint('ParticipantDetail arrival switch', arrivalSwitch),
      ];

  // Action buttons
  Finder get editButton => findKey('ParticipantDetail_edit_button');
  Finder get newRecordButton => findKey('ParticipantDetail_newRecord_button');
  Finder get printButton => findKey('ParticipantDetail_print_button');
  Finder get arrivalSwitch =>
      findKey('ParticipantDetail_toggleArrival_button');

  /// Verifies the arrival switch state on participant detail page.
  Future<void> verifyArrivalSwitchState(bool expected) async {
    expect(arrivalSwitch, findsOneWidget,
        reason: 'Arrival switch should be visible on participant detail');
    final switchWidget = tester.widget<Switch>(arrivalSwitch);
    expect(switchWidget.value, equals(expected),
        reason: 'Arrival switch value should be $expected');
  }

  /// Taps the arrival switch, optionally asserts CenterToast message, and waits for settling.
  Future<void> tapToggleArrival({String? expectedToastMessage}) async {
    expect(arrivalSwitch, findsOneWidget,
        reason: 'Arrival switch should be visible before toggling');
    await tap(arrivalSwitch, settle: false);
    await tester.pump();
    if (expectedToastMessage != null) {
      expect(
        find.text(expectedToastMessage),
        findsOneWidget,
        reason:
            'CenterToast should show "$expectedToastMessage" upon arrival toggle',
      );
    }
    await pumpSettleOrTimeout();
  }

  /// Verifies the page is shown with participant info section.
  Future<void> verifyPageShown() async {
    await verifyScreenContract(
      reason: 'expected ParticipantDetail screen',
    );
  }

  /// Verifies participant name is displayed.
  Future<void> verifyParticipantName(String fullName) async {
    await verifyPageShown();
    final nameFinder = find.text(fullName);
    if (nameFinder.evaluate().isEmpty) {
      await diagnostics.captureFailureArtifacts('participant_name_not_found_$fullName', tester);
    }
    expect(nameFinder, findsOneWidget);
  }

  /// Taps the edit button in AppBar.
  Future<void> tapEdit() async {
    await verifyPageShown();
    await verifyNavigationTo(
      () => tap(editButton),
      ParticipantEditorRobot(tester),
      reason: 'after tapping edit button',
    );
  }

  /// Taps the "Nový záznam" button.
  Future<void> tapNewRecord() async {
    await tap(newRecordButton);
  }

  /// Taps the "Tisknout záznamy" button.
  Future<void> tapPrint() async {
    await tap(printButton);
  }
}
