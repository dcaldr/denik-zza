# Drift Schema Migrations & Verification

This directory stores versioned JSON snapshots of the database schema. Snapshots are
managed by the `dart run drift_dev make-migrations` command and are used by Drift's
test framework to verify that schema migrations bring an old database to the expected
state.

## Layout

`make-migrations` namespaces files by the database name from `build.yaml`
(`databases.app_database`), so everything lives under `app_database/`:

```
drift_schemas/app_database/drift_schema_v1.json        # one snapshot per schema version
lib/database/drift_database/database.steps.dart        # stepByStep() helper (generated from v2 on)
test/drift_generated/app_database/migration_test.dart  # migration tests (generated from v2 on)
test/drift_generated/app_database/generated/schema*.dart
```

At a single schema version only the JSON snapshot is written. The `.steps.dart`,
`migration_test.dart` and `generated/` helpers are generated automatically once a
second version exists.

## Developer Workflow

Whenever you modify any database tables:

1. **Modify Tables**: edit [tables.dart](../lib/database/drift_database/tables.dart).
2. **Increment Schema Version**: bump `schemaVersion` in
   [database.dart](../lib/database/drift_database/database.dart):
   ```dart
   @override
   int get schemaVersion => X; // Increment version
   ```
3. **Generate Code**: `dart run build_runner build --delete-conflicting-outputs`
4. **Generate Migrations**: `dart run drift_dev make-migrations`
   This writes the new snapshot, the step-by-step helper (`database.steps.dart`) and
   updates the generated migration test.
5. **Implement Migration Code**: wire `onUpgrade: stepByStep()` inside the
   `MigrationStrategy` in [database.dart](../lib/database/drift_database/database.dart)
   and fill in the `fromXToY` steps.
6. **Write Migration Tests**: extend
   `test/drift_generated/app_database/migration_test.dart` (drift generates a
   data-integrity template to adapt).

Never edit `drift_schema_v*.json` files by hand, and never delete a released
snapshot — Drift needs the full version history to verify upgrade paths.

## Verification

```bash
# Schema snapshots/tests (fast)
flutter test test/drift_generated/

# Confirm the current code matches the latest snapshot (no output = clean)
dart run drift_dev make-migrations
```

## Git pre-commit Hook (catch snapshot edits)

The hook blocks modifying an already-released snapshot. It checks the nested path:

```bash
MODIFIED_EXISTING_SCHEMAS=$(git diff --cached --name-only --diff-filter=M HEAD | grep -E "drift_schemas/.*drift_schema_v")
if [ ! -z "$MODIFIED_EXISTING_SCHEMAS" ]; then
  echo "❌ Commit aborted: existing schema snapshot modified ($MODIFIED_EXISTING_SCHEMAS)."
  echo "Bump schemaVersion in database.dart, then run 'dart run drift_dev make-migrations'."
  exit 1
fi
```

Bypass for a specific commit only when truly necessary with `--no-verify`.
