---
# Participant Save Mechanisms - Coverage Analysis

## Executive Summary

Current test coverage (`participant_edit_test.dart` - 8 tests) is **shallow** — it tests primarily field-level saves but misses:
1. **Optional contact fields** (email, parent name) - NOT tested
2. **Date/ID fields** (birthdate, national ID, gender) - unclear if read-only or untested
3. **Modify operations** - can only ADD medications/restrictions, cannot EDIT or DELETE
4. **Multi-field updates** - tests isolate single changes, never update >1 field per test
5. **Cancellation/revert** - form cancellation behavior not tested
6. **Invalid input handling** - no validation error testing
7. **Zaznam (medical records)** - completely different screen (NewRecordPage), untested from edit path

## Detailed Field Coverage Matrix

| Field | Data Type | Table | Edit Test | Edit Robot Method | Gaps |
|-------|-----------|-------|-----------|-------------------|------|
| jmeno | string | participants | ? | enterJmeno() | Check if read-only post-creation |
| prijmeni | string | participants | ? | enterPrijmeni() | Check if read-only post-creation |
| rodneCislo | string | participants | ? | enterCisloPojisteni() | Format validation? Read-only? |
| datumNarozeni | date | participants | ? | enterDatumNarozeni() | Date picker interaction not tested |
| pohlavi | int | participants | ? | enterPohlavi() | Validation? Read-only? |
| adresa | string | participants | ✓ (Test A) | enterAdresa() | Coverage OK |
| telefonRodice | string | participants | ✓ (Test B) | enterTelefonRodice() | Coverage OK |
| emailRodice | string | participants | **✗** | enterEmailRodice() | **MISSING** |
| jmenoRodice | string | participants | **✗** | enterJmenoRodice() | **MISSING** |
| zdravotniPojistovna | string→FK | pojistovny | ✓ (Test G) | enterZdravotniPojistovna() | FK validation? |
| poznamka | string | participants | ✓ (Test C) | enterPoznamka() | Coverage OK |
| bezinfekcnost | bool | participants | ✓ (Test D) | setBezinfekcnost() | Coverage OK |
| zpusobilost | bool | participants | ✓ (Test D) | setZpusobilost() | Coverage OK |
| **leky** | list | leky (FK) | ✓ ADD (Test E) | addMedication() | **✗ No EDIT/DELETE** |
| **omezeni** | list | omezeni (FK) | ✓ ADD (Test F/F2) | addRestriction() | **✗ No EDIT/DELETE** |
| zaznamy | list | zaznam (FK) | **✗** | — | **MISSING** (diff screen) |

## What participant_edit_test.dart Actually Tests

✓ **Verified Coverage (8 tests total):**

- **Test A:** Edit address (1 field change) → participants table
- **Test B:** Edit parent phone (1 field change) → participants table  
- **Test C:** Add note (1 field change) → participants table
- **Test D:** Toggle bezinfekcnost + zpusobilost (2 checkboxes) → participants table
- **Test E:** Add 1 medication → leky table (FK)
- **Test F:** Add 1 restriction (typ=1) → omezeni table (FK)
- **Test F2:** Add 1 allergy (typ=2) → omezeni table (FK)
- **Test G:** Change insurance company (FK) → pojistovny table

**Pattern: SHALLOW** — Each test modifies ≤2 fields (mostly 1), no accumulated changes, can only ADD (not EDIT/DELETE).

## Missing Test Scenarios (Priority Order)

### P0 - Core Missing Coverage
1. **Edit parent email** - field exists but untested
2. **Edit parent name** - field exists but untested
3. **Multiple field updates** - add test that modifies N>1 fields at once, verifies all saved
4. **Delete medication** - RestrictionsWidget supports delete? (UI pattern TBD)
5. **Delete restriction/allergy** - RestrictionsWidget supports delete? (UI pattern TBD)

### P1 - Validation & Edge Cases
6. **Invalid insurance name** - test validation error handling
7. **Empty required fields** - test form validation blocks save
8. **Very long text fields** - boundary testing for adresa, poznamka
9. **Special characters** - test handling of Czech diacritics in all text fields
10. **Cancel/revert** - test that pressing Cancel discards unsaved changes

### P2 - Uncommon Paths
11. **Medical records (zaznam)** - add test from NewRecordPage (separate robot needed)
12. **Birthdate picker** - test CustomDatePicker widget interaction
13. **Gender/pohlavi** - verify format handling (M/Ž vs muž/žena)

## Investigation Checklist

- [ ] Read Test D from `participant_edit_test.dart` line ~192 — what does it test?
- [ ] Read Test G from `participant_edit_test.dart` line ~358 — what does it test?
- [ ] Check `RestrictionsWidget` code: does it support delete button?
- [ ] Check `ParticipantEditPage` code: are jmeno/prijmeni/pohlavi editable or read-only?
- [ ] Check `CustomDatePicker` widget: what's the test interaction pattern?
- [ ] Check if `NewRecordPage` is tested separately for zaznam saves

## Recommended Next Steps

1. **Fix broken test file** - delete `participant_data_save_mechanisms_test.dart` (too shallow, too broken)
2. **Investigate Tests D & G** - understand what they already cover
3. **Add missing field tests** - focus on emailRodice, jmenoRodice (easy wins)
4. **Design delete/edit tests** - depends on RestrictionsWidget UI pattern
5. **Multi-field update test** - create 1 comprehensive test that updates 5+ fields at once, verifies all persisted
6. **Create focused validation tests** - separate test group for form validation (invalid input)

---
