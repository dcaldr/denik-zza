import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_badges.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_info.dart';

void main() {
  Widget buildTestWidget({
    required Widget child,
    Size surfaceSize = const Size(1024, 768),
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: surfaceSize.width,
            height: surfaceSize.height,
            child: child,
          ),
        ),
      ),
    );
  }

  group('F3: NewRecordHealthInfo comprehensive scenarios', () {
    testWidgets('Scenario 1: empty state renders "Bez omezení" on desktop and hidden on mobile',
        (tester) async {
      // Desktop
      await tester.pumpWidget(
        buildTestWidget(
          child: const NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: [],
            lekyList: [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('NewRecordPage_health_all_clear')), findsOneWidget);
      expect(find.text('Bez omezení'), findsOneWidget);

      // Mobile
      await tester.pumpWidget(
        buildTestWidget(
          child: const NewRecordHealthInfo(
            isNarrow: true,
            omezeniList: [],
            lekyList: [],
          ),
          surfaceSize: const Size(400, 700),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('NewRecordPage_health_all_clear')), findsNothing);
      expect(find.byType(NewRecordHealthBadges), findsNothing);
    });

    testWidgets('Scenario 2: few items render all chips on desktop without "+X" button',
        (tester) async {
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 2, omezeni: 'Pyl'),
        MemoryOmezeni(id: 2, typOmezeni: 1, omezeni: 'Plavání'),
      ];
      final leky = [
        MemoryLek.fullNamed(id: 1, idOsoby: 1, nazev: 'Paralen', popisDavkovani: '1-0-1'),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: omezeni,
            lekyList: leky,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pyl'), findsOneWidget);
      expect(find.text('Plavání'), findsOneWidget);
      expect(find.text('Paralen'), findsOneWidget);
      expect(find.byKey(const Key('NewRecordPage_health_info_toggle')), findsNothing);
    });

    testWidgets('Scenario 3: overflow items (10 items) render max 3 chips + "+7 dalších" button',
        (tester) async {
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 2, omezeni: 'Alergie 1'),
        MemoryOmezeni(id: 2, typOmezeni: 2, omezeni: 'Alergie 2'),
        MemoryOmezeni(id: 3, typOmezeni: 2, omezeni: 'Alergie 3'),
        MemoryOmezeni(id: 4, typOmezeni: 1, omezeni: 'Omezení 1'),
        MemoryOmezeni(id: 5, typOmezeni: 1, omezeni: 'Omezení 2'),
        MemoryOmezeni(id: 6, typOmezeni: 1, omezeni: 'Omezení 3'),
      ];
      final leky = [
        MemoryLek.fullNamed(id: 1, idOsoby: 1, nazev: 'Lék 1'),
        MemoryLek.fullNamed(id: 2, idOsoby: 1, nazev: 'Lék 2'),
        MemoryLek.fullNamed(id: 3, idOsoby: 1, nazev: 'Lék 3'),
        MemoryLek.fullNamed(id: 4, idOsoby: 1, nazev: 'Lék 4'),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: omezeni,
            lekyList: leky,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Top 3 items should be visible
      expect(find.text('Alergie 1'), findsOneWidget);
      expect(find.text('Alergie 2'), findsOneWidget);
      expect(find.text('Alergie 3'), findsOneWidget);

      // Remaining 7 items hidden behind the button
      expect(find.byKey(const Key('NewRecordPage_health_info_toggle')), findsOneWidget);
      expect(find.text('+7 dalších'), findsOneWidget);
      expect(find.text('Omezení 1'), findsNothing);
    });

    testWidgets('Scenario 4: clinical safety prioritization puts allergies first',
        (tester) async {
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 1, omezeni: 'Nesmí běhat'),
        MemoryOmezeni(id: 2, typOmezeni: 2, omezeni: 'Penicilin'),
      ];
      final leky = [
        MemoryLek.fullNamed(id: 1, idOsoby: 1, nazev: 'Kapky do očí'),
        MemoryLek.fullNamed(id: 2, idOsoby: 1, nazev: 'Inhalátor'),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: omezeni,
            lekyList: leky,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Allergy must be present in the 3 visible slots
      expect(find.text('Penicilin'), findsOneWidget);
      expect(find.text('Nesmí běhat'), findsOneWidget);
      expect(find.text('Kapky do očí'), findsOneWidget);
      // Inhalátor is item 4, so it should be hidden behind +1
      expect(find.text('+1 dalších'), findsOneWidget);
      expect(find.text('Inhalátor'), findsNothing);
    });

    testWidgets('Scenario 5: clicking "+X dalších" opens modal with all sections and items',
        (tester) async {
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 2, omezeni: 'Pyl'),
        MemoryOmezeni(id: 2, typOmezeni: 1, omezeni: 'Dieta'),
      ];
      final leky = [
        MemoryLek.fullNamed(id: 1, idOsoby: 1, nazev: 'Lék A'),
        MemoryLek.fullNamed(id: 2, idOsoby: 1, nazev: 'Lék B'),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: omezeni,
            lekyList: leky,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap the +1 button
      await tester.tap(find.byKey(const Key('NewRecordPage_health_info_toggle')));
      await tester.pumpAndSettle();

      // Modal content should now be visible
      expect(find.text('Zdravotní údaje'), findsOneWidget);
      expect(find.text('Alergie'), findsOneWidget);
      expect(find.text('Pyl'), findsWidgets);
      expect(find.text('Omezení'), findsOneWidget);
      expect(find.text('Dieta'), findsWidgets);
      expect(find.text('Léky'), findsOneWidget);
      expect(find.text('Lék A'), findsWidgets);
      expect(find.text('Lék B'), findsOneWidget);

      // Close button closes the modal
      expect(find.byKey(const Key('HealthDetailsModal_close_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('HealthDetailsModal_close_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('HealthDetailsModal_close_button')), findsNothing);
    });

    testWidgets('Scenario 6: extreme count (30 items) on limited height does not cause RenderFlex overflow',
        (tester) async {
      // 10 allergies, 10 restrictions, 10 meds
      final omezeni = <MemoryOmezeni>[
        for (int i = 1; i <= 10; i++)
          MemoryOmezeni(id: i, typOmezeni: 2, omezeni: 'Alergie $i'),
        for (int i = 11; i <= 20; i++)
          MemoryOmezeni(id: i, typOmezeni: 1, omezeni: 'Omezení ${i - 10}'),
      ];
      final leky = <MemoryLek>[
        for (int i = 1; i <= 10; i++)
          MemoryLek.fullNamed(id: i, idOsoby: 1, nazev: 'Lék $i s velmi dlouhým názvem pro zkoušku'),
      ];

      // Small viewport: 800x500
      tester.view.physicalSize = const Size(800, 500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: omezeni,
            lekyList: leky,
          ),
          surfaceSize: const Size(800, 500),
        ),
      );
      await tester.pumpAndSettle();

      // Header preview shows 3 chips + button
      expect(find.byKey(const Key('NewRecordPage_health_info_toggle')), findsOneWidget);
      expect(find.text('+27 dalších'), findsOneWidget);

      // Open the modal
      await tester.tap(find.byKey(const Key('NewRecordPage_health_info_toggle')));
      await tester.pumpAndSettle();

      // Zero exceptions!
      expect(tester.takeException(), isNull);
      expect(find.text('Zdravotní údaje'), findsOneWidget);
    });

    testWidgets('Scenario 7: mobile layout renders compact badges and tap opens modal',
        (tester) async {
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 2, omezeni: 'Pyl'),
        MemoryOmezeni(id: 2, typOmezeni: 1, omezeni: 'Omezení'),
      ];
      final leky = [
        MemoryLek.fullNamed(id: 1, idOsoby: 1, nazev: 'Paralen'),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: true,
            omezeniList: omezeni,
            lekyList: leky,
          ),
          surfaceSize: const Size(360, 640),
        ),
      );
      await tester.pumpAndSettle();

      // Text chips must NOT be visible on mobile
      expect(find.text('Pyl'), findsNothing);
      expect(find.text('Omezení'), findsNothing);
      expect(find.text('Paralen'), findsNothing);

      // Compact badges must be visible
      expect(find.byType(NewRecordHealthBadges), findsOneWidget);

      // Tapping badge opens modal
      await tester.tap(find.byKey(const Key('NewRecordPage_health_badges')));
      await tester.pumpAndSettle();

      expect(find.text('Zdravotní údaje'), findsOneWidget);
      expect(find.text('Pyl'), findsOneWidget);
      expect(find.text('Paralen'), findsOneWidget);
    });

    testWidgets('Scenario 8: long health item renders tooltip with full text while chip text is truncated',
        (tester) async {
      const fullText = 'Alergie na včelí bodnutí - nosí EpiPen v batohu';
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 2, omezeni: fullText),
      ];

      await tester.pumpWidget(
        buildTestWidget(
          child: NewRecordHealthInfo(
            isNarrow: false,
            omezeniList: omezeni,
            lekyList: const [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Chip text is truncated with ...
      expect(find.textContaining('...'), findsOneWidget);
      expect(find.text(fullText), findsNothing);

      // Tooltip contains full untruncated text
      final tooltipFinder = find.byWidgetPredicate(
        (widget) => widget is Tooltip && widget.message == fullText,
      );
      expect(tooltipFinder, findsOneWidget);
    });
  });
}
