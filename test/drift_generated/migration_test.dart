import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'schema.dart'; // Generated schema helper

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('Database migrations', () {
    test('can instantiate schema at v1', () async {
      final schema = await verifier.startAt(1);
      final db = AppDatabase.fromConnection(schema);

      // Verify basic access on the instantiated schema database
      final actions = await db.select(db.zzaActions).get();
      expect(actions, isEmpty);
      
      await db.close();
    });

    // Note: When you bump schemaVersion to 2 in the future, add the migration test here:
    /*
    test('upgrade from v1 to v2', () async {
      final schema = await verifier.startAt(1);
      final db = AppDatabase(schema.newConnection());

      // Run migration and validate the resulting schema matches drift_schema_v2.json
      await verifier.migrateAndValidate(db, 2);
      await db.close();
    });
    */
  });
}
