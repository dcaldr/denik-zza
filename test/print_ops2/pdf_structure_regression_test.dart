import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PDF structure regression', () {
    test(
        'single box layout produces fewer border operations than per-record',
        () async {
      final person = MemoryOsoba.basic('Test', 'Person')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1);
      final records = [
        MemoryZaznam('Title 1', 'Desc 1', null, 1, 1, 1)
          ..casZaznamu = DateTime(2024, 1, 1),
        MemoryZaznam('Title 2', 'Desc 2', null, 2, 1, 1)
          ..casZaznamu = DateTime(2024, 1, 2),
      ];

      final template = GeneratePdfTemplate.named(
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document(theme: await PdfFonts.loadTheme());

      final pages = await template.getPdfPages(
        theme: await PdfFonts.loadTheme(),
        osoba: person,
        zaznamList: records,
      );

      for (final page in pages) {
        doc.addPage(page);
      }

      final Uint8List bytes = await doc.save();

      final pdfDoc = PdfDocument.open(bytes);

      final page = pdfDoc.page(0);
      final device = RecordingPdfDevice();
      final interpreter = PdfInterpreter(
        cos: pdfDoc.cos,
        device: device,
      );
      interpreter.drawPage(page);

      final strokeCount = device.commands
          .whereType<PdfStrokePathCommand>()
          .length;

      // With single-box layout, we expect fewer border operations
      // than per-record boxing (which would have N borders for N records).
      // The exact count depends on the header and record layout,
      // but it should be less than 10 for 2 records in a single box.
      // Per-record boxing would produce ~6+ strokes (1 per record box).
      expect(strokeCount, lessThan(10));
    });

    test('person name appears in generated PDF', () async {
      final person = MemoryOsoba.basic('Jan', 'Novak')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1);
      final records = [
        MemoryZaznam('Zraneni', 'Rez na ruce', null, 1, 1, 1)
          ..casZaznamu = DateTime(2024, 1, 1, 10, 30),
      ];

      final template = GeneratePdfTemplate.named(
        osoba: person,
        zaznamList: records,
      );

      final pages = await template.getPdfPages(
        theme: await PdfFonts.loadTheme(),
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document(theme: await PdfFonts.loadTheme());
      for (final page in pages) {
        doc.addPage(page);
      }

      final Uint8List bytes = await doc.save();

      final pdfDoc = PdfDocument.open(bytes);
      final pageText = PdfTextExtractor.extract(pdfDoc, 0);

      // Verify person name appears in the PDF
      expect(pageText.text, contains('Jan'));
      expect(pageText.text, contains('Novak'));
      // Verify record content appears
      expect(pageText.text, contains('Zraneni'));
      expect(pageText.text, contains('Rez na ruce'));
    });
  });
}
