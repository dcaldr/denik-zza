import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:drift/drift.dart' show Value;


void main() {
  group('RecordListWidget Tests', () {
    late AppDatabase testDb;

    setUp(() async {
      testDb = AppDatabase.testInMemory();
      DatabaseWrapper.useTestDriftDatabase(testDb);
    });

    tearDown(() async {
    });

    Widget createTestWidget(MemoryOsoba participant) {
      return MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300, // Limited height to trigger scrolling
            child: RecordListWidget(
              participant: participant,
              showRefreshButton: true,
            ),
          ),
        ),
      );
    }

    testWidgets('should display empty state when participant has no records',
        (WidgetTester tester) async {
      final participant = MemoryOsoba.basic('Jan', 'Novák')..id = 1;

      await tester.pumpWidget(createTestWidget(participant));
      await tester.pumpAndSettle();

        expect(find.text('Zdravotní záznamy'), findsOneWidget,
          reason: 'Record list heading must use health-care terminology');
      expect(find.text('Zatím žádné zdravotní záznamy.'), findsOneWidget,
          reason: 'Empty state message must be visible when no records exist');
    });

    testWidgets('should display loading indicator while fetching records',
        (WidgetTester tester) async {
      final participant = MemoryOsoba.basic('Jan', 'Novák')..id = 1;

      await tester.pumpWidget(createTestWidget(participant));

      // Before pumpAndSettle completes, loading indicator should be visible
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();
    });

    testWidgets('should render widget without crashing',
        (WidgetTester tester) async {
      final participant = MemoryOsoba.basic('Jan', 'Novák')..id = 1;

      await tester.pumpWidget(createTestWidget(participant));
      await tester.pumpAndSettle();

      // Basic smoke test
      expect(find.byType(RecordListWidget), findsOneWidget);
    });

    testWidgets('should display records ordered from newest to oldest',
        (WidgetTester tester) async {
      final paramedicId = await testDb.addParamedic(ParamedicsCompanion(
        firstName: const Value('Doc'),
        lastName: const Value('Brown'),
        address: const Value('Street 1'),
        birthDate: Value(DateTime(1980, 1, 1)),
        phoneNumber: const Value('+420123456789'),
        username: const Value('doc1'),
      ));

      final actionId = await testDb.addZzaAction(ZzaActionsCompanion(
        actionTitle: const Value('Camp 2026'),
        actionDescription: const Value('Summer camp'),
        dateFrom: Value(DateTime(2026, 7, 1)),
        dateTo: Value(DateTime(2026, 7, 14)),
      ));

      final participantId = await testDb.addParticipant(ParticipantsCompanion(
        firstName: const Value('Jan'),
        lastName: const Value('Novak'),
        zzaActionFK: Value(actionId),
      ));

      final olderDate = DateTime(2026, 7, 2, 10, 0);
      final newerDate = DateTime(2026, 7, 5, 14, 30);

      await testDb.addRecord(RecordsCompanion(
        title: const Value('Starý záznam'),
        description: const Value('Odřené koleno'),
        dateAndTime: Value(olderDate),
        participantFK: Value(participantId),
        paramedicFK: Value(paramedicId),
      ));

      await testDb.addRecord(RecordsCompanion(
        title: const Value('Nový záznam'),
        description: const Value('Bolest hlavy'),
        dateAndTime: Value(newerDate),
        participantFK: Value(participantId),
        paramedicFK: Value(paramedicId),
      ));

      final participant = MemoryOsoba.basic('Jan', 'Novak')..id = participantId;

      await tester.pumpWidget(createTestWidget(participant));
      await tester.pumpAndSettle();

      // Both records should be visible
      final newerFinder = find.text('Nový záznam');
      final olderFinder = find.text('Starý záznam');

      expect(newerFinder, findsOneWidget);
      expect(olderFinder, findsOneWidget);

      // Newer record must be rendered above older record (smaller dy position)
      final newerOffset = tester.getTopLeft(newerFinder);
      final olderOffset = tester.getTopLeft(olderFinder);

      expect(newerOffset.dy, lessThan(olderOffset.dy),
          reason: 'Newest record must appear first (above older records)');
    });

    // Note: Comprehensive tests for record expansion, scroll indicator behavior,
    // and print status require seeded test data. These will be added when
    // test data helpers are available.
  });
}
