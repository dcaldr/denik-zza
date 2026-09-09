import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  group('EventList Search & Item Interaction', () {
    testWidgets('filters events by search query in real-time and restores on close', (tester) async {
      final db = DatabaseWrapper.getDatabase();
      // Add two distinct events
      await db.addEvent(MemoryAction(
        idAkce: 101,
        nadpis: 'Letni Tabor 2026',
        odkdy: DateTime(2026, 7, 1),
        dokdy: DateTime(2026, 7, 15),
      ));
      await db.addEvent(MemoryAction(
        idAkce: 102,
        nadpis: 'Zimni Soustredeni 2026',
        odkdy: DateTime(2026, 12, 1),
        dokdy: DateTime(2026, 12, 10),
      ));

      await tester.pumpWidget(const MaterialApp(home: EventList()));
      await tester.pumpAndSettle();

      // Verify both events appear
      expect(find.text('Letni Tabor 2026'), findsOneWidget);
      expect(find.text('Zimni Soustredeni 2026'), findsOneWidget);

      // Tap search icon in AppBar
      await tester.tap(find.byKey(const Key('EventList_search_button')));
      await tester.pumpAndSettle();

      // Search input is open
      expect(find.byKey(const Key('EventList_search_field')), findsOneWidget);

      // Enter query matching only "Zimni"
      await tester.enterText(find.byKey(const Key('EventList_search_field')), 'Zimni');
      await tester.pumpAndSettle();

      expect(find.text('Zimni Soustredeni 2026'), findsOneWidget);
      expect(find.text('Letni Tabor 2026'), findsNothing);

      // Close search
      await tester.tap(find.byKey(const Key('EventList_close_search_button')));
      await tester.pumpAndSettle();

      // Both events restored
      expect(find.text('Letni Tabor 2026'), findsOneWidget);
      expect(find.text('Zimni Soustredeni 2026'), findsOneWidget);
    });
  });
}
