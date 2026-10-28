# Deník ZZA — Master Pre-Release Readiness Report

**Document**: `PRE_RELEASE_AUDIT_REPORT.md`  
**Target Release**: `v1.0.0` (Current repository baseline: `0.99.0+1`)  
**Audit Date**: 2026-10-28  
**Repository Working Directory**: `d:\dev\my_flutter_projects\our-awesome-semestral`  
**Host Environment**: Windows 11 Pro 64-bit (Build 26300), Flutter 3.44.8 (Channel stable), Dart SDK 3.x  
**Audit Mode**: Comprehensive Multi-Track Pre-Release Readiness & Forensic Quality Verification  

---

## 1. Executive Release Readiness Verdict

### **VERDICT: CONDITIONAL GO**

The Deník ZZA Flutter application is in an exceptional state of engineering hygiene, data persistence integrity, and test automation coverage. Automated static analysis reports **0 errors, 0 warnings, and 0 infos** (`flutter analyze --fatal-infos --fatal-warnings`). The full automated test suite passes **1,113+ tests** cleanly (with 0 failures and 2 documented test skips), Drift schema v1 verification passes 100%, atomic I/O routines in `FileManager` are fully covered, and release packaging toolchains for Windows, Android, and Linux WSL are operational.

During this audit run, safe fixes and requested improvements were applied directly:
- **Cross-platform App IDs unified** to `com.github.dcaldr.denik_zza` across Android, Windows Inno Setup, Linux CMake, macOS, and iOS (`com.github.dcaldr.denik-zza` for MSIX where hyphens are required by schema).
- **Body temperature bounds (`34,0–45,9 °C`)** implemented in `lib/input/temperature_input.dart` and verified by unit tests (`test/input/temperature_input_test.dart`, `test/temperature_input_test.dart`).
- **Dependency pinning & pruning** (`sqlite3: ^3.5.2`, `intl: ^0.20.2`, removed dead `state_persistence` and unused test assets `doc.jpg` / `565.pdf`).
- **Inno Setup installer bloat exclusion** (`Excludes: "*.msix,*.pdb,*.exp,*.lib"`) while strictly preserving the required UTF-8 BOM in `windows/installer/inno_setup.iss`.
- **Protected UI styling & legal website preserved**: `lib/screens2/widgets/intake_action_buttons.dart` (`⚠️ PROTECTED STYLING`) and `site/` (`index.html`, `privacy.html`) kept intact in strict compliance with `defensive-legal-writing`.
- **Arrival reversal & toggle in Intake + Participant Detail (Bug #5 resolved)**: Enabled reverting arrival status from Intake (dynamic orange button *„nepřišel a uložit“*) and toggling directly in Participant Detail, covered by unit and widget tests. Because the implementation spanned 11 files (contrary to the initial naive estimate), a formal Code & Functional Review is mandated before release.

**Release Condition**: Before incrementing the version in `pubspec.yaml` to `1.0.0+1` and executing `make release`, address the remaining items in Section 2 (Android release keystore signing, 4 responsive layout overflows, formal Code/Functional/Quality Review + Jurský Park E2E extension for the 11-file arrival toggle changeset, and optionally displaying `record.teplota` in `RecordListItem` history).

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                       PRE-RELEASE READINESS SCORECARD                       │
├───────────────────────────────────────┬──────────────┬──────────────────────┤
│ Quality Gate Dimension                │ Status       │ Automated Metric     │
├───────────────────────────────────────┼──────────────┼──────────────────────┤
│ Static Analysis (Flutter Analyzer)    │ GREEN (PASS) │ 0 issues found       │
│ Automated Test Suite Health           │ GREEN (PASS) │ 1,113+ passed, 0 fail│
│ Drift Database Schema Verification    │ GREEN (PASS) │ 4/4 schema tests ok  │
│ FileManager Atomic Persistence        │ GREEN (PASS) │ 12/12 I/O tests ok   │
│ Production Logging Standard           │ GREEN (PASS) │ 100% AppLogger.l     │
│ Cross-Platform App ID Alignment       │ GREEN (PASS) │ Unified to dcaldr    │
│ Temperature Validation Bounds         │ GREEN (PASS) │ 34,0–45,9 °C         │
│ Legal Defensiveness & GDPR Compliance │ GREEN (PASS) │ Strict passive voice │
│ Android Release Keystore Signing      │ ACTION REQ   │ Uses debug keystore  │
│ Multi-Viewport Layout Resilience      │ ACTION REQ   │ 4 layout overflows   │
│ Bug #5 Arrival Toggle Quality Review  │ ACTION REQ   │ Code & Func Review   │
│ Clinical UX Audit History Temperature │ ACTION REQ   │ Missing in list item │
└───────────────────────────────────────┴──────────────┴──────────────────────┘
```

---

## 2. Prioritized Release Blocker Checklist

This checklist isolates all open items that require engineering decisions or code modifications prior to or following the v1.0.0 release.

### 2.1 Critical / High Priority (Must Resolve Before Final Build & Tag)

1. **Android Production Release Signing Configuration**
   - **Location**: `android/app/build.gradle:53`
   - **Issue**: The release build type currently points directly to debug signing:
     ```groovy
     buildTypes {
         release {
             signingConfig signingConfigs.debug
         }
     }
     ```
   - **Risk**: Release APKs and Google Play AABs signed with the debug keystore are rejected by Google Play Console, lack security integrity, and prevent users from upgrading existing installations without wiping application data.
   - **Action Required**: Add standard `key.properties` loading logic (with fallback to debug signing if `key.properties` is absent locally) and declare `signingConfigs.release`. `.gitignore` has already been updated to protect `key.properties` and `*.keystore` / `*.jks`.

2. **Fix 4 Responsive Layout Overflows in Production Screens**
   - **Bug A — `ParticipantDetailPage` Action Buttons Row Overflow on Mobile**:
     - *File*: `lib/screens2/participant_detail.dart:137-181`
     - *Defect*: Action buttons ("Nový záznam" ~160px and "Tisknout záznamy" ~190px) sit in a rigid horizontal `Row`. Requiring 382px total width with 32px screen padding, it overflows horizontally by ~25px on standard 360px wide mobile portrait screens (available width: 328px).
     - *Remediation*: Replace `Row` with `OverflowBar(spacing: AppSpacing.s, overflowSpacing: AppSpacing.s, children: [...])` or `Wrap`.
   - **Bug B — `NewRecordPage` Dead-Zone Height Overflow (480px–700px on Desktop Windows)**:
     - *File*: `lib/screens2/new_record/new_record_page.dart:624`
     - *Defect*: Line 624 implements `final shouldUsePageScroll = isNarrow || constraints.maxHeight < 480.0;`, bypassing the design token `AppBreakpoints.compactHeight = 700.0`. On desktop windows sized between 480px and 700px height (e.g. 1024x650), available body height is ~466px, but the unscrollable column content requires 521px minimum height, triggering an unhandled ~55px vertical `RenderFlex overflowed`.
     - *Remediation*: Change the condition to: `final shouldUsePageScroll = isNarrow || AppBreakpoints.isCompactHeight(constraints.maxHeight);`.
   - **Bug C — `CsvImportScreen` Short Viewport Overflow in Landscape**:
     - *File*: `lib/screens2/csv/import_screen.dart:66-98`
     - *Defect*: The Scaffold body consists of an unscrollable `Column` with ~428px minimum intrinsic child height. On mobile landscape viewports (e.g. 640x360) or small desktop windows, the column overflows vertically by ~70px.
     - *Remediation*: Wrap the body `Padding` content in a `SingleChildScrollView`.
   - **Bug D — `NewRecordPageDialogs.showPoznamkaBottomSheet` Virtual Keyboard Overflow**:
     - *File*: `lib/screens2/new_record/new_record_page_dialogs.dart:28-38`
     - *Defect*: The modal bottom sheet sets `isScrollControlled: true` and adds `MediaQuery.of(context).viewInsets.bottom` padding to an unscrollable `Column`. When the on-screen keyboard appears on mobile devices, available height shrinks and causes vertical `RenderFlex` overflow.
     - *Remediation*: Wrap the inner Column content in a `SingleChildScrollView`.

3. **Missing Temperature Display in Treatment History (`RecordListItem`) — From `/medic-user-journey-feedback` Audit**
   - **Location**: `lib/screens2/widgets/record_list_widget.dart:309-494` (discovered via user note in `docs/reports/clinical_ux_audit/clinical_ux_audit_report.md:79`)
   - **Issue**: Although `NewRecordPage` saves `teplota` into `MemoryZaznam.teplota` and the PDF generator prints it, `RecordListItem` (used both in `NewRecordHistorySection` and `ParticipantDetailPage`) **never renders `widget.record.teplota`** in either `_buildCompactView()` or `_buildExpandedView()`.
   - **Remediation**: Display a compact temperature badge (e.g. `if (widget.record.teplota != null) '${widget.record.teplota} °C'`) in `_buildCompactView()` and/or `_buildExpandedView()`.

4. **Povinný Code, Functional & Code Quality Review: Bug #5 Arrival Toggle (11 dotčených souborů)**
   - **Kontext & Důvod**: Původní odhad agenta byl chybný a nekompetentní – změna byla prezentována jako triviální lokální úprava tlačítka, ale ve skutečnosti si vyžádala vertikální zásah do **11 souborů** a úpravu **21 testů** napříč controllery, callbacky, službami a dvěma obrazovkami (`Intake` a `ParticipantDetail`). Z důvodu tohoto selhání v počátečním posouzení rozsahu (blast radius) nesmí být změna ponechána bez formální kontroly.
   - **Požadavek na Review před Releasem**:
     1. **Code Quality & Architecture Review**:
        - `IntakeController.saveData([bool? markAsArrived])`: Prověřit čistotu a robustnost přechodu na tri-state (`true` = přišel, `false` = nepřišel, `null` = beze změny). Ověřit, že nedochází k race conditions s `_loadingFuture` a že `reset()` korektně čistí stav.
        - `SaveCallback` v `lib/screens2/shared/intake_types.dart`: Prověřit typovou bezpečnost napříč hierarchií `IntakeBottomRow` -> `IntakeActionButtons`.
        - `ParticipantService.updateParticipant`: Zkontrolovat dodržení kontraktu `DatabaseInterface` a architektury MVP.
     2. **Functional & Edge-Case Review**:
        - Prověřit hraniční stavy: První uložení nově vytvořeného účastníka (`id == -1`) vs. editace existujícího účastníka.
        - Prověřit chování při vícenásobném přepnutí stavu docházky tam a zpět (v `Intake` i v `ParticipantDetail`).
        - Prověřit dopad na reaktivní počítadlo `arrivedCount` / `totalCount` a filtr nedorazivších (`notArrived`).
     3. **UI / Design Review**:
        - Ověřit, že tlačítka v `IntakeActionButtons` na malých mobilech (360px viewport) netrhají layout a zachovávají proporce.
        - V `ParticipantDetailInfoCard` zkontrolovat řádek docházky s `TextButton` *„[Změnit]“* / *„[Označit příchod]“* a ověřit, že nedochází k `RenderFlex overflow` ani při zvýšeném škálování systémového písma.
     4. **Rozšíření E2E Scénáře Jurský Park**:
        - Doplnit do hlavního chráněného E2E testu (`integration_test/infrastructure/scenarios/jursky_park_workflow.dart` a `jursky_park_e2e_test.dart`) ověření reverze docházky: vyhledat na Intaku účastníka, který už dorazil, stisknout oranžové tlačítko *„nepřišel a uložit“*, ověřit toast a následně v `ParticipantDetail` zkontrolovat stav a vyzkoušet tlačítko pro přepnutí.

---

### 2.2 Medium Priority (Platform & UX Refinements)

1. **Android 10+ Scoped Storage Caveat on Custom Event Folder Selection**
   - **Location**: `lib/screens2/event_detail.dart:113, 117`
   - **Issue**: Calling `SystemInterface.instance.getDirectoryPath()` on Android 10–15 returns a `content://` URI tree. `Directory(folderPath).existsSync()` cannot resolve this path directly as a POSIX file path.
   - **Note**: The application's default sandbox storage (`getApplicationDocumentsDirectory()`) operates flawlessly. The limitation only affects manual custom folder selection on Android.
   - **Remediation**: Restrict custom directory picking to desktop platforms, or use Android Storage Access Framework (SAF) document tree streams.

2. **Multi-Resolution Windows Application Icon**
   - **Location**: `windows/runner/resources/app_icon.ico`
   - **Issue**: The current icon file is 1,275 bytes, containing only a single 48x48 raster generated from `flutter_launcher_icons.yaml:32` (`icon_size: 48`). When viewed on Windows 4K displays or high-DPI scaling (150%–250%), taskbar and Start Menu icons may appear blurry.
   - **Remediation**: Generate an `.ico` bundle containing 16x16, 24x24, 32x32, 48x48, 64x64, 128x128, and 256x256 mipmaps.

---

### 2.3 Low Priority / Post-v1 Technical Debt

1. **`sqlite3_flutter_libs` Upstream End-of-Life Migration**
   - **Location**: `pubspec.yaml:50`
   - **Context**: `sqlite3_flutter_libs` is flagged as `0.6.0+eol` because modern `package:sqlite3` v3+ supports Dart Native Assets (`code assets`). The current package continues to build cleanly and passes all Drift schema and runtime persistence tests.
   - **Action**: Migrate database initialization in `lib/database/drift_database/database.dart` to pure native assets during a subsequent minor version cycle (v1.1).

2. **Archiving or Deletion of Dead Legacy Code Trees**
   - **Locations**: `lib/screens/` (21 Dart files), `lib/print_ops/` (14 Dart files), `lib/main_old.dart`.
   - **Context**: Zero active imports or runtime references exist in `lib/screens2/`, `lib/print_ops2/`, `lib/main.dart`, or the test suite. All files are excluded in `analysis_options.yaml:12-18`.
   - **Action**: Safely archive to a separate maintenance branch or delete to eliminate repository noise.

3. **Monolithic Screen File Decomposition (250 LOC Guideline)**
   - **Locations**: 19 files exceed the 250 LOC guideline, led by `table_overview_screen.dart` (1546 LOC), `csv_review_shared.dart` (1071 LOC), `participant_registration_form.dart` (1016 LOC), and `new_record_page.dart` (743 LOC).
   - **Action**: Extract overlay panels, form builders, and dialog coordinators into dedicated widgets in `widgets/` subdirectories.

4. **Eliminate Hardcoded 500px Height in Mobile PDF Preview**
   - **Location**: `lib/print_ops2/widgets/mode_and_preview_stage.dart:158-164`
   - **Issue**: In vertical mode, `rightWidget` is constrained to `SizedBox(height: 500)`, causing nested scroll conflicts on small phone screens.
   - **Action**: Replace with dynamic layout or a tabbed preview switch.

---

## 3. Comprehensive Track-by-Track Audit Evidence

### 3.1 Track 1: Responsive Layout Across Screen Sizes & UI Design System Audit

*Audit Scope: 72 files in `lib/screens2/`, 43 files in `lib/print_ops2/`, and `lib/design_system/`. Accessibility (a11y) was explicitly excluded per dispatch.*

#### Breakpoint Handling Matrix
The application UI defines responsive behavior across four primary viewport categories:
1. **Desktop Expanded (`width >= 900px, height >= 700px`)**: Side-by-side flex layouts (`IntakeDesktopView` flex 3:2, `ModeAndPreviewStage` flex 3:4), pinned action footers, multi-column form rows. Layout is rock-solid at standard 1280x720, 1440x900, and 1920x1080 resolutions.
2. **Compact Height (`height <= 700px`)**: Controlled via `AppBreakpoints.compactHeight`. Form layouts switch to vertical scrolling via `ZzaScrollable` + `SingleChildScrollView`.
3. **Tablet (`600px <= width < 900px`)**: Adapts to 2-column form grids. In `AggregatedPrintPage`, widths between 600px and 850px render the bottom bar in `Row` mode, squishing the explanation text into ~150px.
4. **Mobile (`width < 600px`)**: Single-column forms, stacked buttons, compact badges (`NewRecordHealthBadges`), and 2-page swipeable `PageView` (`IntakeMobileView`).

#### Detailed Screen Findings
- **`IntakeMainContent` & `NewIntakeFormImproved`**:
  - Desktop: Form and Document Viewer side-by-side.
  - Mobile: Horizontal `PageView` (Page 1 = Form with `AutomaticKeepAliveClientMixin`; Page 2 = FileViewer). Form input state is preserved across swipes and dynamic desktop-to-mobile window resizing via `GlobalKey<ParticipantRegistrationFormState>`.
  - Identified layout hazard: When the mobile virtual keyboard appears, `IntakeBottomRow` (3 stacked buttons, ~160px height) remains pinned above the keyboard, compressing the active form viewport to < 90px on small screens.
- **`NewRecordPage`**:
  - Dynamically adapts chips: At width ≥ 600px, displays full chips (`NewRecordHealthChipWrap`); at width < 600px, displays compact circular badge icons (`NewRecordHealthBadges`) that open `NewRecordHealthBottomSheet` on tap.
  - Action buttons render in Scaffold `bottomNavigationBar` on desktop, but move to the scrollable body on mobile.
  - Sizing bug: Dead-zone overflow between 480px and 700px height documented in Section 2.1.
- **`PrintCenter` & `AggregatedPrintPage`**:
  - 4-step wizard with `StepBadgeRow` header in horizontal scroll view.
  - Mobile mode in `AggregatedPrintPage` stacks selection counts, explanation text, and print button; desktop mode places them in a single row.
- **`CsvReview` (`CsvImportScreen` & `TableOverviewScreen`)**:
  - `CsvImportScreen` overflows on short screens (< 450px height) due to unscrollable Column.
  - `TableOverviewScreen` (1546 LOC) uses coordinated `_headerScrollController` and `_bodyScrollController` with manual `jumpTo` listeners; sticky header takes ~180px vertical height.

#### Design System & Token Compliance
- **Material 3 Buttons**: Active production screens (`lib/screens2/`, `lib/print_ops2/`) follow the M3 button hierarchy (`FilledButton`, `OutlinedButton`, `TextButton`), while `lib/screens2/widgets/intake_action_buttons.dart` preserves its explicitly protected styling (`⚠️ PROTECTED STYLING - DO NOT MODIFY BUTTON COLORS`).
- **Language Boundaries**: **100% Czech UI Strings**. Zero unlocalized English strings exist in user-facing dialogs, snackbars, or headers.
- **Hardcoded Colors**: Raw `Colors.*` tokens remain in 6 isolated widgets (`missing_folder_warning_card.dart` `Colors.amber`, `participant_list_screen.dart` `Colors.grey`, `person_autocomplete.dart` `Colors.grey`, `file_viewer_screen_widget.dart` `Colors.red`, `app_drawer.dart` `Colors.white`, `new_record_page_dialogs.dart` `Colors.red.shade700`).
- **Missing Semantic Keys**: 4 button elements lack explicit semantic keys (`ParticipantListScreen:131`, `ParticipantEditPage:139`, `IntakeDialogs:24,28`, `AggregatedPrintPage:234,238`).

---

### 3.2 Track 2: Core Functionality, Data Integrity & Clinical UX Audit Reconciliation

#### A. Reconciliation Table: `docs/todos/v1-possible-bugs.md`
Every tracked item was verified against actual code implementation:

| # | Item Description | Status in Code | Verifiable Evidence & Implementation Notes |
|---|---|---|---|
| **1** | Intake Save Double-Tap False Error Toast | **RESOLVED** | `lib/screens2/intake_form_improved.dart:142-192`: Synchronous guard `_isSaving`. Covered by `test/screens2/intake_save_double_tap_test.dart`. |
| **2** | Silent Data Loss on Autocomplete Switch in Intake | **RESOLVED** | `lib/screens2/intake_form_improved.dart:105-125`: `_onPersonSelected` invokes `IntakeDialogs.showDiscardConfirmationDialog`; cancelling resets `_personAutocompleteKey = UniqueKey()` restoring the active person's name. Covered by `test/screens2/intake_autocomplete_switch_test.dart`. |
| **3** | Silent Data Loss on Page Dismissal (`PopScope`) | **RESOLVED** | `lib/screens2/participant_registration_form.dart:898-918`: Wrapped in `PopScope(canPop: false)`. Covered by `test/screens2/participant_registration_pop_scope_test.dart`. |
| **4** | Intake Autocomplete Text Desynchronization | **RESOLVED / BY DESIGN** | In `IntakeForm`, the top bar (`PersonAutocomplete`) is purely a search/lookup field (with clear button `IntakeForm_personSearch_clearButton`), while the actual person data being saved is edited in `ParticipantRegistrationForm` (`jmeno` / `prijmeni` fields) directly below. Merely typing in the search box intentionally does not wipe the loaded form (which would violate `F-03` clinical safety), and cancelling a switch restores the active person's name in the search field (`test/screens2/intake_autocomplete_switch_test.dart`). |
| **5** | One-Way Arrival Latch in Intake & Missing Arrival Toggle in Detail | **RESOLVED** | `lib/screens2/controllers/intake_controller.dart`, `lib/screens2/widgets/intake_action_buttons.dart`, `lib/screens2/participant_detail.dart`: Umožněna reverze docházky (`prisel = false`), dynamická změna tlačítka na oranžové *„nepřišel a uložit“* s ikonou `remove_circle_outline`, toast s `Icons.info_outline` a přepínání v detailu přes `TextButton`. Pokryto v `intake_bugs_and_edge_cases_test.dart`, `intake_action_buttons_test.dart`, `participant_detail_cards_test.dart`. *(Vyžaduje formální Code & Functional Review dle Sekce 2.1 bod 4).* |
| **6** | Unhandled Print Exception in `AggregatedPrintPage` | **RESOLVED** | `lib/print_ops2/aggregated_print_page.dart:179-209`: Wrapped in `try-catch` with localized SnackBars and `finally` reset. |
| **7** | Physiologically Unsanitized Temperature Validation | **RESOLVED** | `lib/input/temperature_input.dart`: Enforces `34.0 <= parsed <= 45.9` (`Zadejte teplotu v rozsahu 34,0–45,9 °C`). Covered by `test/input/temperature_input_test.dart` & `test/temperature_input_test.dart`. |
| **8** | Dead Code in `PdfPageScopedDecoration` | **OPEN (Hygiene)** | `lib/print_ops2/pdf_page_scoped_decoration.dart:34-50`: `paint()` is dormant; active PDF generator draws lines in `GeneratePdfTemplate:148-165`. |
| **9** | Orphaned Methods in `PrintCenterController` | **RESOLVED** | Deleted from `print_center_controller.dart` in commit `327d7a3`. |
| **10** | `ActionDetail` Participant Count Desync (Audit F1) | **RESOLVED** | `lib/screens2/event_detail.dart:36-89`: Uses `RouteAware.didPopNext()` to reload event & participants. Verified by `test/screens2/event_detail_refresh_test.dart`. |
| **11** | Form Wipeout on Late Participant Selection | **RESOLVED** | `lib/screens2/new_record/new_record_page.dart`: Inputs always enabled, 3-option switch dialog preserves notes. Covered by `test/screens2/new_record/new_record_late_selection_test.dart` (4/4 passed). |

#### B. Reconciliation of `/medic-user-journey-feedback` Artifacts (`docs/reports/clinical_ux_audit/`)
All findings from both clinical UX audit runs (`runs/2026-10-03_1330_multi` and `runs/2026-10-11_0947_android_multi_person_lifecycle`) were cross-checked against current code:

| Audit ID | Finding | Current Status in Code | Evidence |
|---|---|---|---|
| **F-01 / F2** | Jedno generické pole pro rodiče a telefon (matka/otec) | **ZÁMĚR (V1)** | Vědomé zjednodušení pro V1 (`post-v1-schema-multiple-parent-contacts.md`). |
| **F-02** | Oříznutí dlouhého textu kritické alergie v chipu (`...`) | **ČÁSTEČNĚ ŘEŠENO / K ZVÁŽENÍ** | `new_record_health_info.dart:177`: V inline řádku má chip `maxChars = 25` s `Tooltip`em a po kliknutí (`onTap`) otevře `NewRecordHealthBottomSheet` s plným zalomeným textem (`maxChars: 10000`). Pokud má být plný zalomený text rovnou v inline buňce bez klikání, je třeba upravit `maxChars` / `Wrap` v `NewRecordHealthInfo`. |
| **F-03** | Ochrana před nechtěným přepsáním rozepsaných dat / opuštěním formuláře | **RESOLVED** | `PopScope` nasazen v `NewIntakeFormImproved`, `ParticipantRegistrationPage` i `NewRecordPage` + potvrzovací dialogy při přepnutí osoby. |
| **F-04** | Chybějící tlačítko „Zpět“ v AppBaru registrace účastníka | **RESOLVED** | `participant_registration_form.dart:921-928`: `leading: canPop ? IconButton(key: Key('ParticipantRegistrationPage_back_button'), icon: Icon(Icons.arrow_back), ...) : null`. |
| **F-05** | Chybějící rychlý rozklik „Kdo ještě nepřišel“ na vstupním filtru | **RESOLVED** | `intake_person_row.dart:35-113`: Kliknutí na počítadlo přítomných otevře dialog `Kdo ještě nepřišel (N)` (`Key('IntakePersonRow_notArrivedDialog')`) s proklikem rovnou do příjmu. |
| **F-06** | Přímý tisk z ordinace nepřebírá aktivního pacienta | **RESOLVED** | `new_record_page.dart:368-376`: `_navigateToPrintFlow` předává `ctrl.selectParticipant(_selectedParticipant!)` a `initialParticipant: _selectedParticipant`. |
| **F-07 / F6** | Souhrnný indikátor / filtr neodbaveného tisku v Tiskovém centru | **ODLOŽENO (Post-V1)** | Dokumentováno v `post-v1-mobile-intake-and-batch-print-filters.md` a v triage ledgeru označeno jako odložené pro V1. |
| **F-08 / F3** | Kopírování údajů rodiny u sourozenců | **ZÁMĚR / ODLOŽENO** | V triage ledgeru uzavřeno jako edge-case mimo rozsah V1. |
| **F-09** | Chybí křížek pro vyčištění vyhledávacího pole ve Vstupním filtru | **RESOLVED** | `person_autocomplete.dart:199-208`: Přidán `IconButton` s klíčem `Key('IntakeForm_personSearch_clearButton')`. |
| **F1 (Android)** | Chybějící auto-refresh počtu účastníků při návratu z registrace na `ActionDetail` | **RESOLVED** | `event_detail.dart:36-89`: Vyřešeno přes `RouteAware.didPopNext()` + test `event_detail_refresh_test.dart`. |
| **F4 (Android)** | Stavový indikátor příchodu v `ParticipantList` | **ZÁMĚR (Post-V1)** | Viz `docs/todos/nedostavil-se-pozdni-prichody-a-predcasne-odchody.md`. |
| **F5 (Android)** | Vertikální délka přijímacího formuláře na mobilu | **ODLOŽENO (Post-V1)** | Viz `docs/todos/post-v1-mobile-intake-and-batch-print-filters.md`. |
| **Poznámka Milník 2 (`clinical_ux_audit_report.md:79`)** | **Propisování teploty do historie úrazů (`RecordListItem`)** | **OPEN (Viz Sekce 2.1 bod 3)** | `lib/screens2/widgets/record_list_widget.dart:309-494`: `RecordListItem` vůbec nevykresluje `widget.record.teplota` ani v zabaleném (`_buildCompactView`), ani v rozbaleném (`_buildExpandedView`) stavu! |

---

### 3.3 Track 3: Platform Configurations, Packaging & Build Pipelines

#### Application Identifiers (Unified)
All platform configurations have been synchronized to `com.github.dcaldr.denik_zza` (with `com.github.dcaldr.denik-zza` in MSIX where underscores are disallowed by schema):
- Android (`android/app/build.gradle:25, 40`): `com.github.dcaldr.denik_zza`
- Windows Inno Setup (`windows/installer/inno_setup.iss:22`): `com.github.dcaldr.denik_zza`
- Windows MSIX (`pubspec.yaml:149`): `com.github.dcaldr.denik-zza`
- Linux (`linux/CMakeLists.txt:10`): `com.github.dcaldr.denik_zza` *(updated)*
- macOS (`macos/Runner/Configs/AppInfo.xcconfig:11`, `project.pbxproj`): `com.github.dcaldr.denik_zza` *(updated)*
- iOS (`ios/Runner.xcodeproj/project.pbxproj`): `com.github.dcaldr.denik_zza` *(updated)*

#### Windows Configuration Audit
- `windows/runner/Runner.rc:63-106`: Full resource metadata (`CompanyName="Dan Caldr"`, `FileDescription="Deník ZZA"`, `ProductName="Deník ZZA"`).
- `windows/installer/inno_setup.iss`: UTF-8 BOM preserved on line 1; line 65 updated with `Excludes: "*.msix,*.pdb,*.exp,*.lib"`; process safety directives active (`CloseApplications=yes`).

#### Release Tooling Verification
- `dart run tool/release.dart check-available` (Exit code 0)
- `dart run tool/release.dart version-check` (Exit code 0): `Version validated: 0.99.0+1 (SemVer: 0.99.0, Quad: 0.99.0.1)`.

---

## 4. Summary of Direct Changes Currently in Working Tree

1. **Application IDs unified to `com.github.dcaldr.denik_zza`**: `linux/CMakeLists.txt`, `macos/Runner/Configs/AppInfo.xcconfig`, `macos/Runner.xcodeproj/project.pbxproj`, `ios/Runner.xcodeproj/project.pbxproj`, `release-plan-todo.md`.
2. **Body temperature validation restricted to `34,0–45,9 °C`**: `lib/input/temperature_input.dart`, `test/input/temperature_input_test.dart`, `test/temperature_input_test.dart`, `docs/todos/v1-possible-bugs.md`.
3. **`pubspec.yaml` hygiene**: Pinned `sqlite3: ^3.5.2` and `intl: ^0.20.2`, removed unused `state_persistence: 0.1.0`, removed unused test assets `assets/doc.jpg` and `assets/565.pdf`. Version preserved at `0.99.0+1`.
4. **`windows/installer/inno_setup.iss`**: Added `Excludes: "*.msix,*.pdb,*.exp,*.lib"` with UTF-8 BOM intact.
5. **Dev code isolation & root cleanup**: Moved `lib/screens2/main_UI_dev.dart` to `lib/dev/ui/main_UI_dev.dart` (updated `test/tmd_main_ui_dev_test.dart`), removed 4 temporary root files (`maybe_bad_revert.patch`, `tmp_*.md`), added keystore ignore rules to `.gitignore`, and updated `README.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, `docs/todos/v1-bad-packages.md`.
6. **Arrival reversal & toggle in Intake + Participant Detail (Bug #5 resolved across 11 files)**:
   - `lib/screens2/shared/intake_types.dart`: `SaveCallback` upraven na `bool? markAsArrived`.
   - `lib/screens2/controllers/intake_controller.dart`: `saveData([bool? markAsArrived])` umí ukládat `prisel = false` i zachovat stávající stav při `null`.
   - `lib/screens2/widgets/intake_action_buttons.dart`: Dynamická změna tlačítka na oranžové *„nepřišel a uložit“* (ikona `remove_circle_outline`) při `prisel == true`.
   - `lib/screens2/widgets/intake_bottom_row.dart` & `lib/screens2/intake_form.dart`: Propasírování nového podpisu callbacku.
   - `lib/screens2/intake_form_improved.dart`: Oranžový toast *„[Jméno] označen jako nepřišel“* s `Icons.info_outline`.
   - `lib/screens2/services/participant_service.dart`: Přidána metoda `updateParticipant`.
   - `lib/screens2/widgets/participant_detail_info_card.dart`: Čistý typografický řádek `Docházka:` s `TextButton` *„[Změnit]“* / *„[Označit příchod]“*.
   - `lib/screens2/participant_detail.dart`: Metoda `_toggleArrival` pro atomické přepnutí a uložení docházky s potvrzujícím toastem.
   - `test/screens2/widgets/intake_action_buttons_test.dart`: Testy pro nový stav tlačítka a callbacky.
   - `test/intake/intake_bugs_and_edge_cases_test.dart`: Test Bug #5 upraven z dokumentace limitace na ověření reverze docházky.
   - `test/screens2/participant_detail_cards_test.dart`: Integrační testy přepnutí docházky a zobrazení v detailu.
   - **Důraz na review & E2E rozšíření**: Kvůli chybnému počátečnímu odhadu agenta a rozptylu změn napříč 11 soubory je v Sekci 2.1 (bod 4) explicitně vyžadován formální Code, Functional & Code Quality Review a rozšíření chráněného E2E testu Jurský park před releasem.
