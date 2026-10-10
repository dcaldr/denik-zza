import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/new_record/new_record_page_dialogs.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_bottom_sheet.dart';
import '../utils/base_test_widget.dart';

void main() {
  group('NewRecordPageDialogs', () {
    group('showBirthdateInfo', () {
      testWidgets('renders formatted Czech date and pops when closed',
          (tester) async {
        await tester.pumpWidget(
          BaseTestWidget(
            child: Builder(
              builder: (context) => FilledButton(
                key: const Key('trigger_button'),
                onPressed: () {
                  NewRecordPageDialogs.showBirthdateInfo(
                    context: context,
                    birthDate: DateTime(2026, 7, 15),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('trigger_button')));
        await tester.pumpAndSettle();

        expect(find.text('Datum narození'), findsOneWidget);
        expect(find.text('15. července 2026'), findsOneWidget);
        expect(
          find.byKey(const Key('NewRecordPage_birthdate_dialog_close')),
          findsOneWidget,
        );

        await tester
            .tap(find.byKey(const Key('NewRecordPage_birthdate_dialog_close')));
        await tester.pumpAndSettle();

        expect(find.text('Datum narození'), findsNothing);
      });
    });

    group('confirmParticipantChange', () {
      testWidgets('returns false when cancel button is tapped', (tester) async {
        bool? dialogResult;

        await tester.pumpWidget(
          BaseTestWidget(
            child: Builder(
              builder: (context) => FilledButton(
                key: const Key('trigger_button'),
                onPressed: () async {
                  dialogResult =
                      await NewRecordPageDialogs.confirmParticipantChange(
                          context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('trigger_button')));
        await tester.pumpAndSettle();

        expect(find.text('Změnit účastníka?'), findsOneWidget);
        expect(
          find.text('Změnou účastníka se ztratí neuložené změny v formuláři. '
              'Chcete pokračovat?'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('dialog_cancel_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('dialog_cancel_button')));
        await tester.pumpAndSettle();

        expect(dialogResult, isFalse);
        expect(find.text('Změnit účastníka?'), findsNothing);
      });

      testWidgets('returns true when confirm button is tapped', (tester) async {
        bool? dialogResult;

        await tester.pumpWidget(
          BaseTestWidget(
            child: Builder(
              builder: (context) => FilledButton(
                key: const Key('trigger_button'),
                onPressed: () async {
                  dialogResult =
                      await NewRecordPageDialogs.confirmParticipantChange(
                          context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('trigger_button')));
        await tester.pumpAndSettle();

        expect(find.text('Změnit účastníka?'), findsOneWidget);
        expect(find.byKey(const Key('dialog_confirm_button')), findsOneWidget);

        await tester.tap(find.byKey(const Key('dialog_confirm_button')));
        await tester.pumpAndSettle();

        expect(dialogResult, isTrue);
        expect(find.text('Změnit účastníka?'), findsNothing);
      });
    });

    group('showZpusobilostDocument', () {
      testWidgets('shows warning dialog when file path is null or empty',
          (tester) async {
        await tester.pumpWidget(
          BaseTestWidget(
            child: Builder(
              builder: (context) => FilledButton(
                key: const Key('trigger_button'),
                onPressed: () {
                  NewRecordPageDialogs.showZpusobilostDocument(
                    context: context,
                    filePath: null,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('trigger_button')));
        await tester.pumpAndSettle();

        expect(find.text('Chybí dokument'), findsOneWidget);
        expect(
          find.text(
              'Pro tohoto účastníka není k dispozici dokument způsobilosti.'),
          findsOneWidget,
        );

        await tester.tap(
            find.byKey(const Key('NewRecordPage_zpusobilost_missing_close')));
        await tester.pumpAndSettle();

        expect(find.text('Chybí dokument'), findsNothing);
      });
    });
  });

  group('NewRecordHealthBottomSheet', () {
    Widget buildTestChip(
      NewRecordHealthSectionData data,
      String text,
      int maxChars,
    ) {
      return Chip(
        avatar: Icon(data.icon, color: data.iconColor),
        label: Text(text),
        backgroundColor: data.backgroundColor,
      );
    }

    testWidgets('renders header and chip items when sections have data',
        (tester) async {
      const sections = [
        NewRecordHealthSectionData(
          label: 'Alergie',
          icon: Icons.warning_amber,
          iconColor: Colors.red,
          backgroundColor: Colors.redAccent,
          items: ['Pyl', 'Arašídy'],
        ),
        NewRecordHealthSectionData(
          label: 'Léky',
          icon: Icons.medication,
          iconColor: Colors.blue,
          backgroundColor: Colors.blueAccent,
          items: ['Paralen 500mg'],
        ),
      ];

      await tester.pumpWidget(
        BaseTestWidget(
          child: NewRecordHealthBottomSheet(
            sections: sections,
            buildChip: buildTestChip,
          ),
        ),
      );

      expect(find.text('Zdravotní údaje'), findsOneWidget);
      expect(find.text('Alergie'), findsOneWidget);
      expect(find.text('Pyl'), findsOneWidget);
      expect(find.text('Arašídy'), findsOneWidget);
      expect(find.text('Léky'), findsOneWidget);
      expect(find.text('Paralen 500mg'), findsOneWidget);
      expect(find.text('Nejsou zadány žádné údaje.'), findsNothing);
    });

    testWidgets('renders empty placeholder when sections have no items',
        (tester) async {
      const emptySections = [
        NewRecordHealthSectionData(
          label: 'Alergie',
          icon: Icons.warning_amber,
          iconColor: Colors.red,
          backgroundColor: Colors.redAccent,
          items: [],
        ),
        NewRecordHealthSectionData(
          label: 'Omezení',
          icon: Icons.block,
          iconColor: Colors.orange,
          backgroundColor: Colors.orangeAccent,
          items: [],
        ),
      ];

      await tester.pumpWidget(
        BaseTestWidget(
          child: NewRecordHealthBottomSheet(
            sections: emptySections,
            buildChip: buildTestChip,
          ),
        ),
      );

      expect(find.text('Zdravotní údaje'), findsOneWidget);
      expect(find.text('Nejsou zadány žádné údaje.'), findsOneWidget);
      expect(find.text('Alergie'), findsNothing);
      expect(find.text('Omezení'), findsNothing);
    });

    testWidgets('renders Dialog and SelectionArea on desktop without truncating text over 50 chars',
        (tester) async {
      const longText =
          'Alergie na latex (používat nitrilové rukavice a náplasti bez kaučuku)';
      const sections = [
        NewRecordHealthSectionData(
          label: 'Alergie',
          icon: Icons.warning_amber,
          iconColor: Colors.red,
          backgroundColor: Colors.redAccent,
          items: [longText],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => NewRecordHealthBottomSheet.show(
                  context,
                  sections: sections,
                  isDesktop: true,
                  buildChip: (data, text, maxChars) => Chip(
                    label: Text(text),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Should open as Dialog on desktop (not BottomSheet)
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(SelectionArea), findsOneWidget);

      // Text should NOT be cut off at 50 chars
      expect(find.text(longText), findsOneWidget);
    });
  });
}
