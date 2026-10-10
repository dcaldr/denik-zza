import 'package:flutter_test/flutter_test.dart';
import 'base_robot.dart';

/// Robot for interacting with [NewIntakeFormImproved].
class IntakeRobot extends BaseRobot {
  IntakeRobot(super.tester);

  @override
  String get screenName => 'NewIntakeFormImprovedScreen';

  @override
  String? get expectedRoute => 'NewIntakeFormImprovedScreen';

  @override
  Iterable<ScreenCheckpoint> get screenCheckpoints => [
        ScreenCheckpoint('Intake form title', findKey('IntakeForm_title_text')),
        ScreenCheckpoint('Intake person search', findKey('IntakeForm_personSearch_input')),
        ScreenCheckpoint('Intake save button', saveButton),
      ];

  // Action buttons
  Finder get saveAndArrivedButton =>
      findKey('IntakeForm_saveAndArrived_button');
  Finder get saveButton => findKey('IntakeBottomRow_save_button');
  Finder get cancelButton => findKey('IntakeForm_cancel_button');

  /// Verifies the page is shown with action buttons.
  Future<void> verifyPageShown() async {
    await verifyScreenContract(reason: 'expected IntakeForm screen');
  }

  // Arrival progress badge
  Finder get arrivalProgressBadge =>
      findKey('IntakePersonRow_arrival_progress_badge');

  /// Verifies the arrival progress badge shows expected [arrived] / [total] count.
  Future<void> verifyArrivalProgress(int arrived, int total) async {
    expect(arrivalProgressBadge, findsOneWidget,
        reason: 'Arrival progress badge should be visible on intake form');
    expect(
      find.descendant(
        of: arrivalProgressBadge,
        matching: find.textContaining('$arrived / $total'),
      ),
      findsOneWidget,
      reason:
          'Arrival counter should show $arrived / $total arrived participants',
    );
  }

  /// Taps "uložit a přišel" button (save and mark as arrived).
  ///
  /// Uses settle:false because save triggers a CenterToast animation
  /// (~1.2s) that blocks pumpAndSettle unnecessarily. Callers must
  /// follow with waitForKey() for synchronization.
  Future<void> tapSaveAndArrived() async {
    await ensureFormViewVisible();
    await humanObservationDelay();
    await tap(saveAndArrivedButton, settle: false);
    incrementRound();
  }

  /// Taps "uložit" button (save only).
  ///
  /// Uses settle:false — same rationale as [tapSaveAndArrived].
  Future<void> tapSave() async {
    await ensureFormViewVisible();
    await humanObservationDelay();
    await tap(saveButton, settle: false);
    incrementRound();
  }

  /// Taps "neukládat" button (cancel).
  ///
  /// Uses settle:false — cancel resets the form which callers
  /// synchronize via waitForKey.
  Future<void> tapCancel() async {
    await ensureFormViewVisible();
    await tap(cancelButton, settle: false);
  }

  // Person search field, addressed by key (stable across locales/layouts).
  Finder get personSearchInput => findKey('IntakeForm_personSearch_input');

  /// Selects a participant from autocomplete by name.
  ///
  /// Types the first name to trigger dropdown, waits for suggestion to appear,
  /// then taps the full name suggestion.
  /// [fullName] should be in format "Jméno Příjmení" (e.g., "Karel Čapek")
  Future<void> selectParticipant(String fullName) async {
    // Wait for search field to be ready (spinner gone, field visible).
    final searchReady = await waitForKey(
      'IntakeForm_personSearch_input',
      timeout: const Duration(seconds: 5),
    );
    if (!searchReady) {
      throw StateError('IntakeRobot: Search field not found within timeout');
    }

    // Extract first name + first char of surname for unique matching
    final parts = fullName.split(' ');
    final firstName = parts.first;
    final searchQuery = parts.length > 1
        ? '$firstName ${parts[1][0]}'  // e.g., "Jan H"
        : firstName;

    // Use the unified BaseRobot helper to type, poll, and select
    await selectAutocompleteItem(
      personSearchInput,
      searchQuery,
      selectionText: fullName,
    );

    // Wait for form to populate with selected person's data (event-based).
    // Check the controller text via key — not screen text (brittle to format changes).
    final populated = await waitForCondition(
      () => readFieldText(findKey('ParticipantRegistrationForm_prijmeni_input')).trim().isNotEmpty,
      timeout: const Duration(seconds: 3),
      pollInterval: const Duration(milliseconds: 50),
    );
    if (!populated) {
      throw StateError(
        'IntakeRobot: Form did not populate after selecting "$fullName" '
        '(prijmeni field: "${readFieldText(findKey('ParticipantRegistrationForm_prijmeni_input'))}")');
    }
  }

  /// Modifies the note (poznámka) field.
  ///
  /// Used for testing note modification during intake.
  Future<void> modifyNote(String note) async {
    await ensureFormViewVisible();
    await enterText(findKey('ParticipantRegistrationForm_poznamka_input'), note);
  }

  /// Types a name into the intake search field to exercise the "new person" path.
  ///
  /// Used when a camp leader looks up someone's name but gets no autocomplete
  /// match because the person doesn't exist yet. With no match selected, the
  /// form stays in new-person mode (controller keeps id=-1).
  ///
  /// Call this BEFORE filling the intake form for participants not yet in
  /// the database. [fullName] format: "Jméno Příjmení" (e.g., "Jára Cimrman")
  Future<void> searchForNewPerson(String fullName) async {
    final searchReady = await waitForKey(
      'IntakeForm_personSearch_input',
      timeout: const Duration(seconds: 5),
    );
    if (!searchReady) {
      throw StateError('IntakeRobot: Search field not found within timeout');
    }

    // Type the full name — no autocomplete match will appear for a new person.
    await enterText(personSearchInput, fullName, settle: false);
      await smartSettle();

    // Verify we're still on the intake form (no navigation / selection happened).
    final formStillActive =
        findKey('IntakeForm_saveAndArrived_button').evaluate().isNotEmpty;
    expect(formStillActive, isTrue,
        reason: 'Intake form should still be active after typing new person name '
            '(no autocomplete item should have been selected for "$fullName")');
  }

  /// Waits for form to be ready for input after cancel.
  ///
  /// Strictly waits for the personSearch_input field to be completely cleared.
  Future<bool> waitForFormReady({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    return await waitForFieldToClear(
      personSearchInput,
      timeout: timeout,
    );
  }

  // --- Qualification Document (Zpusobilost) Upload ---

  /// Finder for the upload document button (keyed; text differs per layout).
  Finder get uploadDocumentButton => findKey('FileViewerLogic_uploadButton');

  /// Finder for the remove document button.
  Finder get removeDocumentButton =>
      find.byTooltip('Odstranit soubor');

  /// Mobile intake lays the form and the document viewer on separate PageView
  /// pages. These helpers move between them; on desktop the buttons do not
  /// exist, so both are no-ops.
  Finder get _nextPageButton => findKey('Intake_next_page');
  Finder get _prevPageButton => findKey('Intake_prev_page');

  /// Navigates to the document preview page on mobile (PageView page 1).
  Future<void> ensureDocumentViewVisible() async {
    if (_nextPageButton.evaluate().isNotEmpty) {
      if (uploadDocumentButton.evaluate().isEmpty || !isHittable(uploadDocumentButton)) {
        await tap(_nextPageButton, settle: false);
        await pumpSettleOrTimeout();
      }
    }
  }

  /// Navigates back to the participant form on mobile (PageView page 0).
  Future<void> ensureFormViewVisible() async {
    if (_prevPageButton.evaluate().isNotEmpty) {
      final formField = findKey('ParticipantRegistrationForm_prijmeni_input');
      if (formField.evaluate().isEmpty || !isHittable(formField)) {
        await tap(_prevPageButton, settle: false);
        await pumpSettleOrTimeout();
      }
    }
  }

  /// Taps the upload document button to trigger the file picker.
  Future<void> tapUploadDocument() async {
    await ensureDocumentViewVisible();
    final ready = await waitForKey(
      'FileViewerLogic_uploadButton',
      timeout: const Duration(seconds: 10),
    );
    if (!ready) {
      throw StateError(
        'Upload button did not appear — document page not reachable on this layout',
      );
    }
    await tap(uploadDocumentButton, settle: false);
    await pumpSettleOrTimeout();
  }

  /// Taps the remove document button to clear the selection.
  Future<void> tapRemoveDocument() async {
    await ensureDocumentViewVisible();
    await tap(removeDocumentButton);
  }

  /// Waits for and verifies that a document upload succeeded.
  ///
  /// Polls for the remove button to appear (indicating upload complete).
  /// No brittle time-based waits; stops polling once UI element appears.
  ///
  /// Throws [StateError] if upload does not complete within timeout.
  Future<void> verifyDocumentUploaded({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final uploadComplete = await _waitForTooltip(
      'Odstranit soubor',
      timeout: timeout,
    );
    expect(uploadComplete, isTrue,
        reason: 'Document upload did not complete within ${timeout.inSeconds}s');
    expect(uploadDocumentButton, findsNothing,
        reason: 'Upload button should disappear after document is loaded');
  }

  /// Waits for and verifies that the document was removed.
  ///
  /// Polls for the upload button to reappear (indicating removal complete).
  /// No brittle time-based waits; stops polling once UI element appears.
  Future<void> verifyDocumentRemoved({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final removalComplete = await waitForKey(
      'FileViewerLogic_uploadButton',
      timeout: timeout,
    );
    expect(removalComplete, isTrue,
        reason: 'Document removal did not complete within ${timeout.inSeconds}s');
    expect(removeDocumentButton, findsNothing,
        reason: 'Remove button should disappear after document is removed');
  }

  Future<bool> _waitForTooltip(
    String tooltip, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) {
    return waitForCondition(
      () => find.byTooltip(tooltip).evaluate().isNotEmpty,
      timeout: timeout,
      pollInterval: pollInterval,
    );
  }
}
