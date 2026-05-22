---
# FINAL CODE ANALYSIS: Participant Edit Test Coverage Scope

## Summary of Findings

**Based on codebase inspection:**

### 1. Delete Operations: NOT AVAILABLE
- ❌ RestrictionsWidget ListTile has NO trailing delete button
- ❌ No removeItem/delete methods in MemoryOmezeniLogic or MemoryLekLogic
- ❌ Medications/restrictions are ADD-ONLY, cannot be removed via UI
- ✅ User was correct: "most deletes won't be available from ui"

### 2. All Text Fields: FULLY EDITABLE
- ✅ All TextFormFields lack `readOnly: true` or `enabled: false`
- ✅ jmeno, prijmeni - editable (not read-only after creation)
- ✅ pohlavi - editable
- ✅ cisloPojisteni (rodne cislo) - editable
- ✅ datumNarozeni - editable  
- ✅ emailRodice - editable (CURRENTLY UNTESTED)
- ✅ jmenoRodice - editable (CURRENTLY UNTESTED)

### 3. Database Schema
All fields map to **Participants table** with no special handling:
- participants.firstName → jmeno
- participants.lastName → prijmeni
- participants.parentName → jmenoRodice (nullable)
- participants.parentEmail → emailRodice (nullable)
- participants.gender → pohlavi (nullable)
- participants.birthNumber → cisloPojisteni (nullable)
- participants.birthDate → datumNarozeni (nullable)
- participants.note → poznamka (nullable)
- participants.parentPhoneNumber → telefonRodice (nullable)
- participants.address → adresa (nullable)

---

## REALISTIC TEST SCOPE

Given what's actually implemented, here's what should be tested:

### ✅ TESTABLE (What Actually Exists)

**Single-field edits (already covered by participant_edit_test.dart):**
- [x] Address (Test A)
- [x] Phone (Test B)
- [x] Note (Test C)
- [x] Checkboxes: bezinfekcnost + zpusibilost (Test D)
- [x] Insurance FK (Test G)
- [x] Add medication (Test E)
- [x] Add restriction (Test F)
- [x] Add allergy (Test F2)

**Single-field edits (MISSING - easy wins):**
- [ ] Edit parent email
- [ ] Edit parent name
- [ ] Edit birthdate
- [ ] Edit gender
- [ ] Edit national ID (rodne cislo)

**Multi-field updates (MISSING - comprehensive):**
- [ ] Update 5+ fields simultaneously (email, name, phone, address, note) → verify all persisted
- [ ] Edit all 4 parent contact fields (jmenoRodice, emailRodice, telefonRodice, adresa) → verify all saved

---

### ❌ NOT TESTABLE (Doesn't Exist in UI)

- Delete/remove medications ← UI has no delete button
- Delete/remove restrictions ← UI has no delete button
- Edit existing medications ← only ADD supported
- Edit existing restrictions ← only ADD supported
- Cancel form → doesn't test for this scenario
- Validation errors → form submits regardless

---

## RECOMMENDED TEST PLAN

### Priority 1: Missing Field Coverage (Easy Implementation)
```
Test H: Edit parent email
  - Enter emailRodice → save → verify DB

Test I: Edit parent name  
  - Enter jmenoRodice → save → verify DB

Test J: Edit birthdate
  - Enter datumNarozeni via CustomDatePicker → save → verify DB

Test K: Edit gender
  - Enter pohlavi → save → verify DB
```

### Priority 2: Comprehensive Multi-Field Update (Realistic Workflow)
```
Test L: Update all contact fields simultaneously
  - Modify: adresa, jmenoRodice, emailRodice, telefonRodice, poznamka
  - Save → verify ALL 5 fields persisted to DB
  - Ensures no field overwrite issues during batch saves
```

### Priority 3: Verify No Overfitting (Optional)
```
Test M: Reset to initial values after edit
  - Edit address → save → edit back to original → verify
  - Ensures edit isn't accidentally overwriting with cached values
```

---

## Total Test Count

**Current:** 8 tests (A-G)  
**With additions:** 12 tests (A-M)  
**Scope:** Comprehensive field coverage for ALL editable fields + multi-field scenario

**NOT IN SCOPE:**
- Delete operations (don't exist in UI)
- Edit operations on related items (not possible - add-only)
- Medical records/zaznam saves (different screen, out of scope)
- Validation error handling (form doesn't validate before save)

---
