import '../robots/intake_robot.dart';
import '../robots/participant_editor_robot.dart';
import '../data/models/test_participant.dart';
import '../data/models/test_restriction.dart';

/// Helper to populate participant form inside intake form.
Future<void> fillParticipantInIntakeForm({
  required ParticipantEditorRobot participantEditor,
  required TestParticipant p,
}) async {
  await participantEditor.fillFromTestData(
    p,
    skipDatumNarozeni: false,
    skipPohlavi: false,
    checkSubmitButton: false,
  );
  for (final med in p.leky) {
    await participantEditor.addMedication(med);
  }
  for (final r in p.omezeni) {
    await participantEditor.addRestriction(r);
  }
}

/// Scenario: Process Intake
///
/// Encapsulates the intake search, save, cancel, and modification flows.
/// Processes participants sequentially, signaling updates via callbacks.
Future<void> runProcessIntakeScenario({
  required IntakeRobot intake,
  required ParticipantEditorRobot participantEditor,
  required List<TestParticipant> participants,
  required List<int> intakeOrder,
  required int jaraDatasetIndex,
  required Future<void> Function(TestParticipant) onJaraCancelVerify,
  required Future<void> Function(TestParticipant) onJaraCreated,
  required Future<void> Function(TestParticipant, bool arrived) onParticipantSaved,
  Future<void> Function(TestParticipant, IntakeRobot)? onParticipantLoaded,
}) async {
  for (int turn = 0; turn < intakeOrder.length; turn++) {
    final i = intakeOrder[turn];
    final p = participants[i];

    if (i == jaraDatasetIndex) {
      // Jára Cimrman - Create during Intake
      await intake.searchForNewPerson('${p.jmeno} ${p.prijmeni}');

      // cancel flow
      await fillParticipantInIntakeForm(
        participantEditor: participantEditor,
        p: p,
      );
      await intake.tapCancel();
      await intake.waitForFormReady();

      // Verify DB state after cancel (delegated to test runner)
      await onJaraCancelVerify(p);

      // actual save
      await fillParticipantInIntakeForm(
        participantEditor: participantEditor,
        p: p,
      );
      if (onParticipantLoaded != null) {
        await onParticipantLoaded(p, intake);
      }
      await intake.tapSaveAndArrived();
      await onJaraCreated(p);
      continue;
    }

    await intake.selectParticipant('${p.jmeno} ${p.prijmeni}');
    if (onParticipantLoaded != null) {
      await onParticipantLoaded(p, intake);
    }

    switch (i) {
      case 1: // P2 Božena
        await intake.modifyNote('Poznámka intake: Dorazil včas');
        await intake.tapSaveAndArrived();
        await onParticipantSaved(p, true);
        break;
      case 2: // P3 Jan Hus
        await participantEditor.addRestriction(
          TestRestriction.omezeni('Kontrola slunečního krému provedena'),
        );
        await intake.tapSaveAndArrived();
        await onParticipantSaved(p, true);
        break;
      case 3: // P4 Tomáš
        await intake.tapSave();
        await onParticipantSaved(p, false);
        break;
      case 6: // P7 Milada
        await intake.tapCancel();
        await intake.waitForFormReady();
        await intake.selectParticipant('${p.jmeno} ${p.prijmeni}');
        if (onParticipantLoaded != null) {
          await onParticipantLoaded(p, intake);
        }
        await intake.tapSaveAndArrived();
        await onParticipantSaved(p, true);
        break;
      default:
        await intake.tapSaveAndArrived();
        await onParticipantSaved(p, true);
    }
  }
}
