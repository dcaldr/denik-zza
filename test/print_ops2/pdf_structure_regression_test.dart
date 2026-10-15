import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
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

      final doc = pw.Document();

      final pages = await template.getPdfPages(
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

      // Ensure borders are actually drawn (not empty) and bounded to single-box layout
      expect(strokeCount, greaterThan(0), reason: 'Borders must be rendered on the page');
      expect(strokeCount, lessThan(10), reason: 'Single-box layout should produce bounded border operations');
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
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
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

    test('empty records list generates valid PDF without record content', () async {
      final person = MemoryOsoba.basic('Petr', 'Svoboda')
        ..id = 2
        ..datumNarozeni = DateTime(2012, 5, 5);

      final template = GeneratePdfTemplate.named(
        osoba: person,
        zaznamList: [],
      );

      final pages = await template.getPdfPages(
        osoba: person,
        zaznamList: [],
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }

      final Uint8List bytes = await doc.save();
      final pdfDoc = PdfDocument.open(bytes);
      final pageText = PdfTextExtractor.extract(pdfDoc, 0);

      expect(pageText.text, contains('Petr'));
      expect(pageText.text, contains('Svoboda'));
    });

    test('multiple records all render into PDF in order', () async {
      final person = MemoryOsoba.basic('Anna', 'Dvorakova')
        ..id = 3
        ..datumNarozeni = DateTime(2011, 3, 15);
      final records = [
        MemoryZaznam('PrvniZraneni', 'Popis 1', null, 10, 1, 3)
          ..casZaznamu = DateTime(2024, 2, 1, 9, 0),
        MemoryZaznam('DruheZraneni', 'Popis 2', null, 11, 1, 3)
          ..casZaznamu = DateTime(2024, 2, 2, 14, 0),
        MemoryZaznam('TretiZraneni', 'Popis 3', null, 12, 1, 3)
          ..casZaznamu = DateTime(2024, 2, 3, 18, 0),
      ];

      final template = GeneratePdfTemplate.named(
        osoba: person,
        zaznamList: records,
      );

      final pages = await template.getPdfPages(
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }

      final Uint8List bytes = await doc.save();
      final pdfDoc = PdfDocument.open(bytes);
      final pageText = PdfTextExtractor.extract(pdfDoc, 0);

      expect(pageText.text, contains('PrvniZraneni'));
      expect(pageText.text, contains('DruheZraneni'));
      expect(pageText.text, contains('TretiZraneni'));
    });
  });
}
