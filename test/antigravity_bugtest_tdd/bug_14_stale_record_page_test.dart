import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    database = await HardcodedTestSetup.setupTestData();
  });

  tearDown(() async {
    await HardcodedTestSetup.cleanup(database);
  });

  testWidgets('Bug #14: NewRecordPage Stale State on Edit Return', (WidgetTester tester) async {
    final dbWrapper = DatabaseWrapper.getDatabase();
    final participants = await dbWrapper.getParticipantsByCurrentEvent();
    final participant = participants.first;
    
    const originalNote = 'Original note';
    const updatedNote = 'Updated note';
    
    participant.poznamka = originalNote;
    await dbWrapper.updateParticipant(osoba: participant);
    
    await tester.pumpWidget(
      MaterialApp(
        home: NewRecordPage(participant: participant),
      ),
    );
    await tester.pumpAndSettle();

    // Verify original note is displayed
    final inputFinder = find.byKey(const Key('NewRecordPage_poznamka_input'));
    if (inputFinder.evaluate().isNotEmpty) {
      final field = tester.widget<TextFormField>(inputFinder);
      expect(field.controller?.text, originalNote);
    } else {
      final tooltipFinder = find.byType(Tooltip);
      final tooltips = tester.widgetList<Tooltip>(tooltipFinder);
      final poznamkaTooltip = tooltips.firstWhere((t) => t.message?.contains('Poznámka:') == true);
      expect(poznamkaTooltip.message, contains(originalNote));
    }

    // Navigate to edit page
    final headerFinder = find.byKey(const Key('NewRecordPage_participant_header'));
    expect(headerFinder, findsOneWidget, reason: 'Participant header should be visible');
    await tester.tap(headerFinder);
    await tester.pumpAndSettle();

    // Verify we are on edit page
    expect(find.text('Zrušit'), findsOneWidget);

    // Update DB behind the scenes
    participant.poznamka = updatedNote;
    await dbWrapper.updateParticipant(osoba: participant);

    // Pop back to NewRecordPage
    await tester.tap(find.text('Zrušit'));
    await tester.pumpAndSettle();

    // Assert (RED): Note text on NewRecordPage should be 'Updated note'
    // RED reality: Still shows 'Original note' because the page never reloads.
    if (inputFinder.evaluate().isNotEmpty) {
      final returnedField = tester.widget<TextFormField>(find.byKey(const Key('NewRecordPage_poznamka_input')));
      expect(returnedField.controller?.text, updatedNote, reason: "Expected: <$updatedNote> Actual: <$originalNote>");
    } else {
      final tooltips = tester.widgetList<Tooltip>(find.byType(Tooltip));
      final poznamkaTooltip = tooltips.firstWhere((t) => t.message?.contains('Poznámka:') == true);
      expect(poznamkaTooltip.message, contains(updatedNote), reason: "Expected: <$updatedNote> Actual: <$originalNote>");
    }
  });
}
