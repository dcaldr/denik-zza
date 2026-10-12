import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../setup_templates/hardcoded_setup.dart';

void main() {
  setUp(() async {
    await HardcodedTestSetup.setupTestData();
    await ZzaAppConfig.initialize();
  });

  Future<MemoryAction> createEmptyEvent() async {
    final db = DatabaseWrapper.getDatabase();
    final now = DateTime.now();
    final emptyEvent = MemoryAction(
      idAkce: -1,
      nadpis: 'Akce pro F1 test ${now.microsecondsSinceEpoch}',
      popis: 'Testovací akce',
      odkdy: now,
      dokdy: now.add(const Duration(days: 7)),
    );
    await db.addEvent(emptyEvent);
    final allEvents = await db.getAllZzaActions();
    final created = allEvents.firstWhere((e) => e.nadpis == emptyEvent.nadpis);
    await db.updateCurrentEvent(created.idAkce);
    return created;
  }

  group('F1: EventDetail auto-refresh upon return from registration', () {
    testWidgets(
      'reloads participant count and roster when returning from ParticipantRegistrationPage',
      (WidgetTester tester) async {
        final event = await createEmptyEvent();

        await tester.pumpWidget(
          MaterialApp(
            home: ActionDetail(action: event),
          ),
        );
        await tester.pumpAndSettle();

        // Initially 0 participants in empty state
        expect(find.byKey(const Key('EventDetail_emptyParticipants')), findsOneWidget);
        expect(find.text('Počet účastníků: 0'), findsOneWidget);

        // Tap Add Participant button
        final addBtn = find.byKey(const Key('EventDetail_empty_addParticipantButton'));
        expect(addBtn, findsOneWidget);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        // We are on ParticipantRegistrationPage
        expect(find.text('Registrace Účastníka'), findsOneWidget);

        // Fill required fields
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')),
          'Adam',
        );
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')),
          'Novák',
        );
        await tester.enterText(
          find.byKey(const Key('ParticipantRegistrationForm_cisloPojisteni_input')),
          '050101/1234',
        );
        await tester.pumpAndSettle();

        // Submit form (saves participant into current event DB)
        final submitBtn = find.text('Registrovat');
        expect(submitBtn, findsOneWidget);
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        // Form clears on success, success banner appears
        expect(find.textContaining('Adam Novák byl úspěšně přidán'), findsOneWidget);

        // Tap back button to return to EventDetail
        final backBtn = find.byKey(const Key('ParticipantRegistrationPage_back_button'));
        await tester.tap(backBtn);
        await tester.pumpAndSettle();

        // Back on EventDetail: participant count must be updated to 1
        expect(find.text('Počet účastníků: 1'), findsOneWidget);
        expect(find.text('Adam Novák'), findsOneWidget);
        expect(find.byKey(const Key('EventDetail_emptyParticipants')), findsNothing);
      },
    );
  });
}
