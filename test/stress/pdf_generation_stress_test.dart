import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PDF Generation & Layout Layout Overflow Stress Tests', () {
    late pw.ThemeData theme;
    late GeneratePdfTemplate template;

    setUpAll(() async {
      theme = await PdfFonts.loadTheme();
      template = GeneratePdfTemplate();
    });

    test('Scenario 1: Massive Fields Stress (Max limits check)', () async {
      // 1. Determine dynamic limits (referencing UI maximal constraints if available, otherwise fallback)
      const maxTitleLength = 200; // Ref: new_record_title_row.dart
      const maxDescriptionLength = 1024; // Ref: new_record_description_area.dart

      final person = MemoryOsoba.basic(
        'Maximilianus Aurelius Theophrastus Antonius',
        'Von Hohenzollern-Sigmaringen-Lichtenstein-Wittelsbach',
      )
        ..id = 1
        ..cisloPojisteni = '111111/1111'
        ..poznamka = 'Massive medical note spanning multiple paragraphs. ' * 200; // 10,000+ characters!

      final records = [
        MemoryZaznam(
          'A' * maxTitleLength,
          'B' * maxDescriptionLength,
          'C' * 500, // Custom note
          1,
          -1,
          1,
        )..casZaznamu = DateTime.now(),
      ];

      // 2. Generate pages and verify layout stability
      final pages = await template.getPdfPages(
        theme: theme,
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      final bytes = await doc.save();

      expect(bytes.isNotEmpty, true, reason: 'Valid non-empty bytes list should be generated');
      expect(doc.document.pdfPageList.pages.length, greaterThan(0), reason: 'Document should have pages');
    });

    test('Scenario 2: High Incident Volume Stress (200 records)', () async {
      final person = MemoryOsoba.basic('Jan', 'Hus')..id = 1;

      // Generate 200 high-frequency incident records
      final records = List.generate(200, (index) {
        return MemoryZaznam(
          'Incident $index',
          'Detailed description of incident $index. ' * 5,
          null,
          index,
          -1,
          person.id,
        )..casZaznamu = DateTime.now();
      });

      // Generate pages and verify layout stability
      final pages = await template.getPdfPages(
        theme: theme,
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      final bytes = await doc.save();

      expect(bytes.isNotEmpty, true);
      // Large volume of records should naturally span many pages
      final totalPages = doc.document.pdfPageList.pages.length;
      expect(totalPages, greaterThan(1), reason: '200 records must span multiple pages');
    });

    test('Scenario 3: Unbounded Lists Stress (50 meds & 50 restrictions)', () async {
      final person = MemoryOsoba.basic('Jan', 'Amos')..id = 1;

      // 50 custom medication entries
      final meds = List.generate(50, (index) {
        return MemoryLek.fullNamed(
          id: index,
          nazev: 'Lék $index',
          popisDavkovani: '1-0-1 (ráno a večer po jídle)',
          idOsoby: person.id,
        );
      });

      // 50 dietary and allergy restrictions
      final restrictions = List.generate(50, (index) {
        return MemoryOmezeni(
          id: index,
          typOmezeni: index % 2 == 0 ? 1 : 2, // 1 = Allergy, 2 = Restriction
          omezeni: 'Omezení nebo alergie $index',
          idOsoby: person.id,
        );
      });

      final records = [
        MemoryZaznam(
          'Standard incident',
          'Incidents occur as expected alongside massive medication listings.',
          null,
          1,
          -1,
          person.id,
        )..casZaznamu = DateTime.now(),
      ];

      // Generate pages and verify layout stability
      final pages = await template.getPdfPages(
        theme: theme,
        osoba: person,
        lekList: meds,
        omezeniList: restrictions,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      final bytes = await doc.save();

      expect(bytes.isNotEmpty, true);
      expect(doc.document.pdfPageList.pages.length, greaterThan(0));
    });
  });
}
