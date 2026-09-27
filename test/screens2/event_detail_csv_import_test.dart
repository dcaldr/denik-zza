import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:denik_zza/services/csv_import_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  Future<MemoryAction> createEmptyEvent() async {
    final db = DatabaseWrapper.getDatabase();
    final now = DateTime.now();
    final emptyEvent = MemoryAction(
      idAkce: -1,
      nadpis: 'Prázdná Akce ${now.microsecondsSinceEpoch}',
      popis: 'Akce bez účastníků',
      odkdy: now,
      dokdy: now.add(const Duration(days: 7)),
    );
    await db.addEvent(emptyEvent);
    final allEvents = await db.getAllZzaActions();
    final created = allEvents.firstWhere((e) => e.nadpis == emptyEvent.nadpis);
    await db.updateCurrentEvent(created.idAkce);
    return created;
  }

  group('EventDetail CSV Import Flow Integration', () {
    testWidgets('reloads participants and displays success snackbar on import completion',
        (WidgetTester tester) async {
      final db = DatabaseWrapper.getDatabase();
      final event = await createEmptyEvent();

      await tester.pumpWidget(
        MaterialApp(
          home: ActionDetail(action: event),
        ),
      );
      await tester.pumpAndSettle();

      // Tap CSV import button from empty state card
      final csvButtonFinder = find.byKey(const Key('EventDetail_empty_csvImportButton'));
      expect(csvButtonFinder, findsOneWidget);

      await tester.tap(csvButtonFinder);
      await tester.pumpAndSettle();

      // We should be on CsvImportScreen now
      expect(find.text('Import CSV'), findsOneWidget);

      // Simulate adding participants to the DB during import and popping with finalize result
      final newPerson = MemoryOsoba.named(
        id: -1,
        jmeno: 'Karel',
        prijmeni: 'Dvořák',
        zpusobilost: true,
        bezinfekcnost: true,
      );
      await db.addOsoba(newPerson);

      // Pop back simulating the summary screen returning finalize result
      final result = CsvFinalizeResult(
        approvedCount: 1,
        rejectedCount: 0,
        savedRowIndices: const <int>[1],
        failures: const <CsvFinalizeFailure>[],
      );
      Navigator.of(tester.element(find.text('Import CSV'))).pop(result);
      await tester.pumpAndSettle();

      // Verify we are back on EventDetail
      expect(find.text('Import CSV'), findsNothing);
      expect(find.text('Detail Akce: ${event.nadpis}'), findsOneWidget);

      // Verify SnackBar with exact imported count
      expect(find.text('Úspěšně importováno 1 účastníků.'), findsOneWidget);

      // Verify participant list reloaded and shows Karel Dvořák
      expect(find.text('Karel Dvořák'), findsOneWidget);
    });

    testWidgets('does not show success snackbar when import is cancelled or 0 saved',
        (WidgetTester tester) async {
      final event = await createEmptyEvent();

      await tester.pumpWidget(
        MaterialApp(
          home: ActionDetail(action: event),
        ),
      );
      await tester.pumpAndSettle();

      final csvButtonFinder = find.byKey(const Key('EventDetail_empty_csvImportButton'));
      expect(csvButtonFinder, findsOneWidget);

      await tester.tap(csvButtonFinder);
      await tester.pumpAndSettle();

      expect(find.text('Import CSV'), findsOneWidget);

      // Cancel import by popping with null
      Navigator.of(tester.element(find.text('Import CSV'))).pop(null);
      await tester.pumpAndSettle();

      expect(find.text('Import CSV'), findsNothing);
      expect(find.textContaining('Úspěšně importováno'), findsNothing);
    });
  });
}
