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
        ScreenCheckpoint('ParticipantDetail new record button', newRecordButton),
      ];

  // Action buttons
  Finder get editButton => findKey('ParticipantDetail_edit_button');
  Finder get newRecordButton => findKey('ParticipantDetail_newRecord_button');
  Finder get printButton => findKey('ParticipantDetail_print_button');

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
