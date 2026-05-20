import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:drift_dev/api/migrations_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Drift Schema Verification Tests', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.testInMemory();
    });

    tearDown(() async {
      await db.close();
    });

    test('Fresh database passes internal schema validation', () async {
      // validateDatabaseSchema comparing running sqlite_schema against Migrator.createAll()
      await expectLater(
        db.validateDatabaseSchema(),
        completes,
        reason: 'The compiled Migrator schema does not match the actual tables created in the SQLite database.',
      );
    });

    test('Latest schema JSON exists matching database version', () {
      final currentVersion = db.schemaVersion;
      final schemaFile = File('drift_schemas/drift_schema_v$currentVersion.json');
      
      expect(
        schemaFile.existsSync(),
        true,
        reason: 'Missing schema snapshot! The database version is $currentVersion, '
            'but drift_schemas/drift_schema_v$currentVersion.json was not found. '
            'Please run: dart run drift_dev schema dump lib/database/drift_database/database.dart drift_schemas/',
      );
    });

    test('Compiled database structure matches schema JSON', () {
      final currentVersion = db.schemaVersion;
      final schemaFile = File('drift_schemas/drift_schema_v$currentVersion.json');
      if (!schemaFile.existsSync()) return;

      final schemaContent = jsonDecode(schemaFile.readAsStringSync()) as Map<String, dynamic>;
      final entities = schemaContent['entities'] as List<dynamic>? ?? [];
      
      final jsonTables = {
        for (var entity in entities)
          if (entity['type'] == 'table')
            (entity['data'] as Map<String, dynamic>)['name'] as String: entity['data']
      };

      for (final table in db.allTables) {
        final tableName = table.actualTableName;
        expect(
          jsonTables.containsKey(tableName),
          true,
          reason: 'Table "$tableName" exists in compiled code but is missing from the JSON schema. '
              'Please run schema dump command to update the JSON file.',
        );

        final jsonTable = jsonTables[tableName] as Map<String, dynamic>;
        final jsonColumns = {
          for (var col in jsonTable['columns'] as List<dynamic>) col['name'] as String: col
        };

        for (final column in table.$columns) {
          final columnName = column.name;
          expect(
            jsonColumns.containsKey(columnName),
            true,
            reason: 'Column "$columnName" in table "$tableName" exists in code but is missing from JSON. '
                'Please run schema dump to synchronize.',
          );
        }
      }
    });

    test('tables.dart definitions match compiled code (Static Code Verification)', () {
      final tablesFile = File('lib/database/drift_database/tables.dart');
      expect(tablesFile.existsSync(), true);

      var content = tablesFile.readAsStringSync();
      
      // Clean comments to avoid matching commented-out columns
      content = content.replaceAll(RegExp(r'\/\/.*'), '');
      content = content.replaceAll(RegExp(r'\/\*[\s\S]*?\*\/'), '');

      // Find all Table classes defined in tables.dart
      final classRegex = RegExp(r'class\s+(\w+)\s+extends\s+Table\s*\{([^}]+)\}', multiLine: true);
      final columnRegex = RegExp(r'(?:[a-zA-Z]+Column)\s+get\s+(\w+)');

      final matches = classRegex.allMatches(content);
      final Map<String, List<String>> sourceTables = {};

      for (final match in matches) {
        final className = match.group(1)!;
        final classBody = match.group(2)!;
        
        final columns = columnRegex.allMatches(classBody).map((m) => m.group(1)!).toList();
        sourceTables[className] = columns;
      }

      String pascalToSnake(String name) {
        return name
            .replaceAllMapped(RegExp(r'(.)([A-Z][a-z]+)'), (m) => '${m.group(1)}_${m.group(2)}')
            .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m.group(1)}_${m.group(2)}')
            .replaceAllMapped(RegExp(r'([A-Z])([A-Z])'), (m) => '${m.group(1)}_${m.group(2)}')
            .toLowerCase();
      }

      // Compare against compiled database tables
      for (final table in db.allTables) {
        final compiledTableName = table.actualTableName;
        
        final sourceTableKey = sourceTables.keys.firstWhere(
          (k) => compiledTableName == pascalToSnake(k) || compiledTableName == k.toLowerCase(),
          orElse: () => '',
        );

        if (sourceTableKey.isEmpty) {
          fail('Table "${table.actualTableName}" exists in compiled code but not in tables.dart.');
        }

        final sourceColumns = sourceTables[sourceTableKey]!.map(pascalToSnake).toList();
        for (final column in table.$columns) {
          expect(
            sourceColumns.contains(column.name),
            true,
            reason: 'Column "${column.name}" in table "${table.actualTableName}" was compiled, '
                'but is missing in tables.dart definition. Code generator is out of sync.',
          );
        }

        // Verify all columns defined in tables.dart are compiled
        for (final colName in sourceColumns) {
          final compiledColNames = table.$columns.map((c) => c.name).toList();
          expect(
            compiledColNames.contains(colName),
            true,
            reason: 'Column "$colName" is defined in tables.dart for table "$sourceTableKey", '
                'but is missing in the compiled schema. Please run: flutter pub run build_runner build',
          );
        }
      }
    });
  });
}
