import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/dev/dev_environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fresh initialization uses an empty in-memory database', () async {
    final database = await DevEnvironment.initializeFresh();

    expect(DatabaseWrapper.getCurrentMode(), DatabaseMode.testing);
    expect(await database.getAllZzaActions(), isEmpty);
    expect(await database.getCurrentActionID(), isNull);
  });

  test('seedMiniRoster creates Eliška and Tomáš with expected print and health states', () async {
    final database = await DevEnvironment.initializeFresh();
    final eventId = await database.addZzaAction(
      ZzaActionsCompanion.insert(
        actionTitle: 'Letní tábor 2024',
        dateFrom: DateTime(2024, 7, 1),
        dateTo: DateTime(2024, 7, 14),
      ),
    );

    await DevEnvironment.seedMiniRoster(database, eventId);

    final participants = await database.getAllParticipants();
    expect(participants.length, 2);

    final eliska = participants.firstWhere((p) => p.firstName == 'Eliška');
    expect(eliska.lastName, 'Malá');
    expect(eliska.wasPrinted, isFalse);

    final tomas = participants.firstWhere((p) => p.firstName == 'Tomáš');
    expect(tomas.lastName, 'Kučera');
    expect(tomas.parentPhoneNumber, '+420608111222');
    expect(tomas.wasPrinted, isTrue);

    final tomasRecords = await database.getRecordsByParticipantID(tomas.id);
    expect(tomasRecords.length, 1);
    expect(tomasRecords.first.title, 'Vstupní zdravotní prohlídka');
    expect(tomasRecords.first.wasPrinted, isTrue);

    final allergies = await database.getAllergiesLimitationsByParticipantID(tomas.id);
    expect(allergies.length, 1);
    expect(allergies.first.description, 'Silná alergie na vosí bodnutí');

    final meds = await database.getMedicationsByParticipantID(tomas.id);
    expect(meds.length, 1);
    expect(meds.first.name, 'Ventolin inhalátor');
  });
}