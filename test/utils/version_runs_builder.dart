import 'package:drift/drift.dart' show InsertMode;
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database/tables.dart';

/// Bypasses [AppDatabase.recordVersionRun] to insert a [VersionRun] row
/// with an explicit [firstRanAt] timestamp, bypassing the facade's
/// `DateTime.now()` call.
///
/// Drift stores [DateTime] as a Unix timestamp (integer, second-precision),
/// so back-to-back `DateTime.now()` calls within the same second produce
/// identical stored values.  This helper eliminates that non-determinism
/// by letting tests supply their own timestamps directly to the companion.
///
/// Use in tests that assert ordering by `firstRanAt` (e.g., verifying that
/// [AppDatabase.getLastVersion] returns the most recently inserted version).
///
/// For tests that don't care about ordering, prefer
/// [AppDatabase.recordVersionRun] — the facade.
///
/// Example:
/// ```dart
/// final earlier = DateTime(2024, 1, 1, 12, 0, 0);
/// final later   = DateTime(2024, 1, 1, 12, 0, 1);
///
/// await insertVersionRun(db, version: '0.99.0', firstRanAt: earlier);
/// await insertVersionRun(db, version: '1.0.0', firstRanAt: later);
/// // getLastVersion() => '1.0.0' — deterministic
/// ```
Future<void> insertVersionRun(
  AppDatabase database, {
  required String version,
  required DateTime firstRanAt,
}) {
  return database.into(database.versionRuns).insert(
    VersionRunsCompanion.insert(
      version: version,
      firstRanAt: firstRanAt,
    ),
    mode: InsertMode.insertOrIgnore,
  );
}
