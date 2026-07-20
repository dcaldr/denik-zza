import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import '../utils/database_test_helper.dart';
import '../utils/version_runs_builder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VersionRuns', () {
    late AppDatabase database;

    setUp(() {
      database = DatabaseTestHelper.createTestDatabase(TestDatabaseType.memory);
    });

    tearDown(() async {
      await DatabaseTestHelper.closeTestDatabase(database);
    });

    group('recordVersionRun / getLastVersion', () {
      test('records a version and reads it back', () async {
        await database.recordVersionRun('1.0.0');
        final lastVersion = await database.getLastVersion();
        expect(lastVersion, equals('1.0.0'));
      });

      test('returns the most recent recorded version', () async {
        final earlier = DateTime.now().subtract(const Duration(seconds: 5));
        await insertVersionRun(database, version: '0.99.0', firstRanAt: earlier);
        // facade uses DateTime.now(), which is after `earlier`
        await database.recordVersionRun('1.0.0');
        final lastVersion = await database.getLastVersion();
        expect(lastVersion, equals('1.0.0'));
      });

      test('returns null when no versions recorded', () async {
        final lastVersion = await database.getLastVersion();
        expect(lastVersion, isNull);
      });

      test('duplicate version is silently skipped', () async {
        final ts = DateTime(2024, 1, 1, 12, 0, 0);
        await insertVersionRun(database, version: '1.0.0', firstRanAt: ts);
        await insertVersionRun(database, version: '1.0.0', firstRanAt: ts);
        final allRuns = await database.getAllVersionRuns();
        expect(allRuns.length, equals(1));
      });

      test('duplicate version does not overwrite last version', () async {
        final t0 = DateTime(2024, 1, 1, 12, 0, 0);
        final t1 = DateTime(2024, 1, 1, 12, 0, 1);
        await insertVersionRun(database, version: '1.0.0', firstRanAt: t0);
        await insertVersionRun(database, version: '2.0.0', firstRanAt: t1);
        // duplicate of earlier version, should be ignored by PK
        await insertVersionRun(database, version: '1.0.0', firstRanAt: t0);
        final lastVersion = await database.getLastVersion();
        expect(lastVersion, equals('2.0.0'));
      });
    });

    group('getAllVersionRuns', () {
      test('returns empty list when no versions recorded', () async {
        final allRuns = await database.getAllVersionRuns();
        expect(allRuns, isEmpty);
      });

      test('returns all versions recorded', () async {
        final t0 = DateTime(2024, 1, 1, 12, 0, 0);
        final t1 = DateTime(2024, 1, 1, 13, 0, 0);
        final t2 = DateTime(2024, 1, 1, 14, 0, 0);
        await insertVersionRun(database, version: '0.99.0', firstRanAt: t0);
        await insertVersionRun(database, version: '1.0.0', firstRanAt: t1);
        await insertVersionRun(database, version: '1.1.0', firstRanAt: t2);
        final allRuns = await database.getAllVersionRuns();
        expect(allRuns.length, equals(3));
      });

      test('contains firstRanAt timestamp for each version', () async {
        final before = DateTime.now();
        await database.recordVersionRun('0.99.0');
        final after = DateTime.now();
        final allRuns = await database.getAllVersionRuns();
        expect(allRuns.length, equals(1));
        expect(allRuns[0].firstRanAt.isAfter(before.subtract(const Duration(seconds: 1))), isTrue);
        expect(allRuns[0].firstRanAt.isBefore(after.add(const Duration(seconds: 1))), isTrue);
      });
    });

    group('getSkipChangelog / setSkipChangelog', () {
      test('returns false by default', () async {
        final skip = await database.getSkipChangelog();
        expect(skip, isFalse);
      });

      test('set to true and read back', () async {
        await database.setSkipChangelog(true);
        final skip = await database.getSkipChangelog();
        expect(skip, isTrue);
      });

      test('toggle between true and false', () async {
        await database.setSkipChangelog(true);
        expect(await database.getSkipChangelog(), isTrue);
        await database.setSkipChangelog(false);
        expect(await database.getSkipChangelog(), isFalse);
        await database.setSkipChangelog(true);
        expect(await database.getSkipChangelog(), isTrue);
      });

      test('skipChangelog is independent of version tracking', () async {
        await database.setSkipChangelog(true);
        await database.recordVersionRun('1.0.0');
        expect(await database.getSkipChangelog(), isTrue);
        expect(await database.getLastVersion(), equals('1.0.0'));
        await database.setSkipChangelog(false);
        expect(await database.getSkipChangelog(), isFalse);
      });
    });
  });
}
