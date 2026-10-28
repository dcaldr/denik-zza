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

### 6. Unhandled Print Exception in `AggregatedPrintPage` [RESOLVED]
* **Location:** [`lib/print_ops2/aggregated_print_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/print_ops2/aggregated_print_page.dart#L198-L204)
* **Status:** ✅ **Vyřešeno.** Volání `SystemInterface.instance.printPdf` je obaleno v `try-catch` bloku, zrušení tisku zobrazuje informační SnackBar (*Tisk byl zrušen*) a výjimky jsou zachyceny s chybovým SnackBarem (*Chyba tisku: $e*, `AppColors.orangeText`). Indikátor `_loadingPdf` se bezpečně resetuje ve `finally`. (Commit `327d7a3`).
* **Test:** `test/print_ops2/aggregated_print_page_test.dart`

---

### 7. Physiologically Unsanitized Temperature Validation [RESOLVED]
* **Location:** [`lib/input/temperature_input.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/input/temperature_input.dart)
* **Status:** ✅ **Vyřešeno.** Přidána kontrola fyziologického rozsahu `34,0–45,9 °C` (`minTemperature = 34.0`, `maxTemperature = 45.9`). Hodnoty mimo rozsah vrací chybovou hlášku `Zadejte teplotu v rozsahu 34,0–45,9 °C`.
* **Test:** `test/input/temperature_input_test.dart`, `test/temperature_input_test.dart`

---

### 8. Dead Code in `PdfPageScopedDecoration`
* **Location:** [`lib/print_ops2/pdf_page_scoped_decoration.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/print_ops2/pdf_page_scoped_decoration.dart#L34-L55)
* **Description:** `PdfPageScopedDecoration.paint()` is 100% uncalled because `GeneratePdfTemplate` draws all borders directly on canvas in `buildBackground`.
* **Remediation Plan:** Remove `paint()` or refactor canvas drawing into the decoration.

---

### 9. Orphaned Helper Methods in `PrintCenterController` [RESOLVED]
* **Location:** [`lib/print_ops2/print_center_controller.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/print_ops2/print_center_controller.dart#L518-L575)
* **Status:** ✅ **Vyřešeno.** Mrtvý a netestovaný kód pomocných metod `fetchParticipantPdfData`, `fetchRestrictionsForParticipant` a `fetchMedicationsForParticipant` byl kompletně odstraněn v commitu `327d7a3` (`ref: cleanup`).

---

### 10. ActionDetail Participant Count Desynchronization on Return from Registration (Audit F1) [RESOLVED]
* **Location:** [`lib/screens2/event_detail.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/event_detail.dart) (`ActionDetail`)
* **Status:** ✅ **Vyřešeno.** Třída `_ActionDetailState` implementuje `RouteAware` a registruje se k `appRouteObserver`. Při návratu z jakékoliv vložené obrazovky (např. registrace účastníka přes `ParticipantRegistrationPage`) metoda `didPopNext()` automaticky vyvolá `_refreshEvent()` a `_loadParticipants()`, čímž okamžitě aktualizuje počty i seznam účastníků.

---

### 11. Form Wipeout & Gating on Late Participant Selection in `NewRecordPage` [RESOLVED]
* **Location:** [`lib/screens2/new_record/new_record_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/new_record_page.dart)
* **Status:** ✅ **Vyřešeno.** Vstupy jsou vždy editovatelné (`enabled: true`), odstraněna 40% opacita, nasazen schválený vodoznak (`opacity: 0.35`, `IgnorePointer`). Text se při prvním výběru nemaže a při záměně pacienta je k dispozici 3-stavový akční dialog (*Přenést ošetření*, *Zahodit a začít načisto*, *Zrušit*).
* **Detail Doc:** [`docs/todos/now-fix-new-record-late-participant-selection.md`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/docs/todos/now-fix-new-record-late-participant-selection.md)
* **Test:** `test/screens2/new_record/new_record_late_selection_test.dart` (4/4 testů zelených)


