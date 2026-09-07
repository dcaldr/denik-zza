# List of technical tasks to be done (in no particular order)
It is just to remember what needs to be done before using GH isssues.

## Critical Bugs

- [ ] **BUG-WEB-1**: CSV Import completely broken on web platform (CRITICAL)
  - **Discovered**: 2025-10-25 during ORG-1 investigation
  - **Impact**: Feature non-functional on web - UnsupportedError thrown immediately
  - **Root Cause**: Web file picker provides bytes, but InputParser requires file paths + temp files use dart:io (unavailable on web)
  - **Files**: 
    - `lib/screens2/csv_review_variants/import_screen.dart:270` (creates bytes payload)
    - `lib/services/csv_import_service.dart:140` (blocks bytes with UnsupportedError)
    - `lib/input/file_manager.dart:565` (uses dart:io File operations)
  - **Estimated Fix**: 4-8 hours (architectural change)
  - **Recommended Solution**: Refactor InputParser to accept bytes directly for in-memory parsing on web
  - **Details**: See `docs/reports/csv_flow_review.md` BUG-WEB-1 section

## Technical Debt

- [ ] Add facade class for Logging instead of random spawning of loggers
-  [ ] docs: create mermaid maps to visualize callgraph and logic to some harder ops
-  [ ] simplify DB operations 
    - [ ] ref: MemoryAction -> MemoryEvent (and all subsequent naming)
    - [ ] revisit database_interface and standardize naming + outputs
      -  [ ] reflect changes in app
  -  [ ] reorder methods (also in drift_database_connector)
- [D] **ARCH-1 (Option A)**: collapse Memory*/Drift dual representation — KEEP MemoryOsoba
  - Decided during architecture review 2026-09-07: do NOT delete `Memory*` as the domain type.
  - Scope: remove the *duplicate copy* of data (mirror Drift rows + the ~220 LOC `_toMemory*`/`_to*Companion` mapping in `drift_database_connector.dart`), not the class itself.
  - Constraint: `MemoryOsoba` stays the port-facing domain contract; `DatabaseInterface` stays the seam so a future DB-provider swap remains possible.
  - Note: `MemoryOsoba` is imported by 48 lib/ files — the de-facto domain model.
  - **Verdict (2026-09-07)**: NOT WORTH PURSUING NOW. Of the 10 convertor methods (~220 LOC), only ~60 LOC is purely mechanical field mapping (`_toZzaActionsCompanion`, `_toMemoryAction`, `_toRestrictionCompanion`, `_toMemoryOmezeni`, `_toRecordsCompanion`). The rest carries real business logic that can't be auto-generated: `_toMemoryOsoba` does async insurance FK→name resolution, `_toMedicationCompanion`/`_toMemoryLek` encode/decode `ENCODED_LEK_META`, `_toMemoryZaznam` concatenates description+treatment. Code-gen for 60 LOC of stable mapping adds more complexity than it removes. Revisit only if swapping DB provider.
- [ ] make backup branch, than kill dead code/classes/files etc.