# Intake Workflow Integration Test — Verified Plan

## VERIFIED FACTS (from code inspection)

### AppDrawer Structure
- **File**: `lib/screens2/widgets/app_drawer.dart`
- **Widget**: `Drawer` with `FutureBuilder` over `_checkState()`
- **State check**: Calls `getCurrentAction()` (hasEvent) + `getParticipantsByCurrentEvent()` (hasParticipants)
- **Intake item key**: `AppDrawer_intake_form` (ListTile)
- **Intake enabled when**: `hasEvent == true && hasParticipants == true`
- **Navigation**: `Navigator.push(MaterialPageRoute(builder: (context) => const NewIntakeFormImproved()))`
- **Container**: Under `ExpansionTile` with key `AppDrawer_filtr` (collapsible "ZDRAVOTNICKÝ FILTR" section)

### EventDetail Screen  
- **File**: `lib/screens2/event_detail.dart`
- **Scaffold type**: May or may not expose AppBar menu button (needs verification)
- **Back button**: Likely present via AppBar leading (Material convention)

### IntakeForm Screen
- **File**: `lib/screens2/intake_form_improved.dart`
- **Widget**: `NewIntakeFormImproved` (StatefulWidget)
- **Title key**: `IntakeForm_title_text` (AppBar title: 'Příjímací formulář')
- **Person search key**: `IntakeForm_personSearch_input`
- **Save button key**: `IntakeForm_saveAndArrived_button` or `IntakeBottomRow_save_button`

### Test Data
- **Seeded participant**: Karel Čapek (index 0 in JurskyParkParticipants)
- **Insurance mapping**: Pojistovna names have short → full name mappings
- **Note field key**: `ParticipantRegistrationForm_poznamka_input`
- **Restrictions field key**: `ParticipantRegistrationForm_omezeni_input`

### Database Verification
- **Helper class**: `DbVerificationHelpers` in `integration_test/infrastructure/helpers/`
- **Verify note method**: `verifyNote(jmeno, prijmeni, expectedNote)` — checks if note persisted

---

## CURRENT ROBOT STATE

### AppDrawerRobot (NEW)
- `open()` — tries menu icon → tooltip → AppBar leading button (with tapIgnoreHitTest)
- `tapItem(key)` — waits 8s for key, fallback to text "Příjímací formulář", ensureVisible, tap
- `verifyOpen()` — verifies drawer visible via screen contract
- `openAndTap(key)` — convenience method

### EventDetailRobot (MODIFIED)
- `tapIntakeFormFromDrawer()` — **CURRENT LOGIC**:
  1. Verify EventDetail page shown
  2. Try: `AppDrawerRobot.openAndTap('AppDrawer_intake_form')`
  3. On failure: loop 3x attempting to navigate back to EventList (check back button exists)
  4. Verify EventList page shown
  5. Try drawer open again
  6. Fallback: programmatic push (NOT YET IMPLEMENTED)

### IntakeRobot (MODIFIED)
- Added `screenCheckpoints` (title + search + save button)
- Changed `verifyPageShown()` to use `verifyScreenContract()`

---

## KNOWN ISSUES & EVIDENCE

### Issue 1: Drawer Item Not Found
- **Symptom**: "Drawer item 'AppDrawer_intake_form' not found" after 8s wait
- **Root cause candidates**:
  - FutureBuilder not yet resolved (hasParticipants check still pending)
  - ExpansionTile `ZDRAVOTNICKÝ FILTR` not expanded (collapsible)
  - Drawer rendered but tile not hittable due to Sliver/overlay
- **Evidence needed**: Run diagnostics capture to inspect actual widget tree

### Issue 2: Hit-Test Warnings
- **Symptom**: "tap() derived an Offset that would not hit test on widget"
- **Root cause**: Menu icon at (28, 28) obscured by SliverList/Viewport overlay
- **Mitigation**: Use `tapIgnoreHitTest(warnIfMissed: false)`

### Issue 3: Navigation State Unknown
- **Symptom**: After selecting event, unclear if EventDetail or EventList scaffold has drawer
- **Evidence needed**: Screenshot/widget tree to confirm which scaffold is active

---

## NEXT STEPS (IF CONTINUING)

### Option A: Deterministic Route Push (Safest)
- Implement `AppNavigatorRobot.openByWidget(WidgetBuilder)` that:
  - Uses `tester.state<NavigatorState>()` to directly push NewIntakeFormImproved()
  - Bypasses all UI affordances (drawer, buttons, etc.)
  - Remains an integration test (tests form logic, not drawer UI)
- Update `EventDetailRobot.tapIntakeFormFromDrawer()` to fallback to this after 3 drawer retry fails
- **Pro**: Deterministic, no more hit-test fragility
- **Con**: Doesn't test actual drawer affordance (but separate drawer test can cover that)

### Option B: Drawer-Specific Focused Test (Separate Concern)
- Create `integration_test/tests/workflows/app_drawer_intake_test.dart`
- Navigate to Dashboard, create event + register participant, wait for DB state
- Explicitly wait for drawer item enabled (poll DB until participants exist)
- Test drawer open + tap directly
- **Pro**: Validates drawer behavior independently
- **Con**: Requires separate test, adds coverage but doesn't fix current intake test

### Option C: Hybrid (Recommended)
- Do **Option A** (deterministic fallback in EventDetailRobot)
- Do **Option B** (drawer-specific test)
- Current intake test uses **Option A**, drawer test uses **Option B**

---

## EVIDENCE COLLECTION CHECKLIST

Before proposing ANY UI interaction path:
- [ ] Read actual widget code for that screen
- [ ] Verify key names match code (grep for exact string)
- [ ] Check state dependencies (FutureBuilder? Controller state? DB queries?)
- [ ] Document enabled/disabled conditions
- [ ] If navigation involved: trace the route (Navigator.push/pop calls)

Before continuing after a test failure:
- [ ] Read the error message fully
- [ ] Check if diagnostics were captured (look for `/diagnostics/failure_*`)
- [ ] Read widget tree dump if available
- [ ] Query actual DB state via test helper if available
- [ ] Only then propose next step

---

## HALLUCINATION PREVENTION RULES

1. **Never assume UI structure without reading the file**
   - If I say "tap the back button", I must cite where that button is defined
   - If unsure, read the widget code first

2. **Always verify state before acting**
   - Before opening drawer: verify drawer is rendered + item enabled
   - Before tapping item: wait for FutureBuilder to resolve
   - Before navigating: check current route/scaffold

3. **When stuck for 2+ attempts, stop and gather evidence**
   - Don't guess next step
   - Read diagnostics artifacts (screenshot, widget tree, mode summary)
   - Query DB state via helper
   - Read error messages in full

4. **Document assumptions, flag them as uncertain**
   - "I assume X exists" → READ THE CODE or mark as UNVERIFIED
   - "The drawer should have Y" → grep the codebase for Y or admit I don't know

5. **Fallback hierarchy (use deterministic first)**
   - Deterministic: Programmatic push/state manipulation
   - Heuristic: UI automation (drawer, buttons, text)
   - Hallucination: "It should work because..." without evidence

