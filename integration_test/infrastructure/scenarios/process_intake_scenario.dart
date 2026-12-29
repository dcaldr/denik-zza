import 'package:flutter_test/flutter_test.dart';
import '../helpers/bounded_settle.dart';
import '../robots/intake_robot.dart';
import '../robots/participant_editor_robot.dart';
import '../data/models/test_participant.dart';
import '../data/models/test_restriction.dart';

typedef ScreenshotCallback = Future<void> Function(String filename, String screenName);

/// Helper to populate participant form inside intake form.
Future<void> fillParticipantInIntakeForm({
  required ParticipantEditorRobot participantEditor,
  required TestParticipant p,
  bool includeMedicationsAndRestrictions = false,
  bool useEnterForRestrictions = false,
}) async {
  await participantEditor.fillFromTestData(
    p,
    skipDatumNarozeni: false,
    skipPohlavi: false,
    checkSubmitButton: false,
  );
  if (includeMedicationsAndRestrictions) {
    for (final med in p.leky) {
      await participantEditor.addMedication(med);
    }
    for (final r in p.omezeni) {
      if (useEnterForRestrictions) {
        // F5 Verification: Submit restriction via Enter key (TextInputAction.done)
        await participantEditor.addRestrictionViaEnter(r.popis);
      } else {
        await participantEditor.addRestriction(r);
      }
    }
  }
}

/// Scenario: Process Intake
///
/// Encapsulates the intake search, save, cancel, and modification flows.
/// Processes participants sequentially, signaling updates via callbacks.
Future<void> runProcessIntakeScenario({
  required WidgetTester tester,
  required IntakeRobot intake,
  required ParticipantEditorRobot participantEditor,
  required List<TestParticipant> participants,
  required List<int> intakeOrder,
  required int jaraDatasetIndex,
  required Future<void> Function(TestParticipant) onJaraCancelVerify,
  required Future<void> Function(TestParticipant) onJaraCreated,
  required Future<void> Function(TestParticipant, bool arrived) onParticipantSaved,
  Future<void> Function(TestParticipant, IntakeRobot)? onParticipantLoaded,
  ScreenshotCallback? onScreenshot,
  /// Controls whether the screenshot-run-specific autocomplete branch is used
  /// during intake. When false, the scenario will use the same
  /// `selectParticipant` path as the protected E2E test.
  bool useAutocompleteForScreenshot = true,
  /// Optional hook to customize how a participant is selected in the intake form.
  /// If provided and returns true, bypasses the default autocomplete selection.
  Future<bool> Function(TestParticipant, IntakeRobot)? onSelectParticipant,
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
        includeMedicationsAndRestrictions: true,
        useEnterForRestrictions: true,
      );
      await intake.tapCancel();
      await intake.waitForFormReady();

      // Verify DB state after cancel (delegated to test runner)
      await onJaraCancelVerify(p);

      // actual save
      await fillParticipantInIntakeForm(
        participantEditor: participantEditor,
        p: p,
        includeMedicationsAndRestrictions: true,
        useEnterForRestrictions: true,
      );
      if (onParticipantLoaded != null) {
        await onParticipantLoaded(p, intake);
      }
      await intake.tapSaveAndArrived();
      await onJaraCreated(p);
      continue;
    }

    bool handled = false;
    if (onSelectParticipant != null) {
      handled = await onSelectParticipant(p, intake);
    }

    if (!handled) {
      if (i == 1 && onScreenshot != null && useAutocompleteForScreenshot) {
        // Custom autocomplete flow for Božena Němcová to capture suggestions dropdown open state
        final fullName = '${p.jmeno} ${p.prijmeni}';
        final searchReady = await intake.waitForKey(
          'IntakeForm_personSearch_input',
          timeout: const Duration(seconds: 5),
        );
        if (!searchReady) {
          throw StateError('IntakeRobot: Search field not found within timeout');
        }

        await tester.tap(intake.personSearchInput);
        await tester.enterText(intake.personSearchInput, 'Bože');
        final suggestionVisible = await intake.waitForText(
          fullName,
          timeout: const Duration(seconds: 3),
          pollInterval: const Duration(milliseconds: 50),
        );
        if (!suggestionVisible) {
          throw StateError(
            'IntakeRobot: autocomplete suggestion "$fullName" not visible in time',
          );
        }

        // 12. suggestions dropdown open
        await onScreenshot('10_intake_form_autocomplete_open', 'NewIntakeFormImprovedScreen');

        await tester.tap(find.text(fullName).last);
        await boundedSettle(tester);
      } else {
        await intake.selectParticipant('${p.jmeno} ${p.prijmeni}');
      }
    }

    if (onParticipantLoaded != null) {
      await onParticipantLoaded(p, intake);
    }

    switch (i) {
      case 1: // P2 Božena
        await intake.modifyNote('Poznámka intake: Dorazila včas');
        if (onScreenshot != null) {
          await onScreenshot('11_intake_form_filled_showcase', 'NewIntakeFormImprovedScreen');
          // 11b: Capture document preview on the document view
          await intake.ensureDocumentViewVisible();
          await onScreenshot('11b_intake_document_preview', 'FileViewerScreen');
          await intake.ensureFormViewVisible();
        }
        await intake.tapSaveAndArrived();
        await intake.waitForFormReady();
        await onParticipantSaved(p, true);
        break;
      case 2: // P3 Jan Hus
        await participantEditor.addRestriction(
          TestRestriction.omezeni('Kontrola slunečního krému provedena'),
        );
        await intake.tapSaveAndArrived();
        await intake.waitForFormReady();
        await onParticipantSaved(p, true);
        break;
      case 3: // P4 Tomáš
        await intake.tapSave();
        await intake.waitForFormReady();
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
        await intake.waitForFormReady();
        await onParticipantSaved(p, true);
        break;
      default:
        await intake.tapSaveAndArrived();
        await intake.waitForFormReady();
        await onParticipantSaved(p, true);
    }
  }
}
