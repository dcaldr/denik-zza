# V1 Possible Bugs & Error Risks

> Documented for tracking. Left for later so focus remains strictly on test coverage and testable scenario workflows.

---

### 1. Intake Save Double-Tap Triggers False Error Toast
* **Location:** [`lib/screens2/controllers/intake_controller.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/controllers/intake_controller.dart#L104-L106) & [`lib/screens2/intake_form_improved.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/intake_form_improved.dart#L175-L206)
* **Description:** Rapidly double-tapping "Uložit a přišel" causes the second tap to hit `if (_isSaving) return false;` in `saveData`. `_handleSave` treats `false` as a failure and displays a red error toast (`"$participantName neuložen"`) right after the first tap successfully persisted the record to SQLite. The buttons are not disabled while `_isSaving` is true.
* **Remediation Plan:** Disable action buttons when `_controller.isSaving` is true, or ignore duplicate taps gracefully without popping error toasts.

---

### 2. Silent Data Loss on Autocomplete Switch in Intake
* **Location:** [`lib/screens2/intake_form_improved.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/intake_form_improved.dart#L114-L128)
* **Description:** Selecting another participant from autocomplete while the form has dirty edits immediately wipes the current form state without confirmation. `IntakeController.hasUnsavedChanges` exists in code ([L213-216](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/controllers/intake_controller.dart#L213-L216)) but is never checked by the UI.
* **Remediation Plan:** Check `hasUnsavedChanges` in `_onPersonSelected` and show a discard confirmation dialog if dirty.

---

### 3. Silent Data Loss on Page Dismissal (Missing `PopScope`)
* **Location:** [`lib/screens2/new_record/new_record_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/new_record_page.dart#L464-L466) & [`lib/screens2/intake_form_improved.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/intake_form_improved.dart#L228-L262)
* **Description:** Tapping "Zavřít" or triggering Android/system back navigation calls `Navigator.pop(false)` immediately without checking for unsaved changes. Any uncommitted clinical notes or intake data are dropped silently without confirmation.
* **Remediation Plan:** Wrap both screens with `PopScope` that checks dirty state and prompts before exiting.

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
