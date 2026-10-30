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

    testWidgets('should render temperature badge in compact view and expanded view',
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
        firstName: const Value('Petr'),
        lastName: const Value('Kučera'),
        zzaActionFK: Value(actionId),
      ));

      // Record with temperature
      final recWithTempId = await testDb.addRecord(RecordsCompanion(
        title: const Value('Horečka'),
        description: const Value('Klid na lůžku'),
        dateAndTime: Value(DateTime(2026, 7, 3, 11, 0)),
        participantFK: Value(participantId),
        paramedicFK: Value(paramedicId),
        temperature: const Value(38.5),
      ));

      // Record without temperature
      final recWithoutTempId = await testDb.addRecord(RecordsCompanion(
        title: const Value('Odřenina'),
        description: const Value('Ošetřeno Betadine'),
        dateAndTime: Value(DateTime(2026, 7, 2, 9, 0)),
        participantFK: Value(participantId),
        paramedicFK: Value(paramedicId),
        temperature: const Value(null),
      ));

      final participant = MemoryOsoba.basic('Petr', 'Kučera')..id = participantId;

      await tester.pumpWidget(createTestWidget(participant));
      await tester.pumpAndSettle();

      // 1. In compact view:
      // Record with temp should have temperature badge with 38,5 °C and thermostat icon
      final compactTempBadge = find.byKey(Key('RecordListItem_temperatureBadge_$recWithTempId'));
      expect(compactTempBadge, findsOneWidget);
      expect(find.descendant(of: compactTempBadge, matching: find.text('38,5 °C')), findsOneWidget);
      expect(find.descendant(of: compactTempBadge, matching: find.byIcon(Icons.thermostat)), findsOneWidget);

      // Record without temp must NOT have temperature badge
      final noTempBadge = find.byKey(Key('RecordListItem_temperatureBadge_$recWithoutTempId'));
      expect(noTempBadge, findsNothing);

      // 2. In expanded view:
      // Tap record with temperature to expand it
      await tester.tap(find.byKey(Key('NewRecordHistory_toggle_$recWithTempId')));
      await tester.pumpAndSettle();

      // Expanded temperature badge should now be visible
      final expandedTempBadge = find.byKey(Key('RecordListItem_expandedTemperatureBadge_$recWithTempId'));
      expect(expandedTempBadge, findsOneWidget);
      expect(find.descendant(of: expandedTempBadge, matching: find.text('38,5 °C')), findsOneWidget);
      expect(find.descendant(of: expandedTempBadge, matching: find.byIcon(Icons.thermostat)), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('should render cleanly without overflow on narrow 360x640 mobile viewport',
        (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;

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
        firstName: const Value('Petr'),
        lastName: const Value('Kučera'),
        zzaActionFK: Value(actionId),
      ));

      final recId = await testDb.addRecord(RecordsCompanion(
        title: const Value('Velmi dlouhý název zdravotního záznamu pro otestování zalamování'),
        description: const Value('Dlouhý popis úrazu s mnoha detaily o aplikované léčbě a postupu ošetření pacienta.'),
        dateAndTime: Value(DateTime(2026, 7, 3, 11, 0)),
        participantFK: Value(participantId),
        paramedicFK: Value(paramedicId),
        temperature: const Value(37.25),
      ));

      final participant = MemoryOsoba.basic('Petr', 'Kučera')..id = participantId;

      await tester.pumpWidget(createTestWidget(participant));
      await tester.pumpAndSettle();

      // Compact view: no overflow
      expect(tester.takeException(), isNull);
      expect(find.text('37,25 °C'), findsOneWidget);

      // Expand: no overflow in expanded view either
      await tester.tap(find.byKey(Key('NewRecordHistory_toggle_$recId')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(Key('RecordListItem_expandedTemperatureBadge_$recId')), findsOneWidget);
    });
  });
}
