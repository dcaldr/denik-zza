import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SQLite Concurrency Stress Tests (100 parallel tasks)', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase db;
    late DriftDatabaseConnector connector;

    setUp(() async {
      // 1. Create a physical temp SQLite file to stress actual locking
      tempDir = await Directory.systemTemp.createTemp('db_concurrency_test_');
      dbFile = File('${tempDir.path}/db.sqlite');
      db = AppDatabase(dbFile.path);
      connector = DriftDatabaseConnector.withDatabase(db);

      // 2. Add an event and set it as current event to allow participant registration
      final now = DateTime.now();
      final event = MemoryAction(
        idAkce: null,
        nadpis: 'Concurrency Event',
        popis: 'Testing locks',
        odkdy: now,
        dokdy: now.add(const Duration(days: 7)),
      );
      await connector.addEvent(event);
      final actions = await connector.getAllZzaActions();
      if (actions.isNotEmpty) {
        await connector.updateCurrentEvent(actions.first.idAkce);
      }
    });

    tearDown(() async {
      await connector.close();
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('100 concurrent workers read/write without SQLITE_BUSY locks', () async {
      final List<Future<void>> workers = [];

      // 50 writing workers
      for (int i = 0; i < 50; i++) {
        workers.add(Future(() async {
          final person = MemoryOsoba.basic('Worker', 'Number_$i')..cisloPojisteni = '111$i';
          
          // Wrapped inside transactional boundaries
          await db.transaction(() async {
            final id = await connector.addOsobaAndReturnId(person);
            if (id != null) {
              final record = MemoryZaznam(
                'Incident by worker $i',
                'Worker $i performed a thread safety write operation.',
                null,
                i,
                -1,
                id,
              )..casZaznamu = DateTime.now();
              await connector.addZaznam(record);
            }
          });
        }));
      }

      // 50 reading workers running concurrently
      for (int i = 0; i < 50; i++) {
        workers.add(Future(() async {
          // Rapid reading of records and participants
          final list = await connector.getParticipantsByCurrentEvent();
          for (final p in list.take(5)) {
            await connector.getRecordsByParticipantID(p.id);
          }
        }));
      }

      // Execute all 100 workers concurrently
      await Future.wait(workers);

      // Final assertions: verify that 50 participants were added successfully
      final participants = await connector.getParticipantsByCurrentEvent();
      expect(participants.length, equals(50), reason: 'All 50 write workers should complete successfully.');
    });
  });
}
