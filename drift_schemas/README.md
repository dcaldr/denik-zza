# Drift Schema Migrations & Verification

This directory contains versioned JSON snapshots of the database schema (`drift_schema_v*.json`). These snapshots are used by Drift's testing framework to ensure database schema migrations are validated before release.

---

## Developer Workflow

Whenever you modify any database tables:

1. **Modify Tables**: Make database schema modifications in [tables.dart](../lib/database/drift_database/tables.dart).
2. **Increment Schema Version**: Increment the version in [database.dart](../lib/database/drift_database/database.dart):
   ```dart
   @override
   int get schemaVersion => X; // Increment version
   ```
3. **Generate Code**: Update compiled Dart database models:
   ```bash
   flutter pub run build_runner build --delete-conflicting-outputs
   ```
4. **Generate Migrations & Steps**: Dump schema snapshots, generate test verifier helpers, and create step-by-step migration code all in one go:
   ```bash
   dart run drift_dev make-migrations
   ```
5. **Implement Migration Code**: Define the transition logic inside the `MigrationStrategy` in [database.dart](../lib/database/drift_database/database.dart) using `stepByStep()`.
6. **Write Migration Tests**: Open `test/drift_generated/migration_test.dart` and add verification tests.

---

## Git pre-commit Hook Setup (Catch Mismatches Automatically)

To prevent committing changes where you modified a database table but forgot to run `build_runner` or `schema dump`, you can configure a manual Git pre-commit hook. This hook automatically runs the fast schema verification unit tests on every `git commit`.

### Installation Steps

1. Create/edit the file `.git/hooks/pre-commit` (relative to project root).
2. Write the following content inside it:

   ```bash
   #!/bin/sh
   echo "Checking for modified historical schemas..."
   
   # Check if any committed/tracked schema JSON is modified (HEAD vs index/worktree)
   # This allows adding new schema files (like drift_schema_v2.json), but blocks modifications to existing ones.
   MODIFIED_EXISTING_SCHEMAS=$(git diff --name-only HEAD | grep "drift_schemas/drift_schema_v")
   
   if [ ! -z "$MODIFIED_EXISTING_SCHEMAS" ]; then
     echo "❌ Commit aborted: You are modifying an existing schema snapshot ($MODIFIED_EXISTING_SCHEMAS)."
     echo "If this version has already been released, you must:"
     echo "  1. Undo changes to this schema file (e.g. git checkout -- $MODIFIED_EXISTING_SCHEMAS)."
     echo "  2. Bump schemaVersion in database.dart."
     echo "  3. Run 'dart run drift_dev make-migrations' to generate the new schema snapshot."
     exit 1
   fi

   echo "Running Drift schema verification tests..."
   
   # Run only the fast schema verification tests
   flutter test test/drift_generated/schema_verification_test.dart
   
   RESULT=$?
   if [ $RESULT -ne 0 ]; then
     echo "❌ Commit aborted: Drift schema verification failed."
     echo "Run 'build_runner build' and 'make-migrations' before committing."
     exit 1
   fi
   
   echo "✅ Drift schema verification passed!"
   exit 0
   ```

3. Make the hook executable (macOS/Linux/Git Bash):
   ```bash
   chmod +x .git/hooks/pre-commit
   ```

*(Note: If you ever need to bypass the hook for a specific commit, run `git commit -m "your message" --no-verify`.) -- try to avoid this * 
