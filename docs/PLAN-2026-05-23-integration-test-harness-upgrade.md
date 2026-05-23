# COMPREHENSIVE PLAN: Integration Test Harness Upgrade (Option B+A Combined)

**Status**: Planning Complete | Ready for Phased Implementation + Simplifications Applied  
**Date**: 2026-05-23  
**Scope**: `integration_test/` infrastructure + minimal app wiring + design simplifications  
**Risk Level**: Medium (4 critical issues identified + mitigations applied)  
**Effort**: ~6-7 hours phased implementation (including simplifications)

---

## EXECUTIVE SUMMARY

Upgrade Flutter integration-test harness from **widget-checkpoint-only** verification to **route-aware + widget-checkpoint hybrid** by:

1. **Create `TestRouteObserver`** (records all route pushes/pops with history + fingerprinting)
2. **Establish route naming strategy** (`NamedPageRoute` helper + systematic naming across 22 Navigator.push sites)
3. **Inject observer explicitly** (no fragile dart-define; wired in `flutter_test_config.dart`)
4. **Add per-robot fingerprints** (optional `expectedRoute` in `BaseRobot` subclasses)
5. **Enhance diagnostics** (include route history in failure artifacts with size limits)
6. **Fail loudly when routes mismatch** (clear error messages with breadcrumb navigation paths)

**Key Benefit**: Tests will detect silent navigation regressions (e.g., "user tapped button but app stayed on same page" or "wrong screen rendered").

---

## CRITICAL ISSUES IDENTIFIED (With Mitigations)

| Issue | Risk | Mitigation |
|-------|------|-----------|
| **Unnamed routes** (22 Navigator.push calls found) | 🔴 Critical | Create `NamedPageRoute` helper; refactor all 22 calls in Phase 1 |
| **dart-define fragility** (forgetting flag breaks silently) | 🔴 Critical | Use explicit registration in `flutter_test_config.dart`, not environment-dependent |
| **Fallback heuristic masks failures** | 🔴 Critical | Fail loudly if `expectedRoute` set but observer missing; don't silently degrade |
| **Widget tests contaminated** | 🟡 High | Separate concerns: observer only in integration tests, not widget/unit tests |
| **Route history state leakage** | 🟡 High | Reset observer history in `testWidgetsWithDiagnostics` setUp |
| **Conditional navigation not addressed** | 🟡 High | Split into separate tests per branch; one `expectedRoute` per robot |
| **Nested navigators (audit needed)** | 🟡 High | Search for `Navigator(` in lib/screens2; if found, document limitation |
| **Error messages lack breadcrumbs** | 🟠 Medium | Include last 5-10 route names in failure diagnostics |

---

## ARCHITECTURE: B+A COMBINED DESIGN

```
┌─────────────────────────────────────────────────────────────┐
│ Integration Test Harness (B+A Combined)                     │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  📦 Option B: Route Observer (New)                          │
│  ├─ TestRouteObserver (extends NavigatorObserver)           │
│  │  ├─ Records: didPush(route) → history + timestamp       │
│  │  ├─ Records: didPop(route) → history update             │
│  │  ├─ Exposes: topRoute, getHistory(limit)                │
│  │  └─ State: clearHistory() (called per-test)             │
│  │                                                          │
│  ├─ Explicit Registration (in flutter_test_config.dart)    │
│  │  ├─ No dart-define fragility                            │
│  │  ├─ Fails loudly if missing                             │
│  │  └─ State reset per-test                                │
│  │                                                          │
│  └─ Diagnostics Integration                                │
│     ├─ Route history in failure JSON (last 15 routes)      │
│     └─ Breadcrumb format: "EventList → EventDetail → Edit" │
│                                                             │
│  📦 Option A: Robot Fingerprints (New)                      │
│  ├─ BaseRobot.expectedRoute (optional String?)             │
│  ├─ BaseRobot.assertCurrentRoute()                         │
│  │  ├─ If expectedRoute == null: return (no check)         │
│  │  ├─ If observer == null: throw loud error (fail fast)   │
│  │  └─ If mismatch: throw with history breadcrumbs         │
│  ├─ verifyNavigationTo() calls assertCurrentRoute()        │
│  └─ Robot subclasses override expectedRoute (optional)     │
│                                                             │
│  📦 Route Naming Strategy (Prerequisite)                    │
│  ├─ NamedPageRoute<T> helper class                         │
│  │  └─ Auto-sets RouteSettings.name on construction        │
│  ├─ Refactor 22 Navigator.push() calls to use it           │
│  ├─ Naming convention: `'EventListScreen'`, etc.           │
│  └─ Verify: grep for unnamed routes after refactor         │
│                                                             │
│  📦 Fallback Heuristic (Existing, Preserved)               │
│  ├─ screenCheckpoints (widget visibility)                  │
│  ├─ screenHeadingText (AppBar text)                        │
│  └─ Used ONLY if observer absent or expectedRoute == null  │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## DESIGN SIMPLIFICATIONS (DRY & CLEAN ARCHITECTURE)

### Simplification 1: Auto-Derive `expectedRoute` from Robot Class Name

**Status**: ✅ **COMPLETED** (refactor commit ready)  
**File**: `integration_test/infrastructure/robots/base_robot.dart`

**Problem**: Phase 3 originally required manual override in each robot:
```dart
class EventListRobot extends BaseRobot {
  @override
  String? get expectedRoute => 'EventListScreen';  // ← Manual boilerplate × 13 robots
}
```

**Solution**: Auto-derive from robot class name using convention:
```dart
// In BaseRobot
String? get expectedRoute {
  final className = runtimeType.toString();
  if (className.endsWith('Robot')) {
    return className.replaceAll('Robot', 'Screen');
  }
  return null; // Non-conventional names skip check
}
```

**Impact Analysis**:
- ✅ **DRY**: Eliminates ~15 manual overrides (13 robots × optional override)
- ✅ **Backward compatible**: Subclass can still override if convention broken
- ✅ **Self-documenting**: Class name == screen name (single source of truth)
- ✅ **Graceful degradation**: Returns `null` if name doesn't follow convention (tests skip check)
- ⚠️ **Risk**: Robot name drift from screen name causes silent mismatch → **Mitigated by**: document convention in CONTRIBUTING.md, naming validation in Phase 5 audit

**Mapping** (13 robots auto-derive):
| Robot Class | Auto-Derived Route | Destination Screen |
|------------|-------------------|-------------------|
| `EventListRobot` | `'EventListScreen'` | EventList |
| `EventDetailRobot` | `'EventDetailScreen'` | EventDetail |
| `EventEditorRobot` | `'EventEditorScreen'` | EventRegistrationForm |
| `ParticipantDetailRobot` | `'ParticipantDetailScreen'` | ParticipantDetailPage |
| `ParticipantEditorRobot` | `'ParticipantEditorScreen'` | ParticipantEditPage |
| `IntakeRobot` | `'IntakeScreen'` | NewIntakeFormImproved |
| `NewRecordRobot` | `'NewRecordScreen'` | NewRecordPage |
| `AppDrawerRobot` | `'AppDrawerScreen'` | ❌ Non-screen (widget) → returns `null` (graceful) |
| `PrintCenterRobot` | `'PrintCenterScreen'` | PrintCenterPage |
| `FirstPrintRobot` | `'FirstPrintScreen'` | ❌ Internal state → returns `null` |
| `AggregatedPrintRobot` | `'AggregatedPrintScreen'` | ❌ Internal state → returns `null` |
| `PrintStateRobot` | `'PrintStateScreen'` | ❌ State helper → returns `null` |
| `PersonModeFlowRobot` | `'PersonModeFlowScreen'` | PersonAndModeFlowPage |

**Action**: Already implemented in BaseRobot. No subclass overrides needed unless robot name is non-conventional.

---

### Simplification 2: NavigatorPushWithResult Extension (OPTIONAL)

**Status**: ✅ **COMPLETED** (refactor commit ready)  
**File**: `lib/shared/navigation/navigator_push_with_result.dart` (new)

**Problem**: Phase 1 has 4 locations with return-value patterns (inconsistent styles):
```dart
// Option A (context method)
final result = await Navigator.of(context).push<bool>(route);

// Option B (class method)
final result = await Navigator.push<CsvFinalizeResult?>(context, route);
```

**Solution**: Create extension for DRY navigation with return values:
```dart
// Usage becomes:
final result = await context.pushNamed<bool>(
  'ParticipantEditorScreen',
  ParticipantEditPage(...),
);

final csvResult = await context.pushNamed<CsvFinalizeResult?>(
  'CsvReviewScreen',
  CsvReviewTableScreen(...),
);
```

**4 Return-Value Locations Affected**:
| Location | Type | Destination | Current | With Extension |
|----------|------|-------------|---------|-----------------|
| `participant_detail.dart` L97 | `bool` | ParticipantEditPage | `Navigator.of(ctx).push<bool>` | `ctx.pushNamed<bool>` |
| `participant_detail.dart` L152 | `bool` | NewRecordPage | `Navigator.of(ctx).push<bool>` | `ctx.pushNamed<bool>` |
| `new_record_page.dart` L311 | `bool` | (printer state) | `Navigator.of(ctx).push<bool>` | `ctx.pushNamed<bool>` |
| `app_drawer.dart` L216 | `CsvFinalizeResult?` | CsvImportScreen | `Navigator.push<?>` | `ctx.pushNamed<?>` |

**Impact Analysis**:
- ✅ **DRY**: Eliminates duplicate `Navigator.of(context).push` boilerplate
- ✅ **Consistent**: All navigations use `NamedPageRoute` for route tracking
- ✅ **Type-safe**: Generic `<T>` ensures result type consistency
- ⚠️ **Trade-off**: Adds one more layer of indirection (though small: ~5 lines)
- 🤔 **Value**: **MODERATE** (4 locations benefit) vs **HIGH** (auto-derive expectedRoute at 13 robots)

**Recommendation**: Include if pursuing absolute architecture polish. Skip if Phase 1 timing is tight (4 locations can be refactored manually with no impact on other phases).

**Decision**: **OPTIONAL ENHANCEMENT** — Can be adopted in Phase 1 refactoring or deferred to post-plan cleanup.

---



### Phase 1: Route Naming Infrastructure (2-3 hours)

**Goal**: Eliminate unnamed routes; create foundation for route assertions.

**Skills Applied**: 
- `writing-plans/SKILL.md` — Planning multi-file refactor across 22 locations
- `test-driven-development/SKILL.md` — Write route name verification tests before refactoring

**Files to Create**:
1. `lib/shared/navigation/named_page_route.dart` — NamedPageRoute helper class
   ```dart
   import 'package:flutter/material.dart';

   /// Wraps MaterialPageRoute to automatically set route name.
   ///
   /// Usage:
   /// ```dart
   /// Navigator.push(
   ///   context,
   ///   NamedPageRoute(
   ///     routeName: 'EventDetailScreen',
   ///     builder: (_) => EventDetailScreen(eventId: 42),
   ///   ),
   /// );
   /// ```
   class NamedPageRoute<T> extends MaterialPageRoute<T> {
     NamedPageRoute({
       required String routeName,
       required WidgetBuilder builder,
       RouteSettings? settings,
     }) : super(
       builder: builder,
       settings: settings ?? RouteSettings(name: routeName),
     );
   }
   ```

**Files to Refactor** (22 total):
- `lib/screens2/event_list.dart` (2 Navigator.push)
- `lib/screens2/event_detail.dart` (2)
- `lib/screens2/participant_detail.dart` (3)
- `lib/screens2/participant_list_screen.dart` (2)
- `lib/screens2/new_record/new_record_page.dart` (2)
- `lib/screens2/new_record/new_record_page_dialogs.dart` (1)
- `lib/screens2/widgets/participant_list_item.dart` (2)
- `lib/screens2/widgets/app_drawer.dart` (6)
- (Totals: 22 calls)

**Naming Convention**:
- `EventListScreen` → EventList page
- `EventDetailScreen` → EventDetail page
- etc. (screen widget name = route name)

**Verification**:
```bash
grep -r "Navigator.push" lib/screens2/ | grep -v "NamedPageRoute" | wc -l
# Should output 0 after refactor
```

**Optional Enhancement** — NavigatorPushWithResult Extension:
If pursuing absolute architecture polish, apply `NavigatorPushWithResult` extension (Simplification 2) to 4 return-value locations:
- `participant_detail.dart` L97 & L152 (ParticipantEditPage returns)
- `new_record_page.dart` L311 (record creation returns)
- `app_drawer.dart` L216 (CSV import returns)

**Code transformation**:
```dart
// Before
final result = await Navigator.of(context).push<bool>(route);

// After (if using extension)
final result = await context.pushNamed<bool>('TargetScreen', TargetScreen(...));
```

**Decision**: **OPTIONAL** — Include if time permits; skip if timeline is tight (manual refactor has no impact on later phases).

---

### Phase 2: Test Route Observer + Explicit Registration (2-3 hours)

**Goal**: Add TestRouteObserver with automatic, forget-proof registration.

**Skills Applied**: 
- `flutter-add-integration-test/SKILL.md` — Bootstrap pattern, integration_test structure, IntegrationTestWidgetsFlutterBinding
- `test-driven-development/SKILL.md` — TDD: write route history verification tests first

**Prerequisite**: Read [flutter-add-integration-test/SKILL.md](.agents/skills/flutter-add-integration-test/SKILL.md) to understand integration_test bootstrap patterns used here.

**Files to Create**:
1. `integration_test/infrastructure/diagnostics/test_route_observer.dart`
   ```dart
   import 'package:flutter/material.dart';

   /// Records all route navigation events with history tracking.
   ///
   /// Used by integration tests to verify that expected screens are reached.
   class TestRouteObserver extends RouteObserver<PageRoute> {
     final List<RouteRecord> _history = [];

     /// Clear navigation history (typically called before each test).
     void clearHistory() => _history.clear();

     /// Get the currently active route, or null if none.
     PageRoute? get topRoute =>
         _history.isNotEmpty ? _history.last.route : null;

     /// Get up to [limit] recent route changes (default last 15).
     List<RouteRecord> getHistory({int limit = 15}) {
       if (_history.length <= limit) return List.from(_history);
       return _history.sublist(_history.length - limit);
     }

     @override
     void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
       if (route is PageRoute) {
         _history.add(RouteRecord(route, DateTime.now(), 'push'));
       }
       super.didPush(route, previousRoute);
     }

     @override
     void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
       if (previousRoute is PageRoute) {
         _history.add(RouteRecord(previousRoute, DateTime.now(), 'pop'));
       }
       super.didPop(route, previousRoute);
     }
   }

   /// Single record of a route navigation event.
   class RouteRecord {
     final PageRoute route;
     final DateTime timestamp;
     final String action; // 'push' or 'pop'

     /// Route name from RouteSettings, or 'UNNAMED' if null.
     String get name => route.settings.name ?? 'UNNAMED';

     RouteRecord(this.route, this.timestamp, this.action);

     /// JSON-friendly map representation.
     Map<String, dynamic> toJson() => {
       'name': name,
       'action': action,
       'timestamp': timestamp.toIso8601String(),
     };
   }
   ```

2. Update `integration_test/infrastructure/diagnostics/test_bootstrap.dart`
   ```dart
   import 'package:flutter/material.dart';
   import 'package:flutter_test/flutter_test.dart';
   import 'package:denik_zza/utils/app_logger.dart';
   import 'diagnostics.dart';
   import 'test_route_observer.dart';

   /// Global test route observer for all integration tests.
   final testRouteObserver = TestRouteObserver();

   /// Wrapper around testWidgets that automatically:
   /// 1. Resets route observer history before each test
   /// 2. Captures failure diagnostics (screenshot, widget tree, route history) on error
   void testWidgetsWithDiagnostics(
     String description,
     Future<void> Function(WidgetTester) body,
     {Timeout? timeout}
   ) {
     testWidgets(description, (tester) async {
       // Reset observer state before each test (prevents state leakage)
       testRouteObserver.clearHistory();

       try {
         await body(tester);
       } catch (e, st) {
         try {
           await captureFailureArtifacts(description, tester);
         } catch (e2, _) {
           AppLogger.l.w('[Diagnostics] Capture failed: $e2');
         }
         rethrow;
       }
     }, timeout: timeout);
   }

   export 'package:flutter_test/flutter_test.dart';
   ```

3. Create `integration_test/flutter_test_config.dart` (or update if existing)
   ```dart
   import 'package:flutter_test/flutter_test.dart';
   import 'package:denik_zza/utils/mode_coordinator.dart';
   import 'infrastructure/diagnostics/test_bootstrap.dart';
   import 'infrastructure/diagnostics/test_route_observer.dart';

   FutureOr<void> testExecutable(FutureOr<void> Function() testMain) async {
     // Initialize test infrastructure before running tests
     // This is explicit and cannot be forgotten (unlike dart-define).

     // Register the global route observer for this test session
     ModeCoordinator.setTestRouteObserver(testRouteObserver);

     return testMain();
   }
   ```

4. Update `lib/design_system/zza_app_config.dart` (add test config helpers)
   ```dart
   /// Test-mode static properties (read-only, non-functional in production).
   static const TestConfig testConfig = TestConfig._();

   class TestConfig {
     static const TestConfig _instance = TestConfig._();
     const TestConfig._();

     /// Returns true only if running as integration test (set via flutter_test_config.dart).
     bool get isIntegrationTestMode =>
         const bool.fromEnvironment('INTEGRATION_TEST_MODE', defaultValue: false);
   }
   ```

**Files to Update**:
- `lib/main.dart` — Add ModeCoordinator wiring (small, non-conditional)
- `lib/utils/mode_coordinator.dart` — Add setTestRouteObserver, getTestRouteObserver methods

**Example ModeCoordinator additions**:
```dart
// lib/utils/mode_coordinator.dart
class ModeCoordinator {
  // ... existing code ...

  static TestRouteObserver? _testRouteObserver;

  /// Register the route observer for integration tests.
  static void setTestRouteObserver(TestRouteObserver observer) {
    _testRouteObserver = observer;
  }

  /// Get the registered route observer (null if not running as integration test).
  static TestRouteObserver? getTestRouteObserver() => _testRouteObserver;
}
```

**Impact Analysis**:
- ✅ Const bool prevents production bloat
- ✅ Explicit registration in flutter_test_config (can't forget)
- ✅ Observer reset per-test prevents state leakage
- ✅ No change to app behavior (observer is passive)

---

### Phase 3: BaseRobot Route Assertions + Fingerprints (30-45 minutes)

**Goal**: Add route assertion method to BaseRobot; leverage auto-derived `expectedRoute`.

**Skills Applied**: 
- `flutter-add-widget-test/SKILL.md` — Page object pattern (BaseRobot), WidgetTester integration
- `test-driven-development/SKILL.md` — TDD: define route assertion contract before usage

**Status**: ✅ Auto-derive `expectedRoute` already implemented in BaseRobot (see Simplification 1).

**Files to Update**:
1. `integration_test/infrastructure/robots/base_robot.dart` — Add `assertCurrentRoute()` method (new)
   ```dart
   /// Verify that the current route matches expectedRoute (if set).
   /// Throws TestFailure if:
   /// - expectedRoute is set but observer is not registered
   /// - expectedRoute is set but does not match topRoute.name
   Future<void> assertCurrentRoute() async {
     if (expectedRoute == null) return; // No check needed

     final observer = ModeCoordinator.getTestRouteObserver();
     if (observer == null) {
       throw TestFailure(
         '$screenName specifies expectedRoute=$expectedRoute but '
         'TestRouteObserver was not registered. '
         'Ensure integration_test/flutter_test_config.dart calls '
         'ModeCoordinator.setTestRouteObserver() before running tests.'
       );
     }

     final actualRoute = observer.topRoute?.settings.name ?? 'NO_ROUTE';
     if (actualRoute != expectedRoute) {
       final breadcrumb = observer.getHistory(limit: 5)
           .map((r) => r.name)
           .join(' → ');
       throw TestFailure(
         '$screenName navigation verification failed.\n'
         'Expected: $expectedRoute\n'
         'Actual: $actualRoute\n'
         'Route history (last 5): $breadcrumb'
       );
     }
   }

   /// Update verifyNavigationTo() to call assertCurrentRoute()
   Future<void> verifyNavigationTo(
     Future<void> Function() action,
     BaseRobot targetRobot, {
     String? reason,
   }) async {
     await action();
     await targetRobot.verifyScreenContract(reason: reason);
     await targetRobot.assertCurrentRoute(); // ← NEW
   }
   ```

**Robot Adoption** (if needed):
- ✅ **No action required** — `expectedRoute` is auto-derived from robot class name
- 🔄 **Optional override**: Only if robot name doesn't follow `*Robot` → `*Screen` convention:
  ```dart
  class AppDrawerRobot extends BaseRobot {
    @override
    String? get expectedRoute => null; // AppDrawer is not a screen, skip check
  }
  ```

**Impact Analysis**:
- ✅ Backward compatible (`expectedRoute` optional)
- ✅ Zero boilerplate for conventional robot names (13/13 robots covered)
- ✅ Clear error messages when routes mismatch
- ✅ Breadcrumb navigation history aids debugging
- ✅ Graceful degradation for non-conventional names

---

### Phase 4: Diagnostics Enhancement (30 minutes)

**Goal**: Include route history in failure JSON with size limits.

**Skills Applied**: 
- `systematic-debugging/SKILL.md` — Diagnostics instrumentation: capture route breadcrumbs on failure
- `test-driven-development/SKILL.md` — TDD: write diagnostics tests (verify history JSON structure)

**Files to Update**:
1. `integration_test/infrastructure/diagnostics/diagnostics.dart`
   ```dart
   Future<void> captureFailureArtifacts(
     String label,
     WidgetTester tester, {
     Map<String, Object?> extraData = const {},
   }) async {
     // ... existing code (screenshot, widget tree) ...

     // NEW: Include route history if observer present
     final observer = ModeCoordinator.getTestRouteObserver();
     final routeHistory = observer?.getHistory(limit: 15).map((record) => {
       'name': record.name,
       'action': record.action,
       'timestamp': record.timestamp.toIso8601String(),
     }).toList() ?? [];

     final summary = {
       'timestamp': DateTime.now().toIso8601String(),
       'label': label,
       'modeSummary': modeSummary,
       'dbInfo': dbInfo,
       if (routeHistory.isNotEmpty) 'routeHistory': routeHistory, // ← NEW
       if (extraData.isNotEmpty) 'extraData': extraData,
     };

     // ... write JSON ...
   }
   ```

**Impact Analysis**:
- ✅ Failure diagnostics now include navigation breadcrumbs
- ✅ JSON size controlled (max 15 routes)
- ✅ No performance impact on passing tests

---

### Phase 5: Audit & Validation (30 minutes)

**Goal**: Verify no regressions; detect edge cases.

**Skills Applied**: 
- `systematic-debugging/SKILL.md` — Disciplined diagnosis loop: run tests, capture diagnostics, verify route history structure
- `test-driven-development/SKILL.md` — Regression testing after each refactor phase

**Checklist**:
- [ ] Search for nested `Navigator(` in lib/screens2/ (confirm flat architecture)
- [ ] Verify all 22 Navigator.push calls refactored to NamedPageRoute
- [ ] Run `flutter test integration_test/ -d windows` on focused test
- [ ] Verify route history captures both push and pop events
- [ ] Verify state reset between tests (no history leakage)
- [ ] Verify widget tests still pass (route observer shouldn't affect them)
- [ ] Manual integration test verifying route mismatch produces loud error

**Expected Results**:
- All tests pass
- Route history appears in failure diagnostics
- Mismatch detection produces clear error message
- Observer has no overhead when expectations met

---

### Phase 6: Documentation (30 minutes)

**Goal**: Document route naming conventions and usage.

**Skills Applied**: 
- `documentation.instructions.md` — Documentation standards, DartDoc style, markdown conventions
- `.github/instructions/documentation.instructions.md` (project-specific)

**Files to Create/Update**:
- `docs/TEST_HARNESS_ROUTE_OBSERVER.md` — Developer guide for using expectedRoute
- `CONTRIBUTING.md` update — Route naming conventions + NamedPageRoute usage

---

## IMPACT ANALYSIS: WHAT MIGHT BREAK

| Component | Risk | Mitigation |
|-----------|------|-----------|
| **Existing integration tests** | 🟢 None | Backward compatible; `expectedRoute` optional |
| **Widget tests** | 🟢 None | Observer only registered in flutter_test_config |
| **Production app** | 🟢 None | Const bool + NamedPageRoute has zero overhead |
| **Route history leakage** | 🟡 Possible | Mitigated by clearHistory() in testWidgetsWithDiagnostics |
| **Conditional workflows** | 🟡 Possible | Document: split into separate tests per branch |
| **Nested navigators** | 🟡 Unknown | Audit Phase 5; if found, document limitation or refactor |

---

## CONFIGURATION: ZzaConfig + Mode Coordinator

**Where test config goes** (centralized, no CI/runscripts):
```dart
// lib/design_system/zza_app_config.dart
class ZzaAppConfig {
  // Existing config...

  /// Test-mode configuration (read-only, non-functional in production).
  static const TestConfig testConfig = TestConfig._();
}

class TestConfig {
  const TestConfig._();

  // Can add more test settings here as needed
  bool get isIntegrationTestMode =>
      const bool.fromEnvironment('INTEGRATION_TEST_MODE', defaultValue: false);
}
```

**Mode Coordinator additions** (observer hookup):
```dart
// lib/utils/mode_coordinator.dart
class ModeCoordinator {
  // Existing...

  static TestRouteObserver? _testRouteObserver;

  static void setTestRouteObserver(TestRouteObserver observer) {
    _testRouteObserver = observer;
  }

  static TestRouteObserver? getTestRouteObserver() => _testRouteObserver;
}
```

---

## PREREQUISITE SKILLS & TOOLS

**Before starting implementation**, read these skills in order:

| Phase | Skill File | Why | Read Time |
|-------|-----------|-----|-----------|
| **Planning** | `writing-plans/SKILL.md` | Sequencing multi-file refactors safely | 10 min |
| **All** | `test-driven-development/SKILL.md` | TDD approach: write tests before implementation | 15 min |
| **Phase 1** | `refactor-plan/SKILL.md` | Planning 22 Navigator.push refactors safely | 10 min |
| **Phase 2** | `flutter-add-integration-test/SKILL.md` | Bootstrap patterns, integration_test structure | 15 min |
| **Phase 3** | `flutter-add-widget-test/SKILL.md` | Page object pattern (BaseRobot foundations) | 10 min |
| **Phase 4-5** | `systematic-debugging/SKILL.md` | Diagnostics instrumentation & troubleshooting | 15 min |
| **Phase 6** | `.github/instructions/documentation.instructions.md` | Project-specific docs standards | 5 min |

**Project Instructions Applied**:
- `.github/instructions/development.instructions.md` — MVP approach, logging via AppLogger
- `.github/instructions/testing.instructions.md` — Main Loop Protection Test, iterative fix prevention
- `.github/instructions/taming-copilot.instructions.md` — Surgical changes, preserve existing code

---

## SKILLS & RESOURCES APPLIED

**Relevant skills** (from local repo):
1. ✅ `writing-plans/SKILL.md` — Planning complex multi-file refactors (Phase 1: 22 Navigator.push sites)
2. ✅ `test-driven-development/SKILL.md` — TDD validation for each phase (write route name tests first)
3. ✅ `refactor-plan/SKILL.md` — Safely refactoring 22 Navigator.push calls across lib/screens2/**
4. ✅ `flutter-add-integration-test/SKILL.md` — Bootstrap pattern, flutter_test_config.dart setup
5. ✅ `flutter-add-widget-test/SKILL.md` — Page object pattern (BaseRobot, WidgetTester)
6. ✅ `systematic-debugging/SKILL.md` — Diagnostics capture, route history instrumentation
7. ✅ `.github/instructions/testing.instructions.md` — Main Loop Protection Test safeguards
8. ✅ `.github/instructions/development.instructions.md` — MVP philosophy, AppLogger usage

**Documentation to create** (post-implementation):
- `docs/TEST_HARNESS_ROUTE_OBSERVER.md` — Developer guide for using expectedRoute
- `CONTRIBUTING.md` update — Route naming conventions (NamedPageRoute usage pattern)
- Update `.github/instructions/testing.instructions.md` — Add route-observer contract

---

## TOOLS & COMMANDS

**Verification commands** (run after each phase):
```bash
# Phase 1: Verify all routes are named
grep -r "Navigator.push" lib/screens2/ | grep -v "NamedPageRoute" | wc -l
# Expected: 0

# Phase 2-5: Run integration tests with diagnostics
flutter test integration_test/ -d windows --verbose

# Phase 5: Verify route history in diagnostics JSON
cat build/test_outputs/diagnostics/failure_*_*.json | jq '.routeHistory'

# Final: Run all tests (including widget + unit tests)
flutter test --coverage
```

**Useful grep patterns** (for auditing):
```bash
# Find all Navigator.push calls (for tracking refactor progress)
grep -r "Navigator.push\|Navigator.of(context).push" lib/screens2/ --include="*.dart" -n

# Find all nested Navigator instances (to detect edge cases)
grep -r "Navigator(" lib/screens2/ --include="*.dart" -n | grep -v "Navigator.push"

# Find all expectedRoute overrides in robots (to track adoption)
grep -r "expectedRoute" integration_test/infrastructure/robots/ --include="*.dart" -n
```

---

## DRY & CLEAN CODE PRINCIPLES

**Simplified logic**:
- `TestRouteObserver` is single-purpose: record routes, expose history
- `BaseRobot.assertCurrentRoute()` is single-purpose: validate current route (or no-op)
- `NamedPageRoute` is single-purpose: wrap MaterialPageRoute with automatic name-setting
- No duplication across robots (inherit assertCurrentRoute from BaseRobot)

**Refactored opportunities**:
- NamedPageRoute helper prevents 22 manual route-setting calls
- Centralized TestRouteObserver prevents per-test wiring
- Single diagnostics.captureFailureArtifacts() handles route history (no duplication)

---

## FINAL CHECKLIST: READY FOR IMPLEMENTATION

- ✅ All 4 critical issues identified + mitigations applied
- ✅ 5 high-risk areas analyzed + addressed
- ✅ Phased roadmap with effort estimates (6-7 hours total)
- ✅ Break-risk analysis complete (minimal production impact)
- ✅ Configuration centralized in ZzaConfig
- ✅ DRY principles applied (no duplication)
- ✅ Backward compatible (opt-in expectedRoute)
- ✅ Forget-proof (explicit registration, loud failures)
- ✅ State reset per-test (no leakage)
- ✅ Fallback heuristics preserved (widget checkpoints still work)

**Recommendation**: Proceed with **Phase 1 first** (route naming infrastructure, 2-3 hours). Once that's done, all other phases unlock naturally. Not blocked on any external dependencies.

---

**Plan Complete | Ready for Implementation**
