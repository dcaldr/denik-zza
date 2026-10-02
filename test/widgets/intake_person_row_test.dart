import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/widgets/intake_person_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../utils/base_test_widget.dart';

void main() {
  group('IntakePersonRow Widget Tests', () {
    testWidgets('Arrival progress badge is hidden when availablePersons is empty',
        (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: IntakePersonRow(
            onPersonSelected: (_) {},
            onRefresh: () {},
            availablePersons: const [],
          ),
        ),
      );

      expect(
        find.byKey(const Key('IntakePersonRow_arrival_progress_badge')),
        findsNothing,
      );
    });

    testWidgets(
        'Arrival progress badge renders with text "Přišlo: 2 / 3" when availablePersons has 3 participants (2 arrived, 1 not)',
        (tester) async {
      final p1 = MemoryOsoba.basic('Jan', 'Novak')..prisel = true;
      final p2 = MemoryOsoba.basic('Petr', 'Svoboda')..prisel = true;
      final p3 = MemoryOsoba.basic('Eva', 'Dvorakova')..prisel = false;

      await tester.pumpWidget(
        BaseTestWidget(
          child: IntakePersonRow(
            onPersonSelected: (_) {},
            onRefresh: () {},
            availablePersons: [p1, p2, p3],
          ),
        ),
      );

      final badgeFinder =
          find.byKey(const Key('IntakePersonRow_arrival_progress_badge'));
      expect(badgeFinder, findsOneWidget);
      expect(
        find.descendant(
          of: badgeFinder,
          matching: find.text('Přišlo: 2 / 3'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'Arrival progress badge renders compact count "2 / 3" on mobile screen width',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        BaseTestWidget(
          child: IntakePersonRow(
            onPersonSelected: (_) {},
            onRefresh: () {},
            availablePersons: const [],
            arrivedCount: 2,
            totalCount: 3,
          ),
        ),
      );

      final badgeFinder =
          find.byKey(const Key('IntakePersonRow_arrival_progress_badge'));
      expect(badgeFinder, findsOneWidget);
      expect(
        find.descendant(
          of: badgeFinder,
          matching: find.text('2 / 3'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'Arrival progress badge respects explicit arrivedCount and totalCount parameters',
        (tester) async {
      await tester.pumpWidget(
        BaseTestWidget(
          child: IntakePersonRow(
            onPersonSelected: (_) {},
            onRefresh: () {},
            availablePersons: const [],
            arrivedCount: 5,
            totalCount: 10,
          ),
        ),
      );

      final badgeFinder =
          find.byKey(const Key('IntakePersonRow_arrival_progress_badge'));
      expect(badgeFinder, findsOneWidget);
      expect(
        find.descendant(
          of: badgeFinder,
          matching: find.text('Přišlo: 5 / 10'),
        ),
        findsOneWidget,
      );
    });
  });
}
