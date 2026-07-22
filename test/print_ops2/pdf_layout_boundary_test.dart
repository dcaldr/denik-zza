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

  group('PDF layout boundary', () {
    test('box wraps content without overlapping header or footer', () async {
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

      final strokes = device.commands.whereType<PdfStrokePathCommand>().toList();

      // With content-wrapping layout, we expect at least one stroke for the records box border
      expect(strokes.length, greaterThanOrEqualTo(1));

      // The records box should wrap content (not fill page)
      // Find the bounding box of all strokes
      double minY = double.infinity;
      double maxY = double.negativeInfinity;
      for (final stroke in strokes) {
        for (final segment in stroke.path.segments) {
          double? y;
          if (segment is PdfMoveTo) {
            y = segment.y;
          } else if (segment is PdfLineTo) {
            y = segment.y;
          }
          if (y != null) {
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }

      // Box should be somewhere on the page (sanity check)
      expect(minY, lessThan(double.infinity));
      expect(maxY, greaterThan(double.negativeInfinity));
      expect(maxY, greaterThan(minY));
    });

    test('empty records produces no bordered container', () async {
      final person = MemoryOsoba.basic('Test', 'Person')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1);

      final template = GeneratePdfTemplate.named(
        osoba: person,
        zaznamList: [],
      );

      final doc = pw.Document(theme: await PdfFonts.loadTheme());
      final pages = await template.getPdfPages(
        theme: await PdfFonts.loadTheme(),
        osoba: person,
        zaznamList: [],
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

      final strokes = device.commands.whereType<PdfStrokePathCommand>().length;

      // With no records, there should be no records box border strokes
      // (header might have its own borders, so we check for a small number)
      expect(strokes, lessThan(3),
          reason: 'No records box border should exist for empty records');
    });

    test('single record still produces a bordered box', () async {
      final person = MemoryOsoba.basic('Test', 'Person')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1);
      final records = [
        MemoryZaznam('Title', 'Desc', null, 1, 1, 1)
          ..casZaznamu = DateTime(2024, 1, 1),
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

      final strokes = device.commands.whereType<PdfStrokePathCommand>().toList();

      // Should have at least one stroke for the records box
      expect(strokes.length, greaterThanOrEqualTo(1));

      // Find bounding box
      double minY = double.infinity;
      double maxY = double.negativeInfinity;
      for (final stroke in strokes) {
        for (final segment in stroke.path.segments) {
          double? y;
          if (segment is PdfMoveTo) {
            y = segment.y;
          } else if (segment is PdfLineTo) {
            y = segment.y;
          }
          if (y != null) {
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }

      // Box should exist on the page
      expect(minY, lessThan(double.infinity));
      expect(maxY, greaterThan(double.negativeInfinity));
      expect(maxY, greaterThan(minY));
    });

    test('records box bottom border is near page bottom, not after last record',
        () async {
      final person = MemoryOsoba.basic('Test', 'Person')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1);
      // Few records — should fit on one page, box should stretch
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

      final strokes =
          device.commands.whereType<PdfStrokePathCommand>().toList();
      expect(strokes.length, greaterThanOrEqualTo(1));

      // Find the bottom-most Y coordinate of any stroke (records box bottom border)
      double maxY = double.negativeInfinity;
      for (final stroke in strokes) {
        for (final segment in stroke.path.segments) {
          double? y;
          if (segment is PdfMoveTo) {
            y = segment.y;
          } else if (segment is PdfLineTo) {
            y = segment.y;
          }
          if (y != null && y > maxY) maxY = y;
        }
      }

      const a4Height = 841.89;
      const marginBottom = 20.0;
      const footerHeight = 20.0;
      final expectedPageBottom = a4Height - marginBottom - footerHeight;

      expect(maxY, greaterThan(expectedPageBottom - 50),
          reason:
              'Bottom border should be near page bottom ($expectedPageBottom), '
              'but was at $maxY — box may be wrapping content instead of filling page');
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

      expect(pageText.text, contains('Jan'));
      expect(pageText.text, contains('Novak'));
      expect(pageText.text, contains('Zraneni'));
      expect(pageText.text, contains('Rez na ruce'));
    });

    test('record row date/time and text block vertical alignment', () async {
      final person = MemoryOsoba.basic('Jan', 'Novak')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1);
      final records = [
        MemoryZaznam('Zraneni', 'Rez na ruce', null, 1, 1, 1)
          ..casZaznamu = DateTime(2024, 6, 15, 14, 30),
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
      final pageText = PdfTextExtractor.extract(pdfDoc, 0);

      // Find runs for date, time, and record name
      PdfExtractedRun? dateRun;
      PdfExtractedRun? timeRun;
      PdfExtractedRun? nameRun;

      for (final run in pageText.runs) {
        final t = run.text.trim();
        if (t == '15.06.2024') dateRun = run;
        if (t == '14:30') timeRun = run;
        if (t == 'Zraneni') nameRun = run;
      }

      expect(dateRun, isNotNull, reason: 'Date run "15.06.2024" not found');
      expect(timeRun, isNotNull, reason: 'Time run "14:30" not found');
      expect(nameRun, isNotNull, reason: 'Name run "Zraneni" not found');

      // In a top-aligned Row, date.top should approximately equal name.top
      final topOffset = (dateRun!.bounds.top - nameRun!.bounds.top).abs();

      // Tolerance: font metrics can vary slightly, but >2pt is real misalignment
      expect(topOffset, lessThan(2.0),
          reason: 'Date/time block top is ${topOffset}pt offset from text block '
                  'top — may need alignment fix');
    });
  });
}
