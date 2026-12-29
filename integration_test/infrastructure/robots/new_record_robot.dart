import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import 'base_robot.dart';

// Import test data models for createRecordFromTestData
import '../data/models/test_record.dart';

/// Robot for interacting with [NewRecordPage].
///
/// This robot provides methods to:
/// - Select participants via autocomplete
/// - Fill record title and description
/// - Save/cancel records
/// - Navigate to print flows
/// - Create records from TestRecord data (E2E helper)
///
/// ## Keys Used (from `new_record_page.dart`):
/// - `NewRecordPage_participantAutocomplete`
/// - `NewRecordPage_title_input`
/// - `NewRecordPage_description_input`
/// - `NewRecordPage_poznamka_input`
/// - `NewRecordPage_save_button`
/// - `NewRecordPage_cancel_button`
/// - `NewRecordPage_print_full_button`
/// - `NewRecordPage_print_append_button`
/// - `NewRecordPage_health_info_toggle`
/// - `NewRecordPage_zpusobilost_button`
class NewRecordRobot extends BaseRobot {
  NewRecordRobot(super.tester);

  // Form inputs
  Finder get participantAutocomplete =>
      findKey('NewRecordPage_participantAutocomplete');
  Finder get titleInput => findKey('NewRecordPage_title_input');
  Finder get descriptionInput => findKey('NewRecordPage_description_input');
  Finder get poznamkaInput => findKey('NewRecordPage_poznamka_input');
  Finder get temperatureInput => findKey('NewRecordPage_temperature_input');
  /// Mobile-only note editor (bottom sheet) — inline input does not exist there.
  Finder get poznamkaSheetIcon => findKey('NewRecordPage_poznamka_icon');
  Finder get poznamkaSheetInput =>
      findKey('NewRecordPage_poznamka_bottomsheet_input');
  Finder get poznamkaSheetSave =>
      findKey('NewRecordPage_poznamka_bottomsheet_save');

  // Actions
  Finder get saveButton => findKey('NewRecordPage_save_button');
  Finder get cancelButton => findKey('NewRecordPage_cancel_button');

  // Print buttons
  Finder get printFullButton => findKey('NewRecordPage_print_full_button');
  Finder get printAppendButton => findKey('NewRecordPage_print_append_button');

  // Health info
  Finder get healthInfoToggle => findKey('NewRecordPage_health_info_toggle');
  Finder get zpusobilostButton => findKey('NewRecordPage_zpusobilost_button');

  /// Taps health info trigger (badges on narrow layout, chips/toggle on wide layout)
  /// to open the health details bottom sheet.
  Future<void> tapHealthInfo() async {
    final badges = findKey('NewRecordPage_health_badges');
    if (badges.evaluate().isNotEmpty) {
      await tap(badges);
      return;
    }
    final toggle = findKey('NewRecordPage_health_info_toggle');
    if (toggle.evaluate().isNotEmpty) {
      await tap(toggle);
      return;
    }
    final allergyChip = find.byTooltip('Alergie na neúspěch a diletantství');
    if (allergyChip.evaluate().isNotEmpty) {
      await tap(allergyChip);
      return;
    }
    throw StateError('Health info trigger not found on NewRecordPage');
  }

  /// Closes the health details bottom sheet modal.
  Future<void> closeHealthBottomSheet() async {
    final closeBtn = findKey('HealthDetailsModal_close_button');
    if (closeBtn.evaluate().isNotEmpty) {
      await tap(closeBtn);
    } else {
      await tester.binding.handlePopRoute();
    }
  }

  /// Verifies the způsobilost document button is enabled.
  Future<void> verifyZpusobilostButtonEnabled(bool enabled) async {
    final button = tester.widget<IconButton>(zpusobilostButton);
    expect(button.onPressed != null, equals(enabled),
        reason: 'Způsobilost button enabled status should be $enabled');
  }

  /// Taps the způsobilost document button.
  Future<void> tapZpusobilostButton() async {
    await tap(zpusobilostButton);
    await smartSettle();
  }

  Future<void> tapBirthdateInfo() async {
    await tap(findKey('NewRecordPage_birthdate_info_icon'));
  }

  Future<void> closeBirthdateInfoDialog() async {
    await tap(findKey('NewRecordPage_birthdate_dialog_close'));
  }

  Future<void> tapDateTimeChange() async {
    await tap(findKey('datetime_change_button'));
  }

  Future<void> cancelTimePicker() async {
    // Material time picker: text button on desktop, icon button on Android.
    if (find.text('Zrušit').evaluate().isNotEmpty) {
      await tap(find.text('Zrušit'));
      return;
    }
    if (find.text('Cancel').evaluate().isNotEmpty) {
      await tap(find.text('Cancel'));
      return;
    }
    await tap(find.byIcon(Icons.close));
  }

  /// Verifies the page is shown with key form elements.
  Future<void> verifyPageShown() async {
    await pumpSettleOrTimeout();
    expect(participantAutocomplete, findsOneWidget);
    expect(titleInput, findsOneWidget);
    expect(descriptionInput, findsOneWidget);
    expect(saveButton, findsOneWidget);
  }

  /// Selects a participant by name via autocomplete.
  ///
  /// Calls the unified BaseRobot method to handle typing, dropdown polling,
  /// and tapping the matching suggestion.
  ///
  /// [fullName] should be in format "Jméno Příjmení" (e.g., "Karel Čapek")
  Future<void> selectParticipant(String fullName) async {
    await selectAutocompleteItem(participantAutocomplete, fullName);
    final selected = await waitForCondition(
      () => find.descendant(
        of: findKey('NewRecordPage_participant_header'),
        matching: find.textContaining(fullName),
      ).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 5),
      pollInterval: const Duration(milliseconds: 100),
    );
    if (!selected) {
      final diag = diagnoseInteractionFailure(
        findKey('NewRecordPage_participant_header'),
        'selectParticipant("$fullName")',
      );
      throw StateError(
        'NewRecordRobot: Participant "$fullName" was not selected or header not populated.\n$diag',
      );
    }
  }

  /// Enters text into the title field.
  Future<void> enterTitle(String title) async {
    await enterText(titleInput, title);
  }

  /// Enters text into the description field.
  Future<void> enterDescription(String description) async {
    await enterText(descriptionInput, description);
  }

  /// Enters text into the poznámka (note) field.
  ///
  /// Desktop renders the note inline; on a phone it is edited in a bottom
  /// sheet opened from an overlay icon (different key).
  Future<void> enterNote(String note) async {
    if (poznamkaInput.evaluate().isNotEmpty) {
      await enterText(poznamkaInput, note);
      return;
    }
    await tap(poznamkaSheetIcon);
    final sheetReady = await waitForKey(
      'NewRecordPage_poznamka_bottomsheet_input',
      timeout: const Duration(seconds: 5),
    );
    if (!sheetReady) {
      throw StateError('Note bottom sheet did not open on this layout');
    }
    await enterText(poznamkaSheetInput, note);
    await tap(poznamkaSheetSave);
  }

  /// Taps the save button.
  /// Uses settle: false to prevent 4-second hangs on the success SnackBar
  /// during slow mode, and to maintain consistency in fast mode.
  Future<void> tapSave() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await pumpSettleOrTimeout();
    await humanObservationDelay();
    await tap(saveButton, settle: false);
    incrementRound();
  }

  /// Taps the cancel button.
  Future<void> tapCancel() async {
    await unfocus();
    await tap(cancelButton, settle: false);
  }

  /// Taps the full print button.
  Future<void> tapPrintFull() async {
    await tap(printFullButton);
  }

  /// Taps the append print button.
  Future<void> tapPrintAppend() async {
    await tap(printAppendButton);
  }

  /// Creates a medical record for a participant using TestRecord data.
  ///
  /// Convenience method that:
  /// 1. Selects participant by name
  /// 2. Fills title and description from TestRecord
  /// 3. Saves the record
  ///
  /// Example:
  /// ```dart
  /// await robot.createRecordFromTestData(
  ///   'Karel Čapek',
  ///   TestRecord(nazev: 'Bolest hlavy', popis: 'Podán Ibalgin'),
  /// );
  /// ```
  Future<void> createRecordFromTestData(
    String participantFullName,
    TestRecord record,
  ) async {
    await selectParticipant(participantFullName);
    await enterTitle(record.nazev);
    await enterDescription(record.popis);

    if (record.teplota != null) {
      await enterText(temperatureInput, record.teplota!.toStringAsFixed(1));
    }

    if (record.poznamka != null) {
      await enterNote(record.poznamka!);
    }

    await tapSave();
  }

  /// Waits for form to be ready for input after submit/cancel.
  ///
  /// Strictly waits for the Title field to be completely cleared.
  /// Note: We do not wait for the Autocomplete field to clear because
  /// NewRecordPage intentionally preserves the selected participant
  /// after saving to allow entering multiple records rapidly.
  Future<bool> waitForFormReady({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    return await waitForFieldToClear(
      titleInput,
      timeout: timeout,
    );
  }

  /// Taps the first history record in the history list to expand or collapse it.
  Future<void> toggleFirstHistoryRecord({Duration timeout = const Duration(seconds: 5)}) async {
    final historyItems = find.byType(RecordListItem);
    final sw = Stopwatch()..start();
    while (sw.elapsed < timeout && historyItems.evaluate().isEmpty) {
      await pumpSettleOrTimeout();
    }
    expect(historyItems, findsAtLeastNWidgets(1),
        reason: 'Expected at least one history record to toggle');
    await tap(historyItems.first);
    await pumpSettleOrTimeout();
  }

  /// Verifies whether a history record item is expanded (showing Icons.expand_less).
  void verifyHistoryExpanded({required bool isExpanded}) {
    expect(
      find.byIcon(Icons.expand_less),
      isExpanded ? findsOneWidget : findsNothing,
      reason: 'History record expansion state mismatch',
    );
  }

  Finder get unsavedBadge => find.text('Neuloženo');
  Finder get unsavedBadgeIcon => find.byIcon(Icons.warning_amber);

  /// Verifies whether the "Neuloženo" badge and warning icon are visible in the header.
  void verifyUnsavedBadgeVisible(bool visible) {
    if (visible) {
      expect(unsavedBadge, findsOneWidget,
          reason: 'Badge "Neuloženo" should be visible in header');
      expect(unsavedBadgeIcon, findsOneWidget,
          reason: 'Warning icon (Icons.warning_amber) should be visible in header');
    } else {
      expect(unsavedBadge, findsNothing,
          reason: 'Badge "Neuloženo" should NOT be visible in header');
      expect(unsavedBadgeIcon, findsNothing,
          reason: 'Warning icon (Icons.warning_amber) should NOT be visible in header');
    }
  }

  /// Verifies temperature badge text in history list, scrolling the history
  /// list if the record is outside the currently visible bounded viewport.
  Future<void> verifyTemperatureBadgeInHistory({
    required int recordId,
    required String expectedText,
    bool expanded = false,
  }) async {
    final keyName = expanded
        ? 'RecordListItem_expandedTemperatureBadge_$recordId'
        : 'RecordListItem_temperatureBadge_$recordId';
    final badge = findKey(keyName);
    if (badge.evaluate().isEmpty) {
      final historyListScrollable = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      if (historyListScrollable.evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(
          badge,
          80.0,
          scrollable: historyListScrollable.first,
        );
        await pumpSettleOrTimeout();
      }
    }
    expect(badge, findsOneWidget,
        reason: 'Temperature badge $keyName should be visible in history');
    expect(
      find.descendant(of: badge, matching: find.text(expectedText)),
      findsOneWidget,
      reason: 'Temperature badge $keyName should contain text "$expectedText"',
    );
  }

  /// Confirms transferring clinical notes to a new participant in the switch dialog.
  Future<void> confirmSwitchTransfer() async {
    final transferButton = findKey('switch_dialog_transfer_button');
    expect(transferButton, findsOneWidget,
        reason: 'Switch dialog transfer button should be present');
    await tap(transferButton, settle: false);
    await pumpSettleOrTimeout();
  }

  /// Confirms "Uložit a tisknout" in the unsaved record dialog before printing.
  Future<void> confirmSaveAndPrint() async {
    final saveAndPrintBtn = find.text('Uložit a tisknout');
    expect(saveAndPrintBtn, findsOneWidget,
        reason: '"Uložit a tisknout" button should be present in unsaved record dialog');
    await tap(saveAndPrintBtn, settle: false);
    await pumpSettleOrTimeout();
  }
}
