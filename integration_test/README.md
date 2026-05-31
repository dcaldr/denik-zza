# Integration Test Suite — Developer Guide

Deník ZZA integration tests protect the 4-phase medical camp workflow. Tests run against a real Windows app, file-based database, and real Flutter widget tree.

---

## Quick Start

```powershell
# Run the canary full E2E test (always before release)
flutter test -d windows integration_test/tests/protected/jursky_park_e2e_test.dart

# Run all workflow tests (focused, fast, real DB)
flutter test -d windows integration_test/tests/workflows/

# Run specific test
flutter test -d windows integration_test/tests/workflows/participant_edit_test.dart -v
```

> **`-d windows` is required.** Flutter errors without it when multiple devices connected.

---

## Architecture Overview

**Five-layer test taxonomy** — see [TEST_ARCHITECTURE.md](TEST_ARCHITECTURE.md) for full details:

| Layer | Location | DB | Speed | Purpose |
|-------|----------|-----|-------|---------|
| Unit Logic | `test/` | In-memory | <5s | Single function |
| Widget | `test/widgets/` | In-memory | 5-20s | Single component |
| **Workflows** (NEW) | `integration_test/tests/workflows/` | **Real FS** | 20-60s | One user action |
| Scenarios | `integration_test/tests/scenarios/` | **Real FS** | 1-2min | Multi-step flow |
| **E2E Protected** | `integration_test/tests/protected/` | **Real FS** | 5-10min | Full workflow |

Tests in the integration layer organize into four layers. Each has a strict responsibility boundary:

```
┌─────────────────────────────────────────────────────────┐
│  1. RUNNER LAYER  (integration_test/tests/*_test.dart)  │
│  Declares WHAT is being tested.                         │
│  Contains DB assertions and world-state mutations.      │
│  No direct WidgetTester calls. No widget keys here.     │
└───────────────────────┬─────────────────────────────────┘
                        │ calls
                        ▼
┌─────────────────────────────────────────────────────────┐
│  2. SCENARIO LAYER  (infrastructure/scenarios/)         │
│  Orchestrates multi-step user workflows.                │
│  Calls Robots in sequence. Reusable across tests.       │
│  No DB assertions. No WidgetTester directly.            │
└───────────────────────┬─────────────────────────────────┘
                        │ drives
                        ▼
┌─────────────────────────────────────────────────────────┐
│  3. ROBOT LAYER  (infrastructure/robots/)               │
│  Owns widget Keys and low-level UI actions.             │
│  tap(), enterText(), ensureVisible(), expect() on UI.   │
│  One Robot per screen/page.                             │
└───────────────────────┬─────────────────────────────────┘
                        │ queries / seeds
                        ▼
┌─────────────────────────────────────────────────────────┐
│  4. HELPERS & SEEDERS  (infrastructure/helpers|data/)   │
│  DB seeding, DB verification, viewport configuration.   │
│  DbVerificationHelpers, JurskyParkSeeder, etc.          │
└─────────────────────────────────────────────────────────┘
```

---

## Folder Map

```
integration_test/
│
├── README.md                         ← You are here
├── flutter_test_config.dart          ← Global lifecycle: setUp/tearDown, logging,
│                                        locale, ModeCoordinator.initializeRunId()
│
├── infrastructure/
│   ├── builders/                     ← NEW: TestDataBuilder (fluent setup API)
│   │   ├── test_data_builder.dart    ← .withEvent().withParticipant().seed()
│   │   └── test_setup_state.dart     ← Return type: {ids, titles, ...}
│   │
│   ├── robots/                       ← One file per screen (page objects)
│   │   ├── base_robot.dart           ← Shared: tap, enterText, waitForKey, pump...
│   │   ├── event_list_robot.dart     ← EventListPage (dashboard)
│   │   ├── event_detail_robot.dart   ← EventDetailPage (participant list + search)
│   │   ├── event_editor_robot.dart   ← EventEditorPage (create/edit event form)
│   │   ├── participant_editor_robot.dart ← ParticipantRegistrationForm + EditPage
│   │   ├── participant_detail_robot.dart ← ParticipantDetailPage
│   │   ├── intake_robot.dart         ← NewIntakeFormImproved
│   │   ├── new_record_robot.dart     ← NewRecordPage
│   │   ├── print_center_robot.dart   ← PrintCenterService page
│   │   └── [screen]_robot.dart       ← Pattern: one per screen
│   │
│   ├── scenarios/                    ← Reusable multi-step workflows
│   │   ├── event_setup_scenario.dart           ← Create event via UI
│   │   ├── participant_registration_scenario.dart ← Full registration
│   │   └── process_intake_scenario.dart        ← All intake flows
│   │
│   ├── helpers/
│   │   ├── db_verification_helpers.dart ← All DB assertions
│   │   ├── bounded_settle.dart          ← pumpAndSettle with guard
│   │   ├── test_step_logger.dart        ← Structured logging
│   │   └── teardown_registry.dart       ← Prevents double-disposal
│   │
│   ├── data/
│   │   ├── datasets/
│   │   │   └── jursky_park_data.dart    ← 15 Czech participants + event
│   │   ├── models/
│   │   │   ├── test_participant.dart
│   │   │   ├── test_medication.dart
│   │   │   ├── test_restriction.dart
│   │   │   └── test_record.dart
│   │   ├── seeders/
│   │   │   └── jursky_park_seeder.dart  ← Bulk seeding
│   │   └── shared_infrastructure.dart   ← Helpers: createTestEvent(), ...
│   │
│   └── robot_test_constants.dart        ← Shared key constants
│
└── tests/
    ├── sanity_check_test.dart           ← Smoke test: app launches
    │
    ├── protected/                       ← E2E canary tests (protected from refactoring)
    │   └── jursky_park_e2e_test.dart    ← FULL WORKFLOW: event→intake→records→append
    │
    ├── workflows/                       ← NEW: Focused tests (file-based DB, fast)
    │   ├── participant_edit_test.dart   ← Edit one field, verify DB
    │   ├── print_single_record_test.dart ← Print one record
    │   └── [workflow]_test.dart         ← Pattern: describe action + scope
    │
    ├── scenarios/                       ← Multi-step UI flows (file-based DB)
    │   ├── intake_flow_test.dart        ← Create event + register + intake
    │   └── [scenario]_test.dart         ← Pattern: multi-step flow with UI
    │
    └── [other groups as needed]
```

---

## Key Concepts

### Naming Convention
Use these terms consistently when naming tests and grouped test areas:

- `e2e` for the full end-to-end path from start to finish.
- `workflow` for a focused user flow or a small set of related steps.
- `targeted` for a narrow troubleshooting or bug-reproduction test.
- `scenario` for a reusable multi-step UI flow helper.
- `suite` for an existing top-level grouping of related tests.

Do not invent extra suite layers beyond the existing grouping that already exists in the repo.

### Robot
A page-object wrapper around a single screen. Owns all widget `Key` references and provides human-readable action methods. **Never access WidgetTester directly in test runners — go through a Robot**.

```dart
// ✅ Good
await eventDetail.searchParticipant('Karel');
await eventDetail.tapParticipantDetailButtonByIndex(0);

// ❌ Bad — leaks implementation details into the runner
await tester.enterText(find.byKey(Key('EventDetail_searchField')), 'Karel');
```

### Scenario
A reusable function that orchestrates a multi-step user workflow by calling Robots in sequence. Scenarios live in `infrastructure/scenarios/` and accept callbacks for steps requiring DB assertions (which stay in the runner).

### Dataset
A `const` list of `TestParticipant` objects in `infrastructure/data/datasets/`. `TestParticipant` is the unified data model used by both seeders (`.toCompanion()`) and Robots (`fillFromTestData()`).

### Seeder
A class that populates an `AppDatabase` directly (no UI). Use seeders when your test needs a pre-existing state before the UI is opened. `JurskyParkSeeder.seed(db)` creates the full 15-participant Jurský Park dataset in one call.

### ExpectedWorldState
A helper class in `infrastructure/data/expected_world_state.dart` that tracks what the DB *should* contain, independently of Robot actions. Useful for large multi-step tests where you mutate state across many steps and want a single point of truth.

### DbVerificationHelpers
All DB assertions in one place. Key methods:

| Method | What it checks |
|--------|---------------|
| `verifyCompleteParticipant(p)` | All fields + medications + restrictions |
| `verifyMedications(participantId, expected)` | Exact count + name + dosage |
| `verifyRestrictions(participantId, expected)` | Exact count + text + type (omezení/alergie) |
| `verifyArrivalStatus(...)` | `prisel` flag in DB |
| `verifyNote(...)` | `poznamka` field |
| `waitForParticipantPersisted(...)` | Async polling — waits until DB confirms save |
| `verifyParticipantCount(n)` | Total participants in current event |

---

## Seeding vs UI Creation

| Use seeding when... | Use UI creation when... |
|---------------------|------------------------|
| You need pre-existing data as test *precondition* | You are testing the creation flow itself |
| Speed matters (no UI overhead) | You want to exercise the full user journey |
| Focused tests targeting a specific screen | E2E tests validating the full workflow |

```dart
// Seed full dataset in setUp (backend)
import '../../infrastructure/helpers/db_access.dart';
final db = getAppDatabase();
await JurskyParkSeeder.seed(db);

// Then launch app and go straight to the feature under test
app.main();
await boundedSettle(tester);
// → App boots with all 15 participants already in DB
```

---

## The Canary Rule

**`integration_test/tests/protected/jursky_park_e2e_test.dart` is protected.** It is the full 4-phase E2E workflow test covering:
- Phase 1: Create event + register 15 participants
- Phase 2: Process intake for all 16 participants (including Jára Cimrman added during intake)
- Phase 2.5: Edit a participant mid-event
- Phase 3-6: Medical records, printing, append printing

Rules:
1. **Never modify the Canary to make other tests pass**
2. **Never skip a phase to make it faster**
3. **Run it before every release**: `flutter test -d windows integration_test/tests/protected/jursky_park_e2e_test.dart`

---

## Quick Start: Writing a New Focused Workflow Test

See [TEST_ARCHITECTURE.md](TEST_ARCHITECTURE.md) for full patterns. Quick example:

1. Create your file in `tests/workflows/my_feature_workflow_test.dart`
2. Copy the structure from `ema_restrictions_test.dart` as your template
3. In `setUp`: call `ModeCoordinator.setIntegrationTestMode(testName: 'focused_my_feature')` + seed
4. In `tearDown`: call `DatabaseWrapper.dispose()`
5. In the test body: construct robots → `app.main()` → navigate → interact → assert DB
6. Log steps with `AppLogger.l.i('[Focused/MyFeature] step description')`
7. Run with `flutter test -d windows integration_test/tests/workflows/my_feature_workflow_test.dart`

### Minimal Template

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/main.dart' as app;
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/utils/app_logger.dart';

import '../../infrastructure/data/seeders/jursky_park_seeder.dart';
import '../../infrastructure/robots/event_list_robot.dart';
import '../../infrastructure/robots/event_detail_robot.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Focused - My Feature', () {
    setUp(() async {
      await ModeCoordinator.setIntegrationTestMode(testName: 'focused_my_feature');
      final db = getAppDatabase();
      await JurskyParkSeeder.seed(db); // full 15-participant dataset
    });

    tearDown(() async {
      await DatabaseWrapper.dispose();
    });

    testWidgets('My feature works correctly', (tester) async {
      final dashboard = EventListRobot(tester);
      final eventDetail = EventDetailRobot(tester);
      final dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());

      AppLogger.l.i('[Focused/MyFeature] Launching app');
      app.main();
      await dashboard.pumpAndSettle();

      // navigate, interact, assert...
    });
  });
}
```

---

## Robot Reference

| Robot | Screen | Key actions |
|-------|--------|-------------|
| `EventListRobot` | Dashboard / Event list | `tapEvent()`, `navigateToIntakeForm()`, `navigateToPrintCenter()` |
| `EventDetailRobot` | Event detail + participant list | `searchParticipant()`, `tapParticipantDetailButtonByIndex()`, `tapAddParticipant()` |
| `EventEditorRobot` | Create/edit event form | `fillEventForm()`, `tapSave()` |
| `ParticipantEditorRobot` | Registration + Edit form | `fillFromTestData()`, `addMedication()`, `addRestriction()`, `tapSubmit()` |
| `ParticipantDetailRobot` | Participant detail page | `verifyPageShown()`, `tapEdit()`, `tapNewRecord()` |
| `IntakeRobot` | Intake form | `selectParticipant()`, `tapSaveAndArrived()`, `tapSave()`, `tapCancel()` |
| `NewRecordRobot` | New medical record form | `fillRecord()`, `tapSave()` |
| `PrintCenterRobot` | Print center | `tapPersonModeCard()` |
| `PersonModeFlowRobot` | Person-mode print selection | `selectParticipant()`, `selectPrintMode()` |

---

## Common Pitfalls

| Problem | Solution |
|---------|----------|
| `Multiple devices connected` error | Always pass `-d windows` |
| Test hangs indefinitely | Use `boundedSettle(tester)` instead of `pumpAndSettle()`, or set `timeout: Timeout(Duration(seconds: N))` |
| DB state leaks between tests | Each test must call `DatabaseWrapper.dispose()` in `tearDown` |
| `pump()` with a duration as timing hack | Anti-pattern — use `waitForKey()` or polling helpers instead |
| `print()` statements | Never — always use `AppLogger.l.i/w/e(...)` |
| Direct `tester.tap()` in test runner | Use a Robot method instead |
| Modifying the Canary test to fix a failure | Never — fix the production code or write a new focused test |
