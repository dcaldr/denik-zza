import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Bug #6 Validation: 25 records do not crash the PDF generator', () async {
    // 1. Setup participant
    final person = MemoryOsoba.basic('Jan', 'Novák')..id = 1;
    
    // 2. Setup 25 records
    final records = List.generate(25, (index) {
      return MemoryZaznam(
        'Incident $index',
        'Description $index. This is a somewhat long description to ensure it takes up vertical space. ' * 5,
        null,
        index,
        -1,
        person.id,
      )..casZaznamu = DateTime.now();
    });

    // 3. Try to build PDF pages
    final template = GeneratePdfTemplate.named(
      osoba: person,
      zaznamList: records,
    );
    
    // We expect this to run without throwing any LayoutExceptions
    final doc = pw.Document();
    
    try {
      final theme = await PdfFonts.loadTheme();
      final pages = await template.getPdfPages(theme: theme, osoba: person, zaznamList: records);
      for (final page in pages) {
        doc.addPage(page);
      }
      
      // actually generate the binary to force layout
      final bytes = await doc.save();
      
      // MultiPage is a single Page object, but it generates multiple PDF pages
      final actualPageCount = doc.document.pdfPageList.pages.length;
      expect(actualPageCount, greaterThan(1), reason: '25 long records should span multiple pages');
      expect(bytes.isNotEmpty, true, reason: 'PDF should be generated without layout crash');
    } catch (e, st) {
      fail('Failed to generate PDF with 25 records. Bug #6 is REAL.\nError: $e\n$st');
    }
  });
}

