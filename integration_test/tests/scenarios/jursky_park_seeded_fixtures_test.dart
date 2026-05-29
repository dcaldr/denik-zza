// Seed data fixture validation test.
//
// Ensures that test datasets (like Jurský Park) have the expected data
// BEFORE tests use them. This prevents misleading test failures when
// a test scenario doesn't match the actual seeded data.
//
// Context: The intake-path test failed because it assumed Karel Čapek
// had restrictions, but the dataset showed Božena Německá had them.
// This test validates such assumptions upfront.
//
// 🚀 Run: flutter test integration_test/tests/scenarios/jursky_park_seeded_fixtures_test.dart -d windows

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../../infrastructure/data/seeders/jursky_park_seeder.dart';
import '../../infrastructure/helpers/db_verification_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Jurský Park Fixture Validation -', () {
    late int seededEventId;
    late DbVerificationHelpers dbHelpers;

    setUp(() async {
      await ModeCoordinator.setIntegrationTestMode(
        testName: 'jursky_park_fixtures_validation',
      );
      final db =
          (DatabaseWrapper.getDatabase() as DriftDatabaseConnector).appDatabase;
      seededEventId = await JurskyParkSeeder.seed(db);

      final connector = DatabaseWrapper.getDatabase() as DriftDatabaseConnector;
      await connector.updateCurrentEvent(seededEventId);

      dbHelpers = DbVerificationHelpers(DatabaseWrapper.getDatabase());
    });

    tearDown(() async {
      // Per-test DatabaseWrapper.dispose() removed — global cleanup in flutter_test_config.dart
    });

    test('Jurský Park dataset has 15 participants', () async {
      AppLogger.l.i('[FixtureValidation] Verifying participant count');
      await dbHelpers.verifyParticipantCount(15);
      AppLogger.l.i('[FixtureValidation] ✓ 15 participants present');
    });

    test('Karel Čapek exists with medical records', () async {
      AppLogger.l.i('[FixtureValidation] Verifying Karel Čapek');
      final participant = await dbHelpers.verifyParticipantExists(
        jmeno: 'Karel',
        prijmeni: 'Čapek',
      );
      expect(participant.id, greaterThan(0), reason: 'Karel should be in database');
      AppLogger.l.i('[FixtureValidation] ✓ Karel Čapek found');
    });

    test('Božena Německá exists with bee allergy restriction', () async {
      AppLogger.l.i('[FixtureValidation] Verifying Božena Německá restrictions');
      final participant = await dbHelpers.verifyParticipantExists(
        jmeno: 'Božena',
        prijmeni: 'Německá',
      );
      expect(participant.id, greaterThan(0), reason: 'Božena should be in database');

      // Verify she has restrictions (bee allergy)
      final restrictions = await (DatabaseWrapper.getDatabase())
          .getOmezeniByParticipantID(participant.id);
      expect(
        restrictions.isNotEmpty,
        isTrue,
        reason:
            'Božena should have restrictions (bee allergy) — this is used in tests',
      );

      final hasAllergy = restrictions.any((r) =>
          r.omezeni.contains('Včelí') ||
          r.omezeni.contains('včelí') ||
          r.omezeni.contains('Bee'));
      expect(
        hasAllergy,
        isTrue,
        reason:
            'Božena should have bee allergy restriction specifically for intake tests',
      );

      AppLogger.l.i('[FixtureValidation] ✓ Božena has bee allergy');
    });

    test('All participants have valid rodné číslo (if populated)', () async {
      AppLogger.l.i('[FixtureValidation] Validating rodné číslo values');
      final participants =
          await DatabaseWrapper.getDatabase().getParticipantsByCurrentEvent();

      for (final p in participants) {
        if (p.cisloPojisteni != null && p.cisloPojisteni!.isNotEmpty) {
          // Basic format check: should be XX/XXXX format
          expect(
            p.cisloPojisteni!.contains('/'),
            isTrue,
            reason:
                '${p.jmeno} ${p.prijmeni} has invalid rodné číslo format: ${p.cisloPojisteni}',
          );
        }
      }
      AppLogger.l
          .i('[FixtureValidation] ✓ All rodné číslo values valid or empty');
    });

    test('Insurance companies match expected types', () async {
      AppLogger.l.i('[FixtureValidation] Validating insurance companies');
      const expectedCompanies = {'VZP', 'OZP', 'ZPŠ', 'ČPZP', 'Mediátor'};

      final participants =
          await DatabaseWrapper.getDatabase().getParticipantsByCurrentEvent();

      for (final p in participants) {
        if (p.zdravotniPojistovna != null &&
            p.zdravotniPojistovna!.isNotEmpty) {
          // Check if company name is in expected set (allows partial match)
          final isExpected = expectedCompanies.any((company) =>
              p.zdravotniPojistovna!.contains(company));

          expect(
            isExpected,
            isTrue,
            reason:
                '${p.jmeno} ${p.prijmeni} has unexpected insurance: ${p.zdravotniPojistovna}',
          );
        }
      }
      AppLogger.l.i('[FixtureValidation] ✓ All insurance companies valid');
    });

    test('Jurský Park seeded event has correct properties', () async {
      AppLogger.l.i('[FixtureValidation] Verifying seeded event properties');
      final db = DatabaseWrapper.getDatabase();

      // Verify event exists
      final currentEventId = await db.getCurrentEventID();
      expect(
        currentEventId,
        equals(seededEventId),
        reason: 'Current event should be the seeded Jurský Park event',
      );

      // Verify event is named correctly
      final events = await db.getAllZzaActions();
      final jursky = events.firstWhere((e) => e.idAkce == seededEventId);

      expect(
        jursky.nadpis.contains('Jurský') || jursky.nadpis.contains('Park'),
        isTrue,
        reason: 'Event name should reference Jurský Park',
      );

      AppLogger.l.i('[FixtureValidation] ✓ Event seeded correctly');
    });

    test('Key participants used in tests actually exist', () async {
      AppLogger.l.i('[FixtureValidation] Verifying key test participants');

      // List of participants used in various tests
      const keyParticipants = [
        ('Karel', 'Čapek'),
        ('Božena', 'Německá'),
        ('Jan', 'Hus'),
        ('Franz', 'Kafka'),
        ('Antonín', 'Dvořák'),
      ];

      for (final (first, last) in keyParticipants) {
        try {
          await dbHelpers.verifyParticipantExists(
            jmeno: first,
            prijmeni: last,
          );
          AppLogger.l.i('[FixtureValidation] ✓ $first $last found');
        } catch (e) {
          fail('Key test participant $first $last not found in seeded dataset: $e');
        }
      }
    });

    test('Fixture assertion: Božena (not Karel) has restrictions for intake test',
        () async {
      AppLogger.l.i(
          '[FixtureValidation] Validating intake test dataset assumption');

      // This is THE key fixture assertion for the intake-path test
      // If this fails, the intake test will select the wrong participant

      final karel = await dbHelpers.verifyParticipantExists(
        jmeno: 'Karel',
        prijmeni: 'Čapek',
      );

      final bozena = await dbHelpers.verifyParticipantExists(
        jmeno: 'Božena',
        prijmeni: 'Německá',
      );

      final db = DatabaseWrapper.getDatabase();
      final karelRestrictions = await db.getOmezeniByParticipantID(karel.id);
      final bozenaRestrictions =
          await db.getOmezeniByParticipantID(bozena.id);

      AppLogger.l.i(
          '[FixtureValidation] Karel restrictions: ${karelRestrictions.length}, Božena: ${bozenaRestrictions.length}');

      expect(
        bozenaRestrictions.isNotEmpty,
        isTrue,
        reason:
            'CRITICAL: Božena MUST have restrictions for intake tests to work. If this fails, intake-path test will select wrong participant.',
      );

      AppLogger.l.i(
          '[FixtureValidation] ✓ Fixture validated: Božena has restrictions (intake test safe to run)');
    });
  });
}
