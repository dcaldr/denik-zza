import '../robots/participant_editor_robot.dart';
import '../data/models/test_participant.dart';

typedef ScreenshotCallback = Future<void> Function(String filename, String screenName);

/// Scenario: Participant Registration
///
/// Encapsulates the registration form filling workflow.
/// Exercises specialized autocomplete logic paths to ensure code coverage.
Future<void> runParticipantRegistrationScenario({
  required ParticipantEditorRobot participantEditor,
  required TestParticipant participant,
  required bool manualEntry,
  required int index,
  ScreenshotCallback? onScreenshot,
}) async {
  // Ensure form is clean (checkboxes reset) before starting
  await participantEditor.assertFormClean();

  if (index == 0 && onScreenshot != null) {
    await onScreenshot('06_participant_editor_empty', 'ParticipantEditorScreen');
  }

  // Fill basic form data
  await participantEditor.fillFromTestData(
    participant,
    skipDatumNarozeni: !manualEntry,
    skipPohlavi: !manualEntry,
  );

  // Medication Tests
  for (int j = 0; j < participant.leky.length; j++) {
    final med = participant.leky[j];
    final medParts = <String>[];
    if (med.davkovani != null) medParts.add(med.davkovani!);
    if (med.kdy != null) medParts.add(med.kdy!);
    final medText = medParts.isEmpty
        ? med.nazev
        : '${med.nazev} (${medParts.join(', ')})';

    if (index == 5 && j == 0) {
      await participantEditor.addMedicationViaEnter(medText);
    } else if (index == 12 && j == 2) {
      await participantEditor.addMedicationViaTab(
          'Ibal', 'Ibalgin 400mg (1 tableta, Při bolesti)');
    } else {
      await participantEditor.addMedication(med);
    }
  }

  // Restriction Tests
  for (int j = 0; j < participant.omezeni.length; j++) {
    final r = participant.omezeni[j];
    if (index == 2 && j == 0) {
      await participantEditor.addRestrictionViaEnter(r.popis);
    } else if (index == 6 && j == 0) {
      await participantEditor.addRestriction(r);
    } else if (index == 7 && j == 0) {
      await participantEditor.addRestrictionViaTabThenModify(
          'Alergie na l',
          'Alergie na latex (používat nitrilové rukavice)',
          r.popis);
    } else if (index == 8 && j == 0) {
      await participantEditor.addRestrictionViaClearAfterTab(
          'Alergie na pr',
          'Alergie na prach (knihy, staré prostory)',
          r.popis);
    } else if (index == 12 && j == 0) {
      await participantEditor.addRestrictionViaDropdownClick(
          'Alergie na pr',
          'Alergie na prach (knihy, staré prostory)');
      await participantEditor.addRestriction(r);
    } else if (index == 12 && j == 1) {
      await participantEditor.addRestrictionRejectSuggestion(
          'Alergie na', r.popis);
    } else if (index == 12 && j == 2) {
      await participantEditor.addRestrictionViaTab('Alergie na pr',
          'Alergie na prach (knihy, staré prostory)');
    } else {
      await participantEditor.addRestriction(r);
    }
  }

  if (index == 0 && onScreenshot != null) {
    // 07b: capture active chip input state before completing submission
    await participantEditor.ensureVisible(participantEditor.medicationInput);
    await participantEditor.enterText(participantEditor.medicationInput, 'Paralen');
    await onScreenshot('07b_participant_editor_chip_input', 'ParticipantEditorScreen');
    await participantEditor.enterText(participantEditor.medicationInput, '');

    await onScreenshot('07_participant_editor_filled', 'ParticipantEditorScreen');
  }

  await participantEditor.tapSubmit();
  await participantEditor.waitForFormReady();
}
