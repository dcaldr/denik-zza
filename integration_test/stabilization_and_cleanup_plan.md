# Integration Test Stabilization & Cleanup Plan

This document establishes the architecture, patterns, and execution protocol to stabilize our integration tests for the upcoming release. It ensures that new tests are easy to write, layout bugs can be detected, and the critical E2E tests are refactored safely.

---

## 1. The Scenario-Based Calling Schema (Separation of Concerns)

To enforce **Separation of Concerns**, **Single Responsibility**, and the **DRY (Don't Repeat Yourself)** principle, the integration test suite follows a layered structure. Each layer has a strict encapsulation boundary.

```
+-------------------------------------------------------+
|            1. RUNNER LAYER (Test Scripts)             |
|   e.g., blocked_append_test.dart, jursky_park_test    |
|   - Declares "what" is being tested.                  |
|   - No finders, no direct tester.tap, no setup logic. |
+---------------------------+---------------------------+
                            |
                            | Calls scenarios
                            v
+-------------------------------------------------------+
|             2. SCENARIOS / FLOWS LAYER                |
|   e.g., event_setup_scenario, process_intake_scenario |
|   - Combines multi-step user workflows.               |
|   - Reusable sequences of Robot actions.              |
+---------------------------+---------------------------+
                            |
                            | Drives UI actions
                            v
+-------------------------------------------------------+
|            3. ROBOT / PAGE OBJECT LAYER               |
|   e.g., event_editor_robot, intake_robot              |
|   - Encapsulates FINDERS and low-level UI ACTIONS.     |
|   - Taps, types, waits, and performs UI assertions.    |
+---------------------------+---------------------------+
                            |
                            | Asserts & Resizes
                            v
+-------------------------------------------------------+
|             4. INFRASTRUCTURE & HELPERS               |
|   e.g., db_verification_helpers, viewport_harness     |
|   - Database seeding, file cleanup, and viewport      |
|     resizing operations.                              |
+-------------------------------------------------------+
```

### Responsibility Matrix & Encapsulation Boundaries
1. **Test Runners:** Focus only on asserting final outcomes. They do not know about keys, widget types, or how to fill out forms.
2. **Scenarios:** Pure UI workflow orchestrators. They coordinate multiple robots to complete a task (like registering a participant). They hide the setup complexity and reduce code duplication.
3. **Robots:** Own the UI elements. Finder keys (e.g., `ValueKey('intake-input')`) are encapsulated here. Robots perform the action (like typing text) and the UI assertions (like verifying a field contains the typed text).
4. **Helpers & Seeders:** Handle backend state (in-memory SQLite seeding, file system cleaning) and environmental configurations (like changing screen size).

---

## 2. Why the Current Suite Needs Stabilization

An audit of the `integration_test/` folder identified several areas that violate these principles and cause friction during test development:

* **The God Runner Monolith:** The main test file [jursky_park_true_e2e_test.dart](./tests/protected_flow/jursky_park_true_e2e_test.dart) has a single, sequential E2E test block that runs for over 1,300 lines. A minor UI delay in one step causes the entire test to fail, preventing other unrelated checks from running.
* **Scope & Namespace Pollution:** Reusable helper methods (like `createEvent`, `createRecordBatch`) are declared as local functions inside `main()` in the test files. This makes them inaccessible to other tests, leading to copy-pasted code.
* **Leaky Test Actions:** Test files directly reference `WidgetTester` commands (like `tester.pumpAndSettle()` or `tester.tap()`), bypassing the Robots and leaking implementation details.
* **Empty and Misplaced Directories:** Sub-folders like `tests/csv/` are empty. Meanwhile, unit tests for database validation helpers ([validation_logic_test.dart](./tests/debug/validation_logic_test.dart)) are placed inside the E2E integration test runners directory.

---

## 3. Safe Refactoring Protocol for `jursky_park`

The Jurský Park E2E test is our "Holy Canary" test. It must survive and continue to serve as the critical E2E validation path for the project. Any refactoring must follow KISS (Keep It Simple, Sir), DRY, and clean code principles, using a strict git-based protocol:

1. **Step-by-Step Scenario Extraction:**
   * Extract only one block of logic (e.g., the registration flow) into a Scenario class at a time.
   * Run the test suite before and after the extraction to guarantee zero regression.
2. **One Clean Commit Rule:**
   * Commit the extraction and the simplified test call in **one isolated Git commit** containing no unrelated modifications.
   * If a regression occurs and cannot be resolved quickly, discard the changes and revert (`git checkout` / `git revert`) immediately to keep the master branch stable.
3. **No Refactoring for Size Alone:**
   * We will not split this test file just to make it smaller. We will only refactor to pull out truly reusable scenarios that other upcoming tests need to share, keeping the file structure clean and simple.

---

## 4. Setup & Teardown Lifecycle (State Isolation & Resource Protection)

To avoid database locking, connection timeouts, and state leaks between individual test runs, we enforce strict setup and teardown protocols managed by our global test configuration and helper utilities.

### A. Global Lifecycle Configuration
All integration tests run within the wrapper framework defined in [flutter_test_config.dart](./flutter_test_config.dart):
* **Single Run ID Grouping:** A unique timestamp-based `runId` is generated once at the start of a test run. This groups all temporary file writes under a single directory.
* **Global Cleanup:** The global `tearDown` ensures that the database connection is cleanly disposed of and temporary PDF output artifacts are deleted.
* **State Resets:** Hardware keyboard states are cleared automatically between tests to prevent stuck key events.

### B. Double-Disposal Prevention (`TeardownRegistry`)
Because both the global `tearDown` loop and individual test files may need to trigger database reset or resource cleanup, we use the singleton `TeardownRegistry` to manage ownership:
* **Disposal Guard:** Resources like the database connection or file artifacts are claimed using `TeardownRegistry.instance.claimOwnership('resource_name', TeardownScope.testLevel)`.
* **Lock & Timeout Protection:** If a resource has already been claimed for disposal, subsequent disposal calls return false immediately. This prevents duplicate closures which cause `ConnectionClosedException` or test runner hangs.

### C. Test-Level Isolation & Same-As-Main Configuration (`TestHarness`)
Every integration test runner file must configure its setup using our centralized test harness, which is built to mimic the main run settings:
1. **Initialize Binding & Locale:** Always call `await TestHarness.setUp()` inside the main `setUp` block to configure localization formats and binding instances.
2. **Same-As-Main UI Config:** When launching the app, tests call `await TestHarness.pumpApp(tester)`. This boots `const MyApp()` from `lib/main.dart` directly. By pumping the production root widget, tests automatically inherit identical themes, routing observer observers, locale delegations, and the responsive layout switcher builder (`ZzaAppConfig.responsiveBuilder`) from the real app.
3. **Mock overrides:** While using the main app's configuration, the harness overlays integration-specific environment properties (like `ModeCoordinator.setIntegrationTestMode()`) to safely isolate the filesystem and prevent touching production databases.

---

## 5. Phase-by-Phase Release Stabilization Checklist

- **Phase A: Infrastructure Setup**
  * Create the scenarios directory: `integration_test/infrastructure/scenarios/`.
- **Phase B: Extract Shared Scenarios**
  * Extract `EventSetupScenario` from Jurský Park.
  * Extract `ParticipantRegistrationScenario` from Jurský Park.
  * Extract `ProcessIntakeScenario` from Jurský Park.
- **Phase C: Extract Helper Classes**
  * Move local helpers (like database validation seeding) from test bodies into [db_verification_helpers.dart](./infrastructure/helpers/db_verification_helpers.dart) or new files under `infrastructure/helpers/`.
- **Phase D: Stabilize for Upcoming Release**
  * Implement the new integration tests for the upcoming release directly using these clean scenarios and robots, keeping them short, fast, and isolated.

---

## Appendix: Extra Reference Materials (Not Used for Current Stabilization/Cleanup)

### A. Full Codebase & Doc Viewport Reference Table
*Note: This reference table maps all screen sizes, breakpoints, and heights discussed across codebase configuration tokens, documentation, and the existing test suites.*

| Dimension / Viewport | Width (px) | Height (px) | Source Documents & Code | Layout Role & Relevance in Project |
| :--- | :---: | :---: | :--- | :--- |
| **iPhone SE / Small Phone** | `375` | `667` | `PLATFORM_VERIFICATION.md`, `UI_AUDIT_OVERVIEW.md` | Minimum target mobile size. UI must fit without horizontal scroll. |
| **Android / Standard Phone** | `360` | `640` | `new_record_page_viewport_responsive_test.dart` | Tested mobile viewport portrait mode. Triggers stacked (1-column) inputs. |
| **Mobile Breakpoint Width** | `< 600` | — | `AppBreakpoints.mobile`, `UI_AUDIT_DOCUMENTATION.md` | Threshold for switching from 2-column or 3-column rows to 1-column stack. |
| **Print Center Breakpoint** | `700` | — | `USER_FLOWS.md` | Width at which the Print Center layout switches between vertical/horizontal. |
| **iPad / Small Tablet** | `768` | `1024` | `PLATFORM_VERIFICATION.md` | Medium viewport (typically 2 columns for forms, 8 columns for grid). |
| **Tablet Breakpoint Width** | `900` | — | `AppBreakpoints.tablet` | Upper bound of medium size class. Triggers 2-column forms. |
| **CSV Table Min Width** | `960` | — | `USER_FLOWS.md`, `UI_AUDIT_OVERVIEW.md` | Absolute minimum width for horizontal CSV Table columns to prevent squishing. |
| **Wide Tablet** | `1100` | `800` | `new_record_page_viewport_responsive_test.dart` | Viewport size verifying tablet behavior. |
| **Desktop Breakpoint Width** | `1200` | — | `AppBreakpoints.desktop`, `UI_STANDARDS_CHECKLIST.md` | Lower bound of Expanded size class. Triggers 3-column forms & normal gutters. |
| **Windows Run Window** | `1280` | `720` | `AppBreakpoints.flutterRunWindowWidth` | Default runtime window dimensions on Windows. |
| **Small Laptop / Notebook** | `1366` | `768` | `PLATFORM_VERIFICATION.md`, `participant_form_layout_test.dart` | Primary user target. Checked to ensure scrollbars trigger under safety limit. |
| **Standard Laptop / Desktop**| `1440-1920` | — | `PLATFORM_VERIFICATION.md` | Primary target large screens. 3-column form layout, max content constraints active. |
| **Height Breakpoint (Safety)**| — | `800` | `AppBreakpoints.compactHeight` | Threshold below which layouts switch to scrollable to prevent button clipping. |
| **Compact Height Limit** | `1200` | `599` | `participant_form_layout_test.dart` | Critical viewport height testing scroll logic switch-over. |
| **Short Height Tablet** | `900` | `520` | `new_record_page_viewport_responsive_test.dart` | Viewport height testing short height viewport scrolling behavior. |

### B. Future Screen Layout Verification Strategy (Core Matrix)
*Note: This layout verification strategy is documented for future implementation and is not part of the active stabilization tasks.*

#### The Core Viewport Matrix
Layout verification runs on-demand or in CI across three target screen sizes:
* **Mobile Viewport:** `360 x 640`
* **Tablet Viewport:** `800 x 1024`
* **Desktop Viewport:** `1280 x 720`

#### The Execution Model
* **Default Mode (Fast):** By default, all integration tests run once using the default Windows viewport of `1280 x 720`.
* **Layout Matrix Mode (On-Demand/CI):** We will create a dedicated entry file or configuration flag to run target screens across the core matrix: `360 x 640`, `800 x 1024`, and `1280 x 720` to verify layouts remain stable on all form factors.

#### Resizing Utility Pattern
```dart
class ViewportHarness {
  static Future<void> runAtSize(
    WidgetTester tester, 
    Size size, 
    Future<void> Function() testBody,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    
    try {
      await testBody();
      expect(tester.takeException(), isNull, 
          reason: 'Layout overflow detected at size: $size');
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  }
}
```
