import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/participant_list_screen.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  late AppDatabase database;

  setUp(() async {
    database = await HardcodedTestSetup.setupTestData();
  });

  tearDown(() async {
    await HardcodedTestSetup.cleanup(database);
  });

  testWidgets('Scenario 15a: Newly registered participant does not appear in list', (tester) async {
    final dbWrapper = DatabaseWrapper.getDatabase();

    await tester.pumpWidget(const MaterialApp(
      home: ParticipantListScreen(),
    ));
    await tester.pumpAndSettle();

    // Verify participant doesn't exist yet
    expect(find.text('TestJan Novák'), findsNothing);

    // Tap Add Button to push registration page
    await tester.tap(find.byKey(const Key('ParticipantList_addButton')));
    await tester.pumpAndSettle();

    // Verify we are on Registration page
    expect(find.text('Registrace Účastníka'), findsOneWidget);

    // Simulate external addition (what the registration page would do)
    await dbWrapper.addOsobaAndReturnId(MemoryOsoba.basic('TestJan', 'Novák'));

    // Pop the registration page back to list screen
    Navigator.pop(tester.element(find.byType(ParticipantRegistrationPage)));
    await tester.pumpAndSettle();

    // Now we are back on ParticipantListScreen
    expect(find.byKey(const Key('ParticipantList_scaffold')), findsOneWidget);

    // Scroll to the participant in the lazy ListView by dragging it up (scrolling down)
    await tester.drag(find.byKey(const Key('ParticipantList_listView')), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('TestJan Novák'), findsOneWidget, reason: 'Participant list should refresh after adding a new participant'); 
  });
}
