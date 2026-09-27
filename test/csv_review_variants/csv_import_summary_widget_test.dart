import 'package:denik_zza/screens2/csv/summary_screen.dart';
import 'package:denik_zza/services/csv_import_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders badges and failure list when result has errors',
      (WidgetTester tester) async {
    final CsvFinalizeResult result = CsvFinalizeResult(
      approvedCount: 3,
      rejectedCount: 1,
      savedRowIndices: <int>[1, 2, 3],
      failures: <CsvFinalizeFailure>[
        CsvFinalizeFailure(originalIndex: 4, message: 'Duplicitní číslo pojištěnce'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CsvImportSummaryScreen(
          result: result,
          importFileLabel: 'test.csv',
        ),
      ),
    );

    expect(find.byKey(const Key('CsvSummary_badge_approved')), findsOneWidget);
    expect(find.byKey(const Key('CsvSummary_badge_rejected')), findsOneWidget);
    expect(find.byKey(const Key('CsvSummary_badge_saved')), findsOneWidget);
    expect(find.byKey(const Key('CsvSummary_badge_failed')), findsOneWidget);
    expect(find.byKey(const Key('CsvSummary_failure_4')), findsOneWidget);
    expect(
      find.text('Soubor: test.csv'),
      findsOneWidget,
    );
    expect(
      find.text('Nepodařilo se uložit některé řádky. Zkontrolujte jejich hlášení:'),
      findsOneWidget,
    );
  });

  testWidgets('shows success message when there are no failures',
      (WidgetTester tester) async {
    final CsvFinalizeResult result = CsvFinalizeResult(
      approvedCount: 2,
      rejectedCount: 0,
      savedRowIndices: <int>[1, 2],
      failures: const <CsvFinalizeFailure>[],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CsvImportSummaryScreen(
          result: result,
          importFileLabel: 'bez_chyb.csv',
        ),
      ),
    );

    expect(find.text('Všechny vybrané řádky byly úspěšně uloženy.'), findsOneWidget);
    expect(find.byKey(const Key('CsvSummary_failure_1')), findsNothing);
  });

  testWidgets('renders all three action buttons conforming to M3 hierarchy without emojis',
      (WidgetTester tester) async {
    final CsvFinalizeResult result = CsvFinalizeResult(
      approvedCount: 2,
      rejectedCount: 0,
      savedRowIndices: const <int>[1, 2],
      failures: const <CsvFinalizeFailure>[],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CsvImportSummaryScreen(
          result: result,
          importFileLabel: 'test.csv',
        ),
      ),
    );

    // Verify button types and semantic keys
    expect(find.byKey(const Key('CsvSummary_action_view_participants')), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);

    expect(find.byKey(const Key('CsvSummary_action_check_restrictions')), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);

    expect(find.byKey(const Key('CsvSummary_action_import_another')), findsOneWidget);
    expect(find.byType(TextButton), findsOneWidget);

    // Verify text labels (clean Czech, no unicode emojis)
    final textWidgets = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').toList();
    for (final text in textWidgets) {
      // Ensure no common unicode emojis appear in text
      expect(text.contains(RegExp(r'[\u{1F300}-\u{1F9FF}\u{2600}-\u{26FF}]', unicode: true)), isFalse);
    }
    expect(find.text('Přejít na seznam účastníků'), findsOneWidget);
    expect(find.text('Zkontrolovat účastníky a omezení'), findsOneWidget);
    expect(find.text('Importovat další soubor CSV'), findsOneWidget);
  });

  testWidgets('view participants button pops with finalize result',
      (WidgetTester tester) async {
    final CsvFinalizeResult result = CsvFinalizeResult(
      approvedCount: 5,
      rejectedCount: 0,
      savedRowIndices: const <int>[1, 2, 3, 4, 5],
      failures: const <CsvFinalizeFailure>[],
    );

    CsvFinalizeResult? returnedResult;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    returnedResult = await Navigator.of(context).push<CsvFinalizeResult?>(
                      MaterialPageRoute<CsvFinalizeResult?>(
                        builder: (BuildContext context) => CsvImportSummaryScreen(
                          result: result,
                          importFileLabel: 'flow.csv',
                        ),
                      ),
                    );
                  },
                  child: const Text('Start flow'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Start flow'));
    await tester.pumpAndSettle();
    expect(find.byType(CsvImportSummaryScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('CsvSummary_action_view_participants')));
    await tester.pumpAndSettle();

    expect(find.byType(CsvImportSummaryScreen), findsNothing);
    expect(returnedResult, equals(result));
    expect(returnedResult!.savedCount, 5);
  });

  testWidgets('import another button replaces route with fresh CsvImportScreen',
      (WidgetTester tester) async {
    final CsvFinalizeResult result = CsvFinalizeResult(
      approvedCount: 1,
      rejectedCount: 0,
      savedRowIndices: const <int>[1],
      failures: const <CsvFinalizeFailure>[],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CsvImportSummaryScreen(
          result: result,
          importFileLabel: 'flow.csv',
        ),
      ),
    );

    expect(find.byType(CsvImportSummaryScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('CsvSummary_action_import_another')));
    await tester.pumpAndSettle();

    expect(find.byType(CsvImportSummaryScreen), findsNothing);
    expect(find.text('Vyberte soubor CSV pro import účastníků.'), findsOneWidget);
  });

  testWidgets('check restrictions button pushes ParticipantListScreen',
      (WidgetTester tester) async {
    final CsvFinalizeResult result = CsvFinalizeResult(
      approvedCount: 1,
      rejectedCount: 0,
      savedRowIndices: const <int>[1],
      failures: const <CsvFinalizeFailure>[],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CsvImportSummaryScreen(
          result: result,
          importFileLabel: 'flow.csv',
        ),
      ),
    );

    expect(find.byType(CsvImportSummaryScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('CsvSummary_action_check_restrictions')));
    await tester.pumpAndSettle();

    expect(find.text('Seznam účastníků'), findsOneWidget);
  });
}
