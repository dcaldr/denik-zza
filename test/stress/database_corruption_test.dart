import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database_connector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Database Corruption Stress & Recovery Tests', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('db_corruption_test_');
      dbFile = File('${tempDir.path}/db.sqlite');
      AppDatabase.wasCorruptedAndRecovered = false;
    });

    tearDown(() async {
      AppDatabase.wasCorruptedAndRecovered = false;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Corrupted SQLite file load re-creates database, triggers wasCorruptedAndRecovered, and backs up bad file', () async {
      // 1. Pre-seed the file with corrupted random non-sqlite bytes
      await dbFile.writeAsString('JUNK RANDOM CORRUPTED BYTES VALUE ' * 100);
      expect(await dbFile.exists(), true);
      expect(await dbFile.length(), greaterThan(0));

      // 2. Instantiate AppDatabase with the corrupted file
      final db = AppDatabase(dbFile.path);
      final connector = DriftDatabaseConnector.withDatabase(db);

      try {
        // Trigger lazy connection opening by running a simple select query
        final actions = await connector.getAllZzaActions();
        expect(actions, isEmpty);

        // 3. Verify that the static corruption flag has been activated!
        expect(AppDatabase.wasCorruptedAndRecovered, true, reason: 'Static flag should be set to true on corruption recovery');

        // 4. Verify that the corrupted file was safely backed up as db.sqlite.corrupt
        final backupFile = File('${dbFile.path}.corrupt');
        expect(await backupFile.exists(), true, reason: 'Corrupted database file should be renamed/backed up');
        expect(await backupFile.length(), greaterThan(0));

        // 5. Verify the fresh database writes and reads successfully
        final companyName = 'VZP';
        await db.customStatement('INSERT INTO insurance_companies (name) VALUES (?);', [companyName]);
        final result = await db.customSelect('SELECT name FROM insurance_companies;').getSingle();
        expect(result.read<String>('name'), equals(companyName));
      } finally {
        await connector.close();
        await db.close();
      }
    });
  });
}
