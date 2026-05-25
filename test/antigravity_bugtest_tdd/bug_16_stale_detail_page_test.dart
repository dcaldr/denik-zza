import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/participant_detail.dart';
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

  testWidgets('Scenario 16a: Edited name is not reflected on detail page after pop', (tester) async {
    final dbWrapper = DatabaseWrapper.getDatabase();
    final participants = await dbWrapper.getParticipantsByCurrentEvent();
    final participant = participants.first;
    
    final originalJmeno = participant.jmeno;
    final originalPrijmeni = participant.prijmeni;
    const newJmeno = 'UpravenyTestJmeno';
    const newPrijmeni = 'UpravenyTestPrijmeni';

    await tester.pumpWidget(MaterialApp(
      home: ParticipantDetailPage(participant: participant),
    ));
    await tester.pumpAndSettle();

    // Verify initial name
    expect(find.text('$originalJmeno $originalPrijmeni'), findsWidgets);

    // Tap Edit Button
    await tester.tap(find.byKey(const Key('ParticipantDetail_edit_button')));
    await tester.pumpAndSettle();

    // Verify we are on Edit page
    expect(find.textContaining('Upravit účastníka'), findsOneWidget);

    // In Edit page, enter new name
    await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')), newJmeno);
    await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')), newPrijmeni);
    
    // Save
    await tester.tap(find.byKey(const Key('ParticipantEditPage_submit_button')));
    await tester.pumpAndSettle();

    // We should be back on detail page.
    expect(find.byKey(const Key('ParticipantDetail_scroll_list')), findsOneWidget);

    // RED assert
    expect(find.text('$newJmeno $newPrijmeni'), findsOneWidget, reason: 'Participant name should be updated on Detail Page after returning from Edit Page');
  });
}
