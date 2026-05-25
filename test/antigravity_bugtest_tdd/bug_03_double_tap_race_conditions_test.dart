import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import '../setup_templates/hardcoded_setup.dart';
import '../antigravity_tools_tdd/failing_db_wrapper.dart';

class DelayedDbWrapper extends FailingDbWrapper {
  final Duration delay;
  DelayedDbWrapper(super.real, {this.delay = const Duration(milliseconds: 100)});

  @override
  Future<bool> addZaznam(MemoryZaznam zaznam) async {
    print('DEBUG DelayedDbWrapper: addZaznam called for ${zaznam.nazev}');
    await Future.delayed(delay);
    final res = await super.addZaznam(zaznam);
    print('DEBUG DelayedDbWrapper: addZaznam finished, result = $res');
    return res;
  }

  @override
  Future<int?> addOsobaAndReturnId(MemoryOsoba osoba) async {
    print('DEBUG DelayedDbWrapper: addOsobaAndReturnId called for ${osoba.jmeno}');
    await Future.delayed(delay);
    final res = await super.addOsobaAndReturnId(osoba);
    print('DEBUG DelayedDbWrapper: addOsobaAndReturnId finished, result = $res');
    return res;
  }
}

void main() {
  group('Bug #3: Double-Tap UI Race Conditions', () {
    setUp(() async {
      DatabaseWrapper.setTestMode();
      await HardcodedTestSetup.setupTestData();
    });

    tearDown(() async {
      final db = DatabaseWrapper.getDatabase();
      await db.close();
    });

    testWidgets('Scenario 3a: Registration form — two rapid taps create two participants', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final realDb = DatabaseWrapper.getDatabase();
      final delayedDb = DelayedDbWrapper(realDb);
      DatabaseWrapper.useTestDatabaseInterface(delayedDb);

      await tester.pumpWidget(const MaterialApp(
        home: ParticipantRegistrationPage(),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')), 'TestJan');
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')), 'Novák');
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_datumNarozeni_input')), '01.01.2000');
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const Key('ParticipantRegistrationPage_submit_button'));
      expect(saveButton, findsOneWidget);

      await tester.tap(saveButton);
      await tester.tap(saveButton);

      await tester.pumpAndSettle();
      tester.takeException();

      final allParticipants = await realDb.getParticipantsByCurrentEvent();
      final added = allParticipants.where((p) => p.jmeno == 'TestJan' && p.prijmeni == 'Novák').toList();

      expect(added.length, 1, reason: 'Rapid double-tap should only create 1 participant. Current behavior creates 2.');
    });

    testWidgets('Scenario 3b: New record page — two rapid taps create two records', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final realDb = DatabaseWrapper.getDatabase();
      final delayedDb = DelayedDbWrapper(realDb);
      DatabaseWrapper.useTestDatabaseInterface(delayedDb);

      final allParticipants = await realDb.getParticipantsByCurrentEvent();
      final person = allParticipants.first;

      await tester.pumpWidget(MaterialApp(
        home: NewRecordPage(participant: person),
      ));
      await tester.pumpAndSettle();

      final titleField = find.byKey(const Key('NewRecordPage_title_input'));
      await tester.tap(titleField);
      await tester.pumpAndSettle();
      await tester.enterText(titleField, 'Bolest');
      await tester.pumpAndSettle();

      final descField = find.byKey(const Key('NewRecordPage_description_input'));
      await tester.tap(descField);
      await tester.pumpAndSettle();
      await tester.enterText(descField, 'Bolest hlavy');
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const Key('NewRecordPage_save_button'));
      expect(saveButton, findsOneWidget);

      await tester.tap(saveButton);
      await tester.tap(saveButton);

      await tester.pumpAndSettle();
      tester.takeException();

      final allRecords = await realDb.getRecordsByParticipantID(person.id);
      final added = allRecords.where((r) => r.nazev == 'Bolest' && r.popis?.trim() == 'Bolest hlavy').toList();

      expect(added.length, 1, reason: 'Rapid double-tap should only create 1 record. Current behavior creates 2.');
    });

    testWidgets('Scenario 3c: Single tap works correctly (GREEN baseline)', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final realDb = DatabaseWrapper.getDatabase();
      final delayedDb = DelayedDbWrapper(realDb);
      DatabaseWrapper.useTestDatabaseInterface(delayedDb);

      await tester.pumpWidget(const MaterialApp(
        home: ParticipantRegistrationPage(),
      ));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_jmeno_input')), 'TestJanSingle');
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_prijmeni_input')), 'Novák');
      await tester.enterText(find.byKey(const Key('ParticipantRegistrationForm_datumNarozeni_input')), '01.01.2000');
      await tester.pumpAndSettle();

      final saveButton = find.byKey(const Key('ParticipantRegistrationPage_submit_button'));
      expect(saveButton, findsOneWidget);

      await tester.tap(saveButton);

      await tester.pumpAndSettle();
      tester.takeException();

      final allParticipants = await realDb.getParticipantsByCurrentEvent();
      final added = allParticipants.where((p) => p.jmeno == 'TestJanSingle' && p.prijmeni == 'Novák').toList();

      expect(added.length, 1);
    });
  });
}
