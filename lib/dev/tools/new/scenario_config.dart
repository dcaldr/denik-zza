import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';

class ScenarioConfig {
  final String name;
  final String description;
  final bool personPrinted;
  final List<bool> printedFlags;
  final String recordPrefix;
  final int? recordDescriptionLength;
  final void Function(MemoryOsoba person)? mutatePerson;

  ScenarioConfig({
    required this.name,
    required this.description,
    required this.personPrinted,
    required this.printedFlags,
    this.recordPrefix = 'Záznam',
    this.recordDescriptionLength,
    this.mutatePerson,
  });
}

List<ScenarioConfig> buildScenarios(BoundaryInfo b) {
  final p1 = b.page1Capacity;
  final twoPages = b.recordsForPages(2);
  final halfPage2 = b.perPageCapacity > 0 ? b.perPageCapacity ~/ 2 : 0;

  return [
    ScenarioConfig(
      name: 'S1: První tisk',
      description: 'Tiskne se poprvé - žádné předchozí vytištěné záznamy',
      personPrinted: false,
      printedFlags: [false, false, false],
    ),
    ScenarioConfig(
      name: 'S2: Vleze se na stejnou stránku',
      description: 'Nový záznam se vejde na poslední stránku',
      personPrinted: true,
      printedFlags: [true, true, false],
    ),
    ScenarioConfig(
      name: 'S3: Přeteče na novou stránku',
      description: 'Stránka je plná ($p1 záznamů), záznam přeteče na stránku 2',
      personPrinted: true,
      printedFlags: [
        ...List.filled(p1, true),
        false,
      ],
    ),
    ScenarioConfig(
      name: 'S4: Pouze nové stránky',
      description: 'Stránka 1 plná ($p1), nové na stránce 2',
      personPrinted: true,
      printedFlags: [
        ...List.filled(p1, true),
        false, false,
      ],
    ),
    ScenarioConfig(
      name: 'S5: 2 stránky, vejde se na 2.',
      description:
          '$twoPages záznamů (stránka 2 skoro plná), nový záznam se vejde na stránku 2',
      personPrinted: true,
      printedFlags: [
        ...List.filled(twoPages - halfPage2, true),
        false,
      ],
    ),
    ScenarioConfig(
      name: 'S6: 2 stránky, přeteče na 3.',
      description:
          '$twoPages záznamů (stránky 1+2 plné), nový záznam přeteče na stránku 3',
      personPrinted: true,
      printedFlags: [
        ...List.filled(twoPages, true),
        false,
      ],
    ),
    ScenarioConfig(
      name: 'S7: 2 stránky, pouze nové',
      description:
          '$twoPages záznamů (stránky 1+2 plné), všechny nové na stránce 3',
      personPrinted: true,
      printedFlags: [
        ...List.filled(twoPages, true),
        false, false, false,
      ],
    ),
  ];
}

final List<ScenarioConfig> edgeCases = [
  ScenarioConfig(
    name: 'Dlouhý záznam',
    description: 'Jeden záznam s popisem 500+ znaků',
    personPrinted: true,
    printedFlags: [true, false],
    recordPrefix: 'Dlouhý záznam',
    recordDescriptionLength: 500,
  ),
  ScenarioConfig(
    name: 'Hodně malých záznamů',
    description: '10 vytištěných + 20 krátkých nových záznamů',
    personPrinted: true,
    printedFlags: [
      true, true, true, true, true,
      true, true, true, true, true,
      false, false, false, false, false,
      false, false, false, false, false,
      false, false, false, false, false,
      false, false, false, false, false,
    ],
    recordPrefix: 'Malý záznam',
  ),
  ScenarioConfig(
    name: 'Prázdný seznam',
    description: 'Osoba vytištěná, žádné záznamy → canAppend = false',
    personPrinted: true,
    printedFlags: [],
  ),
  ScenarioConfig(
    name: 'Neplatná sekvence',
    description: 'Záznam 2 vytištěný, záznam 1 ne → append blokován',
    personPrinted: true,
    printedFlags: [false, true],
  ),
  ScenarioConfig(
    name: 'Změna jména',
    description: 'Jméno změněno po vytištění → vyžaduje plný tisk',
    personPrinted: true,
    printedFlags: [true, true, false],
    mutatePerson: (p) {
      p.jmeno = 'Marie';
      p.prijmeni = 'Svobodová';
    },
  ),
  ScenarioConfig(
    name: 'Změna omezení',
    description: 'Omezení změněna po vytištění → vyžaduje plný tisk',
    personPrinted: true,
    printedFlags: [true, true, false],
    mutatePerson: (p) => p.zpusobilost = false,
  ),
];
