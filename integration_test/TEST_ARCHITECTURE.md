# Integration Test Architecture & Organization

**Status**: Active architecture plan (May 2026)  
**Protected**: `integration_test/tests/protected/jursky_park_e2e_test.dart` (do not refactor)

---

## Executive Summary

Five-layer test taxonomy that keeps tests DRY, avoids duplication with widget/unit tests, and scales cleanly:

- **Unit Logic** (`test/`) → In-memory DB, <5s, single function
- **Widget** (`test/widgets/`) → In-memory DB, 5-20s, single component  
- **Focused Workflows** (`integration_test/tests/workflows/`) → **Real FS**, 20-60s, one action
- **Scenario Flows** (`integration_test/tests/scenarios/`) → **Real FS**, 1-2min, multi-step UI
- **E2E Protected** (`integration_test/tests/protected/`) → **Real FS**, 5-10min, full workflow

---

## Key Principles

### 1. Real Filesystem Tests (Not In-Memory)
All integration tests use `ModeCoordinator.setIntegrationTestMode()` for file-based DB:
```dart
setUp(() async {
  await ModeCoordinator.setIntegrationTestMode(testName: 'my_test');
  // Uses real file-based DB in isolated directory, NOT in-memory
});
```

**Exception**: Only very targeted logic tests use `AppDatabase.testInMemory()` → those belong in `test/` folder, not `integration_test/`.

### 2. TestDataBuilder Pattern (New)
Encapsulates DB seeding for focused tests:
```dart
final setup = await TestDataBuilder.forTest('participant_edit')
  .withEvent('Test Event')
  .withParticipant('Karel Čapek', pojistovna: 'VZP')
  .withMedication('Paralen')
  .seed(db);

// Returns: {eventId, eventTitle, participantId, participantName, ...}
// Handles: Directory creation, DB writes, cache updates
```

### 3. No Duplication Across Test Layers
- **Never in Integration Tests**: Single-function validation, widget rendering, field state
- **Always in Unit/Widget Tests**: CSV parsing, phone number formatting, date validation, button presses
- **Only in Integration Tests**: Full workflows combining service + UI + DB

### 4. Close to Reality
- File-based DB (real behavior)
- Real event directory structure
- Print logic verified (but no actual PDF output)
- Use production code paths, not mock shortcuts

---

## Directory Structure (Target)

```
integration_test/
├── tests/
│   ├── protected/                          # E2E canary tests (do not refactor)
│   │   └── jursky_park_e2e_test.dart       # FULL WORKFLOW: event→intake→records→append
│   │
│   ├── workflows/                          # NEW: Focused workflow tests (real FS, file-based DB)
│   │   ├── participant_edit_test.dart      # Edit address, phone, note
│   │   ├── print_single_record_test.dart   # Print 1 record for 1 participant
│   │   ├── intake_one_participant_test.dart # Arrive single participant
│   │   └── [workflow]_test.dart            # Pattern: describe action + scope
│   │
│   ├── scenarios/                          # Multi-step UI workflows (real FS)
│   │   ├── README.md                       # How to write scenarios
│   │   ├── intake_flow_test.dart           # Create event → register 3 → process intake
│   │   └── [scenario]_test.dart            # Pattern: event setup + UI-based actions
│   │
│   └── [other organized groups as needed]
│
├── infrastructure/
│   ├── builders/                           # NEW: Setup builders
│   │   ├── test_data_builder.dart          # Fluent DB seeding API
│   │   └── test_setup_state.dart           # Return type: {ids, titles, etc}
│   │
│   ├── scenarios/                          # Existing: UI workflows (use Scenarios)
│   │   ├── event_setup_scenario.dart
│   │   ├── participant_registration_scenario.dart
│   │   └── process_intake_scenario.dart
│   │
│   ├── robots/                             # Existing: Page objects
│   │   ├── event_list_robot.dart
│   │   ├── event_editor_robot.dart
│   │   ├── intake_robot.dart
│   │   └── [screen]_robot.dart
│   │
│   ├── helpers/                            # Existing: Utilities
│   │   ├── db_verification_helpers.dart
│   │   ├── test_step_logger.dart
│   │   ├── bounded_settle.dart
│   │   └── teardown_registry.dart
│   │
│   └── data/                               # Existing: Test data
│       ├── datasets/
│       ├── seeders/
│       ├── models/
│       └── shared_infrastructure.dart
│
└── TEST_ARCHITECTURE.md                   # This file
```

---

## Test Layer Reference

### Layer 1: Unit Tests (`test/`)
**When to write**: Single function logic  
**Setup**: In-memory DB via `AppDatabase.testInMemory()`  
**Speed**: <5 seconds  
**Examples**:
- CSV parsing and validation
- Phone number formatting
- Date comparisons
- Insurance company name fuzzy matching
- Validation error messages

**Do NOT duplicate here**: 
- ❌ Full workflows (use integration tests)
- ❌ Navigation between screens (use integration tests)

---

### Layer 2: Widget Tests (`test/widgets/`)
**When to write**: Single component behavior  
**Setup**: In-memory DB, mock services  
**Speed**: 5-20 seconds  
**Examples**:
- Field validation on input
- Button enable/disable states
- Form reset after submit
- Dropdown filtering
- Checkbox toggle states

**Current tests**: `new_record_page_*_test.dart`, `restrictions_widget_test.dart`

**Do NOT duplicate here**:
- ❌ Database persistence (use integration tests)
- ❌ Multi-screen navigation (use integration tests)

---

### Layer 3: Focused Workflow Tests (`integration_test/tests/workflows/`)
**When to write**: Single user action with real DB  
**Setup**: `TestDataBuilder` + `ModeCoordinator.setIntegrationTestMode()`  
**Speed**: 20-60 seconds  
**Scope**: 1-2 screens, 1 action  
**Examples**:
- Edit participant address → verify DB updated
- Print single participant record → verify state changes
- Intake one participant → verify arrival flag set
- Add medication to participant → verify leky table
- Toggle restriction type → verify omezeni table

**Pattern**:
```dart
setUp(() async {
  await ModeCoordinator.setIntegrationTestMode(testName: 'edit_address');
  final setup = await TestDataBuilder.forTest('edit_address')
    .withEvent('Test')
    .withParticipant('Karel Čapek')
    .seed(db);
});

testWidgets('Edit address persists to DB', (tester) async {
  app.main();
  await dashboard.tapEvent(setup.eventTitle);
  await detail.tapEdit(setup.participantName);
  await editor.enterAdresa('New Address');
  await editor.tapSubmit();
  
  final addr = await dbHelpers.getParticipantField('adresa');
  expect(addr, 'New Address');
});
```

---

### Layer 4: Scenario Tests (`integration_test/tests/scenarios/`)
**When to write**: Multi-step UI workflows  
**Setup**: File-based DB, create data through UI (using Scenarios)  
**Speed**: 1-2 minutes  
**Scope**: 3-4 screens, multiple actions  
**Examples**:
- Create event from dashboard → verify list updated
- Register 3 participants through form → verify all in DB
- Process intake batch with search and filters
- Print multiple records with state tracking

**Pattern**:
```dart
setUp(() async {
  await ModeCoordinator.setIntegrationTestMode(testName: 'intake_batch');
});

testWidgets('Process 3 participants through intake', (tester) async {
  app.main();
  await runEventSetupScenario(...);
  await runParticipantRegistrationScenario(...);
  await runProcessIntakeScenario(...);
  
  final arrived = await dbHelpers.getArrivedCount();
  expect(arrived, 3);
});
```

---

### Layer 5: E2E Protected Tests (`integration_test/tests/protected/`)
**When to write**: Full workflow validation for release  
**Setup**: File-based DB, comprehensive UI-based setup  
**Speed**: 5-10 minutes  
**Scope**: All 4 phases (PreEvent → Intake → Event → AfterEvent)  
**Protected**: `jursky_park_e2e_test.dart` — **Do not refactor**  
**Examples**:
- Full Jurský Park: Create event → register 15 participants → process intake → create records → print → append → archive
- Any workflow that spans the entire app lifecycle

**Rules**:
- ✅ Can add new tests
- ✅ Can add new test groups within existing E2E tests
- ❌ Do not refactor the core structure of `jursky_park_e2e_test.dart`
- ❌ Do not split into micro-tests (defeats the purpose of canary testing)

---

## TestDataBuilder API (New Infrastructure)

### Location
`integration_test/infrastructure/builders/test_data_builder.dart`

### Usage
```dart
// Simple case: event + 1 participant
final setup = await TestDataBuilder.forTest('test_name')
  .withEvent('Event Title', dateFrom: ..., dateTo: ...)
  .withParticipant('First Last', pojistovna: 'VZP', rc: '...')
  .seed(db);

// Complex case: multiple participants with data
final setup = await TestDataBuilder.forTest('complex_test')
  .withEvent('Jurský Park')
  .withParticipants([
    ('Karel Čapek', 'VZP'),
    ('Milada Horáková', 'OZP'),
  ])
  .withMedicationsFor('Karel Čapek', ['Paralen', 'Ibuprofen'])
  .withRestrictionsFor('Milada Horáková', [
    ('Alergie na penicilin', 'alergie'),
  ])
  .seed(db);

// Result: TestSetupState
// {
//   eventId: int,
//   eventTitle: String,
//   participantIds: {String name -> int id},
//   participantNames: List<String>,
//   paramedicId: int,
//   ...
// }
```

### Key Behavior
- ✅ Uses `ModeCoordinator` (file-based DB)
- ✅ Creates event directory structure
- ✅ Sets up cache (currentActionID)
- ✅ Creates paramedic (required)
- ✅ Creates insurance companies (on demand)
- ✅ Returns navigation state for tests

---

## Migration Path (Safe)

### Phase 1: Setup Infrastructure (Week 1)
- [x] Create `infrastructure/builders/`
- [ ] Implement `TestDataBuilder`
- [ ] Implement `TestSetupState`

### Phase 2: Reorganize Protected (Week 1)
- [ ] Move `protected_flow/jursky_park_true_e2e_test.dart` → `protected/jursky_park_e2e_test.dart`
- [ ] Verify it still passes (same behavior, new location)

### Phase 3: Create Workflows (Week 2)
- [ ] Create `tests/workflows/` directory
- [ ] Convert `focused/*_test.dart` → workflows with `TestDataBuilder`
- [ ] Each test: 20-60s, one action, file-based DB

### Phase 4: Move Scenarios (Week 2)
- [ ] Move `intake/intake_form_focused_test.dart` → `scenarios/intake_form_test.dart`
- [ ] Fix to use file-based DB, not `DevEnvironment.initialize()`

### Phase 5: Cleanup (Week 3)
- [ ] Move logic tests to `test/` folder
- [ ] Delete empty directories
- [ ] Update documentation

---

## Running Tests

```bash
# Full protected E2E (canary)
flutter test -d windows integration_test/tests/protected/jursky_park_e2e_test.dart

# All focused workflows
flutter test -d windows integration_test/tests/workflows/

# All scenarios
flutter test -d windows integration_test/tests/scenarios/

# Specific test
flutter test -d windows integration_test/tests/workflows/participant_edit_test.dart

# Run with logging
flutter test -d windows integration_test/tests/workflows/participant_edit_test.dart -v
```

---

## FAQ

**Q: Why not use in-memory DB for all integration tests?**  
A: In-memory doesn't catch real filesystem issues (directory creation, file permissions, path handling). We want tests close to reality.

**Q: Can I put UI-only tests in integration tests?**  
A: No — use `test/widgets/` instead. Integration tests should verify workflows, not render logic.

**Q: Should I seed complex data (like JurskyPark) for every focused test?**  
A: No — use `TestDataBuilder` for minimal setup. Complex seeding is only for E2E tests.

**Q: Can I modify `jursky_park_e2e_test.dart`?**  
A: Yes, you can add new test groups or extend it. But don't refactor the core structure.

**Q: Why separate "workflows" from "scenarios"?**  
A: Workflows = fast + DB-seeded (for debugging one action). Scenarios = slower + UI-created (for realistic full flows).

---

## Related Documentation

- [Scenario-Based Calling Schema](../../stabilization_and_cleanup_plan.md#1-the-scenario-based-calling-schema-separation-of-concerns)
- [Robot/Page Object Pattern](infrastructure/robots/)
- [Test Setup Lifecycle](../../stabilization_and_cleanup_plan.md#4-setup--teardown-lifecycle-state-isolation--resource-protection)
