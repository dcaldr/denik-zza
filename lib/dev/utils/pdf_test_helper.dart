import 'package:pdf/widgets.dart' as pw;

import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/utils/record_sort_utils.dart';

/// PDF test helper that mirrors the real app's PDF generation workflow.
///
/// [countPages] uses the same code path as [PrintCenterController.generateCurrentPdf]:
/// - First print → `getPdfPages()`
/// - Append → `analyzeAndBuildAppend()`
///
/// [findBoundary] finds exact record counts at page boundaries via linear search.
///
/// Builder methods ([makeRecords], [makeDevPerson], etc.) produce objects
/// matching dev runtime formats.
class PdfTestHelper {
  PdfTestHelper._();

  /// Count pages for a given situation — uses the same code path as the real app.
  ///
  /// Sorts records via [compareRecordsByTime], checks [canAppend] to
  /// determine the code path, then generates the PDF and counts pages.
  static Future<int> countPages({
    required MemoryOsoba person,
    required List<MemoryZaznam> records,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
  }) async {
    final sorted = List<MemoryZaznam>.from(records)
      ..sort(compareRecordsByTime);

    final canAppendCheck = GeneratePdfTemplate.named(
      osoba: person,
      zaznamList: sorted,
    );
    final canAppend = canAppendCheck.canAppend();

    final theme = await PdfFonts.loadTheme();

    if (canAppend) {
      final template = GeneratePdfTemplate();
      final result = await template.analyzeAndBuildAppend(
        theme: theme,
        osoba: person,
        omezeniList: omezeniList,
        lekList: lekList,
        zaznamList: sorted,
        validate: false,
      );
      return result.analysis.finalPages;
    } else {
      final template = GeneratePdfTemplate();
      final pages = await template.getPdfPages(
        theme: theme,
        osoba: person,
        omezeniList: omezeniList,
        lekList: lekList,
        zaznamList: sorted,
      );
      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      await doc.save();
      try {
        return doc.document.pdfPageList.pages.length;
      } catch (_) {
        return 1;
      }
    }
  }

  /// Find exact page boundaries — how many records fit on page 1, page 2, etc.
  ///
  /// Generates records one by one using [makeRecords] and counts pages for each
  /// count until we find where page 3 starts. This gives us true per-page
  /// capacity for pages 2+.
  ///
  /// Returns [BoundaryInfo] with:
  /// - [page1Capacity]: records that fit on page 1
  /// - [perPageCapacity]: records that fit on each page beyond page 1
  static Future<BoundaryInfo> findBoundary({
    required MemoryOsoba person,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
    int maxRecords = 120,
    String recordPrefix = 'Záznam',
    int? recordDescriptionLength,
  }) async {
    var page1Capacity = 0;
    var page2Start = 0;
    var page3Start = 0;

    for (var i = 1; i <= maxRecords; i++) {
      final records = makeRecords(
        count: i,
        personId: person.id,
        prefix: recordPrefix,
        descriptionLength: recordDescriptionLength,
      );
      final pageCount = await countPages(
        person: person,
        records: records,
        omezeniList: omezeniList,
        lekList: lekList,
      );
      if (pageCount == 1) {
        page1Capacity = i;
      } else if (pageCount == 2 && page2Start == 0) {
        page2Start = i;
      } else if (pageCount >= 3 && page3Start == 0) {
        page3Start = i;
        break;
      }
    }

    return BoundaryInfo(
      page1Capacity: page1Capacity,
      perPageCapacity:
          page3Start > 0 && page2Start > 0 ? page3Start - page2Start : 0,
    );
  }

  /// Create exactly the right number of records to fill [targetPages] pages.
  ///
  /// Uses [findBoundary] internally. Drop-in replacement for the old
  /// `generateRecordsForPageCount()` from `print_test_helpers.dart`.
  static Future<List<MemoryZaznam>> recordsForTargetPages({
    required int targetPages,
    required MemoryOsoba person,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
  }) async {
    assert(targetPages >= 1, 'targetPages must be >= 1');
    final boundary = await findBoundary(
      person: person,
      omezeniList: omezeniList,
      lekList: lekList,
    );
    final count = boundary.recordsForPages(targetPages);
    return makeRecords(count: count, personId: person.id);
  }

  /// Create records matching the dev runtime format.
  ///
  /// Titles: `"$prefix 1"`, `"$prefix 2"`, etc.
  /// Descriptions: either [descriptionLength] chars of 'A', or the standard
  /// dev text matching `dev_append_scenarios.dart:_addRecord()`.
  /// Timestamps: sequential, 1 minute apart, starting from now.
  static List<MemoryZaznam> makeRecords({
    required int count,
    required int personId,
    String prefix = 'Záznam',
    int? descriptionLength,
  }) {
    final now = DateTime.now();
    return List.generate(count, (i) {
      final popis = descriptionLength != null
          ? List.filled(descriptionLength, 'A').join()
          : 'Vltava mu teče v uších, doporučujeme méně klavíru';
      return MemoryZaznam.fullNamed(
        idZaznamu: i + 1,
        casZaznamu: now.add(Duration(minutes: i)),
        nazev: '$prefix ${i + 1}',
        popis: popis,
        isPrinted: false,
        idAuthor: 1,
        idPacient: personId,
        poznamka: '',
        teplota: null,
        obrazekPath: null,
      );
    });
  }

  /// Create a minimal person for testing (mostly null fields).
  ///
  /// Matches the old `buildTestPerson()` behavior — only `jmeno` and
  /// `prijmeni` are populated, everything else is null/default.
  static MemoryOsoba makePerson({
    int id = 1,
    String jmeno = 'Test',
    String prijmeni = 'Osoba',
    bool wasPrinted = false,
    DateTime? datumNarozeni,
  }) {
    final person = MemoryOsoba.basic(jmeno, prijmeni);
    person.id = id;
    person.wasPrinted = wasPrinted;
    person.datumNarozeni = datumNarozeni ?? DateTime(2010, 1, 1);
    return person;
  }

  /// Create a person matching the dev runtime's `_createPerson()` format.
  ///
  /// All fields populated with the same values as
  /// `dev_append_scenarios.dart:_createPerson()`.
  static MemoryOsoba makeDevPerson({int id = 1}) {
    return MemoryOsoba.fullNamed(
      id: id,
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
  }

  /// Create a single test record with custom title and description.
  ///
  /// Drop-in replacement for the old `buildTestRecord()` from
  /// `print_test_helpers.dart`.
  static MemoryZaznam makeTestRecord({
    required int id,
    required int participantId,
    required String title,
    required String description,
    DateTime? timestamp,
  }) {
    final record = MemoryZaznam(
      title,
      description,
      null, // lek
      id,
      -1, // idAuthor
      participantId,
    );
    record.casZaznamu = timestamp ?? DateTime.now().add(Duration(minutes: id));
    record.isPrinted = false;
    return record;
  }

  /// Create test omezeni list with preset Czech texts.
  static List<MemoryOmezeni> makeOmezeniList({
    int count = 2,
    int personId = 1,
  }) {
    const presets = [
      ('Alergie na pyl', 2),
      ('Bezlepková dieta', 1),
      ('Alergie na ořechy', 2),
      ('Astma — vyvarovat se prachu a kouře', 1),
      ('Epilepsie — vyvarovat se blikajících světel', 1),
    ];
    final n = count.clamp(0, presets.length);
    return List.generate(n, (i) {
      final (text, typ) = presets[i];
      return MemoryOmezeni(
        omezeni: text,
        typOmezeni: typ,
        idOsoby: personId,
      );
    });
  }

  /// Create test lek list with preset Czech texts.
  static List<MemoryLek> makeLekList({
    int count = 2,
    int personId = 1,
  }) {
    const presets = [
      ('Ibalgin 400mg', '1 tableta po jídle'),
      ('Cetirizin', '1 tableta večer před spánkem'),
      ('Ventolin inhaler', 'Při potřebě'),
      ('Paralen 500mg', 'Při teplotě nad 38°C'),
      ('Vitamin D3 2000IU', 'Jednou denně s jídlem'),
    ];
    final n = count.clamp(0, presets.length);
    return List.generate(n, (i) {
      final (nazev, davkovani) = presets[i];
      return MemoryLek.fullNamed(
        id: i,
        nazev: nazev,
        popisDavkovani: davkovani,
        idOsoby: personId,
      );
    });
  }
}

/// Result of [PdfTestHelper.findBoundary] — exact record counts at page boundaries.
///
/// - [page1Capacity]: records that fit on page 1
/// - [perPageCapacity]: records that fit on each page beyond page 1 (pages 2, 3, etc.)
class BoundaryInfo {
  final int page1Capacity;
  final int perPageCapacity;

  const BoundaryInfo({
    required this.page1Capacity,
    required this.perPageCapacity,
  });

  /// Number of records needed to fill exactly [targetPages] pages.
  ///
  /// Page 1 holds [page1Capacity] records. Each subsequent page holds
  /// [perPageCapacity] records.
  int recordsForPages(int targetPages) {
    assert(targetPages >= 1);
    if (targetPages == 1) return page1Capacity;
    return page1Capacity + (targetPages - 1) * perPageCapacity;
  }

  @override
  String toString() =>
      'BoundaryInfo(page1: $page1Capacity, perPage: $perPageCapacity)';
}
