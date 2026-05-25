import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import '../setup_templates/hardcoded_setup.dart';


/// Bug #13: Event Registration Form Double-Tap
///
/// The EventRegistrationForm._submitForm() has no guard (no _isSaving flag).
/// Two rapid taps trigger two async DB writes, creating duplicate events.
///
/// Widget-level test is not practical because _submitForm() calls FileManager
/// synchronously to create a directory (hangs in test mode).
///
/// Instead, we test the underlying DB layer directly to prove the bug:
/// calling addEvent() twice rapidly with the same data creates two entries.

void main() {
  group('Bug #13: Event Registration Double-Tap', () {
    setUp(() async {
      DatabaseWrapper.setTestMode();
      await HardcodedTestSetup.setupTestData();
    });

    tearDown(() async {
      await DatabaseWrapper.dispose();
    });

    test('Scenario 13a: Two rapid addEvent calls create duplicate events (RED)',
        () async {
      final db = DatabaseWrapper.getDatabase();

      // The UI bug: _submitForm() has no _isSaving guard.
      // Simulate what happens when the user taps the submit button twice before the first async completes.
      final newEvent = MemoryAction(
        idAkce: null, // new event
        nadpis: 'Testovací Akce',
        popis: '',
        odkdy: DateTime(2024, 1, 1),
        dokdy: DateTime(2024, 1, 10),
        domovskyAdresarPath: '/test/path',
      );

      // Simulate double-tap: two concurrent calls to addEvent without awaiting between
      final future1 = db.addEvent(newEvent);
      final future2 = db.addEvent(newEvent); // second call before first completes

      await Future.wait([future1, future2]);

      // Verify how many events with this name were created
      final allEvents = await db.getAllZzaActions();
      final added =
          allEvents.where((e) => e.nadpis == 'Testovací Akce').toList();

      // TDD RED TEST: Expects only 1 event. Currently creates 2 because there is
      // no uniqueness constraint and no _isSaving flag in the form.
      expect(
        added.length,
        1,
        reason:
            'Rapid double-tap (two simultaneous addEvent calls) should create only 1 event. '
            'Currently creates 2 because EventRegistrationForm has no _isSaving guard.',
      );
    });

    test(
        'Scenario 13b: Single addEvent call creates exactly one event (GREEN baseline)',
        () async {
      final db = DatabaseWrapper.getDatabase();

      final newEvent = MemoryAction(
        idAkce: null,
        nadpis: 'Jednorázová Akce',
        popis: '',
        odkdy: DateTime(2024, 2, 1),
        dokdy: DateTime(2024, 2, 10),
        domovskyAdresarPath: '/test/path',
      );

      await db.addEvent(newEvent);

      final allEvents = await db.getAllZzaActions();
      final added =
          allEvents.where((e) => e.nadpis == 'Jednorázová Akce').toList();

      expect(
        added.length,
        1,
        reason: 'A single save should create exactly 1 event.',
      );
    });
  });
}
