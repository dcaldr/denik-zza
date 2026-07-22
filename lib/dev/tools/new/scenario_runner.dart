import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/dev/tools/new/scenario_config.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';

/// Run a scenario: create person + records in DB, navigate to append mode.
///
/// If [firstPrintOnly] is true, only creates records that were marked as
/// printed (all with `isPrinted: false` in DB — the "first print" state).
Future<void> runScenario(
  BuildContext context,
  ScenarioConfig config, {
  bool firstPrintOnly = false,
}) async {
  final db = DatabaseWrapper.getDatabase();
  await db.getAllZzaActions();

  final personId = await createPerson(db);
  if (config.personPrinted && !firstPrintOnly) {
    await db.setParticipantPrintedValue(personId, true);
  }

  final now = DateTime.now();
  final flags = firstPrintOnly
      ? config.printedFlags.where((f) => f).toList()
      : config.printedFlags;
  for (int i = 0; i < flags.length; i++) {
    final time = now.add(Duration(minutes: i));
    final isPrinted = firstPrintOnly ? false : flags[i];
    final title = '${config.recordPrefix} ${i + 1}';
    await addRecord(db, personId, title, time, isPrinted,
        descriptionLength: config.recordDescriptionLength);
  }

  final person = await db.getOsobaById(personId);
  config.mutatePerson?.call(person);

  if (!context.mounted) return;

  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) {
          final service = PrintCenterService();
          final controller = PrintCenterController(service);
          controller.init();
          return controller;
        },
        child: Consumer<PrintCenterController>(
          builder: (context, ctrl, _) => PersonAndModeFlowPage(
            initialParticipant: person,
            initialMode: PrintMode.append,
          ),
        ),
      ),
    ),
  );
}

/// Create a test person with full fields matching dev runtime format.
Future<int> createPerson(DatabaseInterface db) async {
  final p = MemoryOsoba.fullNamed(
    id: -1,
    jmeno: 'Jan',
    prijmeni: 'Novák',
    pohlavi: 1,
    adresa: 'Testovací 1',
    cisloPojisteni: '123456/7890',
    datumNarozeni: DateTime(2000, 1, 1),
    telefonRodice: '123456789',
    zpusobilost: true,
    bezinfekcnost: true,
    wasPrinted: false,
    zdravotniPojistovna: 'VZP',
    jmenoRodice: 'Petr Novák',
    emailRodice: 'rodic@test.com',
    poznamka: '',
    oddil: '1',
    prisel: true,
    potvrzeniPath: '',
  );
  return (await db.addOsobaAndReturnId(p))!;
}

/// Add a record to the DB, optionally marking it as printed.
///
/// Description text matches `PdfTestHelper.makeRecords()` exactly —
/// the same text is used for ALL records regardless of [setPrinted].
/// The `isPrinted` flag on the DB record controls PDF rendering only.
Future<void> addRecord(
  DatabaseInterface db,
  int personId,
  String title,
  DateTime time,
  bool setPrinted, {
  int? descriptionLength,
}) async {
  final popis = descriptionLength != null
      ? List.filled(descriptionLength, 'A').join()
      : 'Vltava mu teče v uších, doporučujeme méně klavíru';

  final record = MemoryZaznam.fullNamed(
    idZaznamu: -1,
    idPacient: personId,
    idAuthor: 1,
    nazev: title,
    popis: popis,
    casZaznamu: time,
    poznamka: '',
    isPrinted: false,
    teplota: null,
    obrazekPath: null,
  );
  await db.addZaznam(record);

  if (setPrinted) {
    final all = await db.getRecordsByParticipantID(personId);
    final justAdded = all.firstWhere(
      (r) => r.nazev == title,
      orElse: () => throw StateError(
        'Record not found: title="$title" '
        '(available: ${all.map((r) => '"${r.nazev}"').join(', ')})',
      ),
    );
    await db.setRecordPrintedValue(justAdded.idZaznamu, true);
  }
}
