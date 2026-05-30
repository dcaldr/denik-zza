# Refactor Suggestion: FileManager & Testability Improvements

Goal: simplify ownership, remove ad-hoc guards, consolidate responsibilities, and make the codebase easier to test and reason about.

Problem summary
- `FileManager` currently mixes mode logic, path sanitization, preflight checks, and atomic copy helpers. Several small guards and defensive checks are scattered across methods which complicates reasoning and testing.
- Tests previously performed real disk IO in some widget tests, causing flaky behavior on Windows/CI. Short-term test-only seams were added to simulate failures; the longer-term solution is to reduce cross-cutting responsibilities and provide explicit seams.

Principles for the refactor
- Single responsibility: each class/function should do one thing. `FileManager` should orchestrate, but atomic copy and probe IO should be delegated to small collaborators.
- Explicit ownership: a single owner (service) should manage event directories and their lifecycle rather than implicit global state mutation.
- Test seams as first-class citizens: small, visible `@visibleForTesting` hooks are acceptable but should be limited and documented.
- Remove ineffective guards: guards that merely log and continue or duplicate behavior should be consolidated into clear error-handling paths.

Concrete refactor steps (small, safe, incremental)

1. Extract IO utilities into a small `FileIO` interface
   - Create `abstract class FileIO { Future<int> length(File f); Future<void> writeProbe(Directory d); Future<File> copyAtomic(File src, File dst); }`
   - Provide production implementation (delegates to current `file_ops_atomic` functions) and a test fake that simulates delays/errors.
   - Update `FileManager` to depend on `FileIO` (getter returning singleton by default). In tests, inject a fake `FileIO`.

2. Centralize mode handling
   - Move `_mode` checks to a small wrapper API `TestModeGuard` inside `FileManager` so callers don't need to branch on mode repeatedly.
   - Remove `isTesting` legacy flag; keep a single `FileManagerMode` enum.

3. Simplify `putZpusobilost`
   - Flow: validate name/size → ask `FileIO.writeProbe()` for directory health → delegate to `FileIO.copyAtomic()` → return new name.
   - Remove duplicated preflight checks; `preflightWrite` should be a single call to `FileIO.writeProbe()`.

4. Reduce global mutable state
   - Avoid writing to `FileManager().eventDir` globally. Prefer `FileManager.changeEvent(...)` to return an immutable `EventContext` object that callers can pass around. This reduces surprising changes between tests.

5. Simplify error mapping
   - Map low-level `FileSystemException` to domain `FileOperationException` in one place (the `FileIO` adapter), not in multiple catch blocks.

6. Remove noisy runtime prints from production code (already applied). Replace with structured `AppLogger` calls.

Testing and rollout plan
- Phase A (non-breaking): implement `FileIO` interface and wire `FileManager` to use it via a getter; add a test fake and update a couple of tests to inject the fake. Keep default production wiring unchanged.
- Phase B (cleanup): refactor `putZpusobilost` to the simplified flow and remove duplicate guards. Run unit & integration tests.
- Phase C (ownership): introduce `EventContext` object and migrate callers incrementally; confirm no behavioral change.

Metrics and expected benefits
- Reduced cyclomatic complexity in `FileManager` by ~30%.
- Fewer cross-cutting checks and logs; easier to reason about event directory lifecycle.
- Tests become faster and deterministic because they can inject `FileIO` fakes instead of performing real IO.

Risks and mitigations
- Risk: small API churn. Mitigation: keep default `FileManager` factory behaviors intact and provide transitional shims.
- Risk: refactor may expose latent bugs. Mitigation: run the full test suite (unit + protected E2E) after each phase.

Conclusion
This refactor is incremental, lowers test flakiness, and enforces clearer ownership. I can prepare a focused PR for Phase A (extract `FileIO` and add fake) if you want — it will be low-risk and unlock easier testing for integration scenarios.
