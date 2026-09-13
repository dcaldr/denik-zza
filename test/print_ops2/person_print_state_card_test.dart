import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/models/person_print_state.dart';
import 'package:denik_zza/print_ops2/widgets/person_print_state_card.dart';
import 'package:denik_zza/print_ops2/widgets/record_print_toggle_row.dart';
import '../utils/base_test_widget.dart';

MemoryOsoba _person(int id, {String name = 'Jan', String surname = 'Novak'}) {
  final p = MemoryOsoba.basic(name, surname);
  p.id = id;
  p.wasPrinted = false;
  return p;
}

MemoryZaznam _record(int id, {int patientId = 1, String? title, bool printed = false}) {
  final r = MemoryZaznam(title, 'desc', null, id, -1, patientId);
  r.isPrinted = printed;
  r.casZaznamu = DateTime(2025, 6, 15, 10, 30);
  return r;
}

PersonPrintState _state({
  int personId = 1,
  int recordCount = 2,
  bool appendPossible = true,
  bool hasSequenceIssue = false,
  bool personPrinted = false,
  List<bool>? printedFlags,
}) {
  final p = _person(personId)..wasPrinted = personPrinted;
  final records = List.generate(
    recordCount,
    (i) => _record(
      i + 10,
      patientId: personId,
      title: 'Record $i',
      printed: printedFlags?[i] ?? false,
    ),
  );
  return PersonPrintState(
    person: p,
    records: records,
    appendPossible: appendPossible,
    hasSequenceIssue: hasSequenceIssue,
  );
}

void main() {
  group('PersonPrintStateCard', () {
    testWidgets('renders person name via key', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(personId: 42),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      expect(find.byKey(const Key('PrintState_person_42')), findsOneWidget);
    });

    testWidgets('person badge toggle fires callback', (tester) async {
      int? toggledId;
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(personId: 5),
          onTogglePersonPrinted: (id) => toggledId = id,
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_personBadge_toggle')));
      expect(toggledId, 5);
    });

    testWidgets('expand shows records list and bulk actions', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 3),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      // Before expand: no records list
      expect(find.byKey(const Key('PersonCard_records_1')), findsNothing);

      // Tap header to expand
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      // After expand: records list and bulk actions visible
      expect(find.byKey(const Key('PersonCard_records_1')), findsOneWidget);
      expect(find.byKey(const Key('PrintState_markAll')), findsOneWidget);
      expect(find.byKey(const Key('PrintState_resetAll')), findsOneWidget);
    });

    testWidgets('expanded card shows record toggle rows with correct keys', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('PrintState_record_10')), findsOneWidget);
      expect(find.byKey(const Key('PrintState_record_11')), findsOneWidget);
    });

    testWidgets('record toggle fires onToggleRecordPrinted', (tester) async {
      int? personId;
      int? recordId;
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2, personPrinted: true),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (pid, rid) {
            personId = pid;
            recordId = rid;
          },
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      final recordBadge = find.descendant(
        of: find.byKey(const Key('PrintState_record_10')),
        matching: find.byKey(const Key('PrintStateManagement_toggle_badge')),
      );
      await tester.tap(recordBadge);
      expect(personId, 1);
      expect(recordId, 10);
    });

    testWidgets('record toggle blocked when person header not printed', (tester) async {
      int? personId;
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2, personPrinted: false),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (pid, _) => personId = pid,
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      final recordBadge = find.descendant(
        of: find.byKey(const Key('PrintState_record_10')),
        matching: find.byKey(const Key('PrintStateManagement_toggle_badge')),
      );
      await tester.tap(recordBadge);
      expect(personId, isNull);
      expect(find.byIcon(Icons.block), findsAtLeast(1));
    });

    testWidgets('markAll fires onMarkAllPrinted', (tester) async {
      int? pid;
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (id) => pid = id,
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('PrintState_markAll')));
      expect(pid, 1);
    });

    testWidgets('resetAll fires onResetAll', (tester) async {
      int? pid;
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2, printedFlags: [true, false]),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (id) => pid = id,
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('PrintState_resetAll')));
      expect(pid, 1);
    });

    testWidgets('sequence issue shows warning banner', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 1, hasSequenceIssue: true),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.warning_amber_rounded), findsAtLeast(1));
    });

    testWidgets('all printed: markAll disabled, resetAll enabled', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2, printedFlags: [true, true], personPrinted: true),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      final markAll = tester.widget<TextButton>(find.byKey(const Key('PrintState_markAll')));
      final resetAll = tester.widget<TextButton>(find.byKey(const Key('PrintState_resetAll')));
      expect(markAll.onPressed, isNull);
      expect(resetAll.onPressed, isNotNull);
    });

    testWidgets('none printed: markAll enabled, resetAll disabled', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PersonPrintStateCard(
          state: _state(recordCount: 2, printedFlags: [false, false], personPrinted: false),
          onTogglePersonPrinted: (_) {},
          onToggleRecordPrinted: (_, __) {},
          onMarkAllPrinted: (_) {},
          onResetAll: (_) {},
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintState_person_1')));
      await tester.pumpAndSettle();

      final markAll = tester.widget<TextButton>(find.byKey(const Key('PrintState_markAll')));
      final resetAll = tester.widget<TextButton>(find.byKey(const Key('PrintState_resetAll')));
      expect(markAll.onPressed, isNotNull);
      expect(resetAll.onPressed, isNull);
    });
  });

  group('RecordPrintToggleRow', () {
    testWidgets('renders record with toggle badge', (tester) async {
      final record = _record(100, title: 'TestRecord');
      await tester.pumpWidget(BaseTestWidget(
        child: RecordPrintToggleRow(
          record: record,
          onToggle: () {},
        ),
      ));
      expect(find.byType(RecordPrintToggleRow), findsOneWidget);
      expect(find.byKey(const Key('PrintStateManagement_toggle_badge')), findsOneWidget);
    });

    testWidgets('toggle badge fires onToggle when enabled', (tester) async {
      var tapped = false;
      final record = _record(100, title: 'TestRecord');
      await tester.pumpWidget(BaseTestWidget(
        child: RecordPrintToggleRow(
          record: record,
          onToggle: () => tapped = true,
        ),
      ));
      await tester.tap(find.byKey(const Key('PrintStateManagement_toggle_badge')));
      expect(tapped, true);
    });

    testWidgets('unprintable record shows block icon', (tester) async {
      final record = _record(100, title: 'Blocked', printed: false);
      await tester.pumpWidget(BaseTestWidget(
        child: RecordPrintToggleRow(
          record: record,
          canMarkPrinted: false,
          onToggle: () {},
        ),
      ));
      expect(find.byIcon(Icons.block), findsOneWidget);
    });

    testWidgets('cascade shows warning icon', (tester) async {
      final record = _record(100, title: 'Cascade', printed: true);
      await tester.pumpWidget(BaseTestWidget(
        child: RecordPrintToggleRow(
          record: record,
          cascadeCount: 3,
          onToggle: () {},
        ),
      ));
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });
  });
}
