import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/participant_edit_page.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/screens2/services/participant_registration_service.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  group('Bug #11: Medication Data Accumulation & Detail Discard', () {
    testWidgets('Scenario 11b & 11c: Edit-save cycle accumulates duplicate medication/restriction rows (RED)', (WidgetTester tester) async {
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      final participantService = ParticipantRegistrationService(db: db);

      // 1. Create a person
      final person = MemoryOsoba.basic('Jan', 'Lekavy');
      final pId = await db.addOsobaAndReturnId(person);

      person.id = pId!;

      // 2. Add 1 medication and 1 restriction
      final lek = MemoryLek.fullNamed(
        nazev: 'Brufen',
        popisDavkovani: '1-0-1',
        idOsoby: pId,
        id: null,
      );
      await db.addLek(lek);

      final restriction = MemoryOmezeni.fullNamed(
        typOmezeni: 1,
        omezeni: 'Arašídy',
        idOsoby: pId,
        id: null,
      );
      await db.addOmezeni(restriction);

      // Verify DB state before edit
      var lekyBefore = await db.getLekyByParticipantID(pId);
      var omezeniBefore = await db.getOmezeniByParticipantID(pId);
      expect(lekyBefore.length, 1, reason: 'Should have exactly 1 medication before edit');
      expect(omezeniBefore.length, 1, reason: 'Should have exactly 1 restriction before edit');

      // 3. Pump ParticipantEditPage
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ParticipantEditPage(participant: person)),
      ));
      await tester.pumpAndSettle();

      // UI currently strips dosages, so "Brufen (1-0-1)" becomes "Brufen" in the UI.
      // Wait, TextFieldTags UI is complex to interact with via WidgetTester.
      // Let's interact with the underlying logic directly since ParticipantEditPage passes it to the form.
      // Actually, we can just use the Service and Logic directly to simulate what the UI does.
      
      final lekLogic = MemoryLekLogic();
      await lekLogic.fetchData(pId);
      // Simulating user deleting the old tag and adding a new one
      // They delete "Brufen" and add "Zodac"
      lekLogic.items.remove('Brufen'); // User clicks delete on the chip
      lekLogic.addItem('Zodac'); // User types Zodac and hits enter

      final omezeniLogic = MemoryOmezeniLogic();
      await omezeniLogic.fetchData(pId);
      omezeniLogic.items.remove('Arašídy');
      omezeniLogic.addItem('Pyl');

      // 4. Save with changes
      await participantService.saveParticipantWithRestrictions(
        osoba: person,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // 5. Verify DB state after edit
      var lekyAfter = await db.getLekyByParticipantID(pId);
      var omezeniAfter = await db.getOmezeniByParticipantID(pId);

      // TDD RED TEST: These expectations should PASS when the bug is FIXED.
      // A proper fix would ensure that when we delete an item and add a new one,
      // the total count remains 1 (the old one is deleted from the DB, the new one is added).
      // Currently, it accumulates rows, so lekyAfter.length will be 2!
      expect(
        lekyAfter.length, 
        1, 
        reason: 'Should have exactly 1 medication after replacing it. Current behavior accumulates (length=2).'
      );
      expect(
        omezeniAfter.length, 
        1, 
        reason: 'Should have exactly 1 restriction after replacing it. Current behavior accumulates (length=2).'
      );
    });

    testWidgets('Scenario 11d: Loading and saving participant with custom medications preserves detailed dosage, timing, and note instructions (RED)', (WidgetTester tester) async {
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      final participantService = ParticipantRegistrationService(db: db);

      // 1. Create a person
      final person = MemoryOsoba.basic('Jan', 'Lekavy');
      final pId = await db.addOsobaAndReturnId(person);
      person.id = pId!;

      // 2. Add 1 medication with full instructions
      final lek = MemoryLek(
        null,
        'Brufen',
        '1 tableta',
        false,
        DavkaKdy.rano,
        'Po jídle',
      );
      lek.idOsoby = pId;
      await db.addLek(lek);

      // 3. Load medications into MemoryLekLogic
      final lekLogic = MemoryLekLogic();
      await lekLogic.fetchData(pId);

      // 4. Save participant edits immediately
      final omezeniLogic = MemoryOmezeniLogic();
      await omezeniLogic.fetchData(pId);

      await participantService.saveParticipantWithRestrictions(
        osoba: person,
        omezeniLogic: omezeniLogic,
        lekLogic: lekLogic,
      );

      // 5. Verify DB state after save
      final lekyAfter = await db.getLekyByParticipantID(pId);
      
      // TDD RED TEST: In the failing state, these fields will be overwritten with null
      // because lekLogic.fetchData only retains the name 'Brufen' and discards the details.
      expect(lekyAfter.length, 1);
      final savedLek = lekyAfter.first;
      expect(
        savedLek.popisDavkovani,
        '1 tableta',
        reason: 'Medication dosage details should be preserved across save cycles.',
      );
      expect(
        savedLek.kdy,
        DavkaKdy.rano,
        reason: 'Medication timing should be preserved across save cycles.',
      );
      expect(
        savedLek.poznamkaLek,
        'Po jídle',
        reason: 'Medication note should be preserved across save cycles.',
      );
    });
  });
}


