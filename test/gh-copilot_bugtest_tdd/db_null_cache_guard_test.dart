import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

void main() {
  group(
    'Database Connector Null Cache Guards - T2: Silent Failure on Null currentActionID',
    () {
      late AppDatabase testDb;
      late DriftDatabaseConnector connector;

      setUp(() async {
        // Create in-memory test database
        testDb = AppDatabase.testInMemory();
        DatabaseWrapper.useTestDriftDatabase(testDb);

        // Get connector instance
        final dbInterface = DatabaseWrapper.getDatabase();
        connector = dbInterface as DriftDatabaseConnector;
      });

      tearDown(() async {
        await testDb.close();
        DatabaseWrapper.dispose();
      });

      test(
        'RED: updateParticipant with null cache.currentActionID should return 0 (silent fail)',
        () async {
          // Setup: Create event with valid currentActionID
          final eventId = await testDb.addZzaAction(
            ZzaActionsCompanion(
              actionTitle: const Value('Test Event'),
              dateFrom: Value(DateTime.now()),
              dateTo: Value(DateTime.now().add(const Duration(days: 3))),
            ),
          );

          // Set cache with eventId so we can add participant
          await testDb.updateCache(
            CacheCompanion(id: const Value(1), currentActionID: Value(eventId)),
          );

          // Add test participant
          final personId = await testDb.addParticipant(
            ParticipantsCompanion(
              firstName: const Value('Test'),
              lastName: const Value('Person'),
              birthNumber: const Value('9505151234'),
              zzaActionFK: Value(eventId),
            ),
          );

          // NOW: Clear cache currentActionID (simulate no event selected)
          await testDb.updateCache(
            CacheCompanion(id: const Value(1), currentActionID: const Value(null)),
          );

          // RED Assertion: updateParticipant should return 0 when currentActionID is null
          final result = await connector.updateParticipant(
            osoba: MemoryOsoba.named(
              id: personId!,
              jmeno: 'Updated',
              prijmeni: 'Name',
              zpusobilost: true,
              bezinfekcnost: true,
              cisloPojisteni: '9505151234',
            ),
          );

          // If test fails RED: result is > 0 (participant was updated despite null currentActionID)
          expect(
            result,
            equals(0),
            reason:
                'updateParticipant should return 0 when cache.currentActionID is null (guard clause silent failure)',
          );
        },
      );

      test(
        'RED: addOsobaAndReturnId with null cache.currentActionID should return null',
        () async {
          // Ensure cache currentActionID is null from start
          await testDb.updateCache(
            CacheCompanion(id: const Value(1), currentActionID: const Value(null)),
          );

          // RED Assertion: addOsobaAndReturnId should return null
          final result = await connector.addOsobaAndReturnId(
            MemoryOsoba.named(
              id: 0,
              jmeno: 'New',
              prijmeni: 'Person',
              zpusobilost: true,
              bezinfekcnost: true,
              cisloPojisteni: '9505151234',
            ),
          );

          // If test fails RED: result is not null (person was added despite null event)
          expect(
            result,
            isNull,
            reason:
                'addOsobaAndReturnId should return null when cache.currentActionID is null (guard clause)',
          );
        },
      );

      test(
        'SANITY CHECK: updateParticipant should succeed with valid cache.currentActionID',
        () async {
          // Baseline: proper cache setup should allow updates
          final eventId = await testDb.addZzaAction(
            ZzaActionsCompanion(
              actionTitle: const Value('Sanity Event'),
              dateFrom: Value(DateTime.now()),
              dateTo: Value(DateTime.now().add(const Duration(days: 3))),
            ),
          );

          // Set valid cache
          await testDb.updateCache(
            CacheCompanion(id: const Value(1), currentActionID: Value(eventId)),
          );

          // Add participant
          final personId = await testDb.addParticipant(
            ParticipantsCompanion(
              firstName: const Value('Sanity'),
              lastName: const Value('Check'),
              birthNumber: const Value('9505151234'),
              zzaActionFK: Value(eventId),
            ),
          );

          // Now update should succeed
          final result = await connector.updateParticipant(
            osoba: MemoryOsoba.named(
              id: personId!,
              jmeno: 'Updated',
              prijmeni: 'Sanity',
              zpusobilost: true,
              bezinfekcnost: true,
              cisloPojisteni: '9505151234',
            ),
          );

          // Should return > 0
          expect(
            result,
            greaterThan(0),
            reason: 'updateParticipant should succeed with valid cache.currentActionID',
          );
        },
      );
    },
  );
}
