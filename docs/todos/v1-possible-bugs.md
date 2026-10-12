# V1 Possible Bugs & Error Risks

> Documented for tracking. Left for later so focus remains strictly on test coverage and testable scenario workflows.

---

### 1. Intake Save Double-Tap Triggers False Error Toast [RESOLVED]
* **Location:** [`lib/screens2/intake_form_improved.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/intake_form_improved.dart)
* **Status:** ✅ **Vyřešeno.** Přidán synchronní guard `_isSaving` na začátek `_handleSave`. Duplicitní kliknutí je bezpečně ignorováno bez červené chybové hlášky.
* **Test:** `test/screens2/intake_save_double_tap_test.dart`

---

### 2. Silent Data Loss on Autocomplete Switch in Intake [RESOLVED]
* **Location:** [`lib/screens2/intake_form_improved.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/intake_form_improved.dart) & [`lib/screens2/widgets/person_autocomplete.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/widgets/person_autocomplete.dart)
* **Status:** ✅ **Vyřešeno.** Přidán discard confirmation dialog v `_onPersonSelected`. Při stisku „Zrušit“ se resetuje autocomplete klíč a znovunačte jméno aktivního účastníka přes `initialValue`.
* **Test:** `test/screens2/intake_autocomplete_switch_test.dart`

---

### 3. Silent Data Loss on Page Dismissal (Missing `PopScope`) [RESOLVED]
* **Location:** [`lib/screens2/participant_registration_form.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/participant_registration_form.dart)
* **Status:** ✅ **Vyřešeno.** `ParticipantRegistrationPage` obalen do `PopScope(canPop: false)` s dynamickou detekcí `hasUnsavedChanges` přes textová pole i checkboxy a voláním `IntakeDialogs.showDiscardConfirmationDialog`.
* **Test:** `test/screens2/participant_registration_pop_scope_test.dart`

---

### 4. Intake Autocomplete Text Desynchronization
* **Location:** [`lib/screens2/widgets/person_autocomplete.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/widgets/person_autocomplete.dart#L70-L93)
* **Description:** Typing an unmatched name leaves the previously loaded participant in the form. Tapping save updates the previous participant instead of creating or alerting for the typed name.
* **Remediation Plan:** Reset `selectedPerson` or prompt to add a new person when typed query does not match any suggestion.

---

### 5. One-Way Arrival Latch in Intake
* **Location:** [`lib/screens2/controllers/intake_controller.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/controllers/intake_controller.dart#L123-L126)
* **Description:** `saveData(bool markAsArrived)` only sets `selectedPerson!.prisel = true`. There is no UI action or code branch to revert an accidental arrival mark (`prisel = false`) from the intake screen.
* **Remediation Plan:** Allow toggling arrival status or add an explicit unmark option.

---

### 6. Unhandled Print Exception in `AggregatedPrintPage`
* **Location:** [`lib/print_ops2/aggregated_print_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/print_ops2/aggregated_print_page.dart#L198-L204)
* **Description:** `SystemInterface.instance.printPdf` is invoked nakedly without a `try-catch` block. If the platform printing channel encounters an OS printer error or native dialog cancellation, the app crashes with an unhandled exception.
* **Remediation Plan:** Wrap with try-catch and display a localized SnackBar on error.

---

### 7. Physiologically Unsanitized Temperature Validation
* **Location:** [`lib/input/temperature_input.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/input/temperature_input.dart#L6-L18)
* **Description:** The regex `^[1-9]\d(?:[.,]\d{1,2})?$` accepts temperatures like `10°C` or `99.9°C`. There is no physiological sanity range clamp (e.g. 34.0°C – 43.0°C).
* **Remediation Plan:** Add min/max range checks (34.0–43.0°C) with a specific warning or validation message.

---

### 8. Dead Code in `PdfPageScopedDecoration`
* **Location:** [`lib/print_ops2/pdf_page_scoped_decoration.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/print_ops2/pdf_page_scoped_decoration.dart#L34-L55)
* **Description:** `PdfPageScopedDecoration.paint()` is 100% uncalled because `GeneratePdfTemplate` draws all borders directly on canvas in `buildBackground`.
* **Remediation Plan:** Remove `paint()` or refactor canvas drawing into the decoration.

---

### 9. Orphaned Helper Methods in `PrintCenterController`
* **Location:** [`lib/print_ops2/print_center_controller.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/print_ops2/print_center_controller.dart#L518-L575)
* **Description:** `fetchParticipantPdfData`, `fetchRestrictionsForParticipant`, and `fetchMedicationsForParticipant` are uncalled in production UI and untested.
* **Remediation Plan:** Remove or write dedicated unit tests if needed externally.

---

### 10. ActionDetail Participant Count Desynchronization on Return from Registration (Audit F1)
* **Location:** [`lib/screens2/event_detail.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/event_detail.dart) (`ActionDetail`)
* **Description:** Returning from `ParticipantRegistrationPage` to `ActionDetail` leaves a stale participant count (e.g. shows 2 instead of 4) until the user manually navigates away and back.
* **Remediation Plan:** Await `Navigator.push` result in `_onAddParticipant` and call `_loadParticipants()`, or bind the participant count to a reactive stream (`watchParticipantsByAction`) so the count updates immediately upon database changes.

---

### 11. Form Wipeout & Gating on Late Participant Selection in `NewRecordPage` [NOW FIX]
* **Location:** [`lib/screens2/new_record/new_record_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/new_record_page.dart#L135-L165)
* **Status:** 🔴 **NOW Fix Planned (Failing RED Widget Test created)**
* **Detail Doc:** [`docs/todos/now-fix-new-record-late-participant-selection.md`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/docs/todos/now-fix-new-record-late-participant-selection.md)
* **Failing Test:** `test/screens2/new_record/new_record_late_selection_test.dart`
* **Description:** `_onParticipantSelected` unconditionally clears `_titleController`, `_temperatureController`, `_descriptionController` when initial participant is selected without checking `_selectedParticipant != null`. Additionally, text inputs are hard-disabled (`enabled: false`) prior to selecting a participant.
* **Remediation Plan:** Only clear controllers on participant change (`isSwitching`), enable text input prior to participant selection.


