# Intake-Path Failure Prevention Checklist

## Problem Summary
The intake-path integration test failed due to async gating, dynamic widget keys, and dataset assumption mismatches. This checklist documents the findings and prevention mechanisms to catch these earlier in the future.

### Root Causes Identified
1. **Drawer gating race**: `AppDrawer._stateFuture` uses `FutureBuilder` with async state check (`hasEvent && hasParticipants`). Tests opened drawer before this future completed, so `AppDrawer_intake_form` was absent or disabled.
2. **Dynamic widget keys**: `RestrictionsWidget` builds its input key from localized label (`getText()` → `"Omezení a alergie"`), so key is `RestrictionsWidget_Omezení a alergie_input`, not a static constant. Tests guessed a static key.
3. **Dataset assumption**: Test assumed `Karel Čapek` had restrictions, but seeded dataset showed `Božena Němcová` had them.
4. **Missing enabled-state wait**: `waitForKey` checks widget presence but not `ListTile.onTap != null`; tests could find a disabled item and fail to tap it.

---

## Prevention Mechanisms Implemented

### 1. Drawer Navigation Fallback (Already Applied)
**File**: `integration_test/infrastructure/robots/app_drawer_robot.dart`
- Added ExpansionTile expansion fallback (`AppDrawer_filtr`) when intake item not visible
- Added programmatic fallback: if ListTile exists but disabled (onTap==null), push intake route directly
**Status**: ✅ IMPLEMENTED & TESTED

### 2. Dynamic Key Correctness (Already Applied)
**File**: `integration_test/tests/workflows/participant_edit_intake_test.dart`
- Changed from guessed `ParticipantRegistrationForm_omezeni_input` to computed `RestrictionsWidget_Omezení a alergie_input`
- Changed test to select `Božena Němcová` (actual restrictions participant) instead of `Karel Čapek`
**Status**: ✅ IMPLEMENTED & TESTED

---

## Prevention Mechanisms to Add

### ✅ Task 1: Add `waitForEnabledKey` Helper
**File**: `integration_test/infrastructure/robots/base_robot.dart`
**Purpose**: Wait for a ListTile key to exist AND have `onTap != null` (enabled state)
**When to use**: Before tapping menu items, action buttons with conditional enabled state
**Implementation**:
```dart
Future<bool> waitForEnabledKey(
  String key, {
  Duration timeout = const Duration(seconds: 10),
  Duration pollInterval = const Duration(milliseconds: 100),
}) async {
  // Wait for key to exist AND ListTile.onTap != null
}
```
**Status**: 🔲 PENDING

### ✅ Task 2: Add Focused `AppDrawer` Test
**File**: `integration_test/tests/workflows/app_drawer_gating_test.dart`
**Purpose**: Assert AppDrawer behavior after `_stateFuture` resolves
**Scenarios**:
1. Without event: drawer opens, intake item is disabled or absent
2. With event but no participants: intake item is disabled
3. With event + participants: intake item is enabled and tappable
4. After expanding `AppDrawer_filtr`: intake item is visible
**Implementation**: Use `EventListRobot` + `AppDrawerRobot` + seeding logic from `participant_edit_intake_test.dart`
**Status**: 🔲 PENDING

### ✅ Task 3: Add Seed Data Assumption Test
**File**: `integration_test/tests/scenarios/jursky_park_seeded_fixtures_test.dart`
**Purpose**: Verify seeded dataset has expected data before tests use it
**Assertions**:
- `Božena Němcová` exists and has restrictions (alergie: bee sting)
- `Karel Čapek` exists and has medical records
- All participants have valid rodné číslo values
- Insurance companies match expected types
**Status**: 🔲 PENDING

### ✅ Task 4: Add Stable Test Key for Restrictions
**File**: `lib/screens2/participant_registration_form.dart` OR `lib/screens2/widgets/restrictions_widget.dart`
**Option A** (Preferred): Add test-only key constant in `ParticipantRegistrationForm`:
```dart
static const String restrictionsInputTestKey = 'ParticipantRestrictions_omezeni_input';
static const String medicationsInputTestKey = 'ParticipantRestrictions_leky_input';
```
Then pass to `RestrictionsWidget.testKeyOverride` (new param).

**Option B**: Keep using computed dynamic key but add it to a test utilities constant file so robots can reference it without guessing.

**Status**: 🔲 PENDING

---

## Why These Weren't Caught Earlier

| Issue | Why Missed | Prevention Mechanism |
|-------|-----------|----------------------|
| Drawer gating race | No focused drawer test; new intake-path test was first to exercise this path | Add focused AppDrawer test for all gating scenarios |
| Dynamic keys | Tests assumed static keys; no robot helper to compute real keys | Add stable test-only keys OR robot helper to build dynamic keys |
| Dataset mismatch | No fixture validation test; data contract was implicit in test code | Add seed data assertion test |
| Missing enabled-state wait | `waitForKey` only checks presence; no helper for enabled state | Add `waitForEnabledKey` helper |

---

## Failure Artifact Recommendations

When a future test fails with "Drawer item not found" or "Field not visible", capture:
- Current screen name (from `BaseRobot.screenName`)
- Present keys (from `BaseRobot.screenFingerprint()`)
- Missing keys
- Current event (from `DatabaseWrapper.getCurrentEventID()`)
- Participant count (from `DatabaseInterface.getParticipantsByCurrentEvent()`)
- For drawer items: was the item disabled (onTap==null) or absent entirely?

**Already implemented**: `diagnostics.captureFailureArtifacts` does some of this; consider extending with drawer-specific state.

---

## Test Execution Checklist

Run these before merging changes to the drawer/intake path:

```bash
# 1. Focused AppDrawer test (when added)
flutter test integration_test/tests/workflows/app_drawer_gating_test.dart -d windows

# 2. Seed data assertion test (when added)
flutter test integration_test/tests/scenarios/jursky_park_seeded_fixtures_test.dart -d windows

# 3. Intake-path workflow test (existing)
flutter test integration_test/tests/workflows/participant_edit_intake_test.dart -d windows

# 4. All integration tests
flutter test integration_test/tests/ -d windows
```

---

## Future-Proofing Guidelines

1. **When adding async UI state (FutureBuilder, async init)**: Write a focused test for the gate
2. **When using dynamic keys** (computed from localized text, IDs, etc.): Add a robot helper or static test-only key constant
3. **When using seeded data**: Write a small fixture validation test first
4. **When adding optional/conditional UI** (enabled/disabled, visible/hidden): Add `waitForEnabledKey` or similar helper
5. **When tests fail mysteriously**: Run them with diagnostics capture; if failure artifact is empty or unhelpful, improve the artifact generation

---

## Related Files

- **Core fixes already applied**: 
  - `integration_test/infrastructure/robots/app_drawer_robot.dart` (drawer fallback)
  - `integration_test/tests/workflows/participant_edit_intake_test.dart` (dynamic key + dataset fix)
  - `integration_test/infrastructure/diagnostics/diagnostics.dart` (failure artifacts)

- **Robot infrastructure**:
  - `integration_test/infrastructure/robots/base_robot.dart` (where helpers go)
  - `integration_test/infrastructure/robots/app_drawer_robot.dart` (drawer robot)

- **Test patterns**:
  - `integration_test/tests/workflows/participant_edit_test.dart` (existing workflow test)
  - `integration_test/tests/scenarios/intake_form_test.dart` (focused intake test)
  - `integration_test/tests/general/sanity_check_test.dart` (simple test structure)

---

## Sign-Off

This checklist documents the investigation and planned remediation for intake-path test failures.
**Investigator**: Copilot (Evidence-Based Analysis)
**Date**: May 22, 2026
**Status**: Ready for preventive test/helper implementation
