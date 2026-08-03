import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';
import 'package:pdf/widgets.dart' as pw;

/// Tests for border rendering on multi-page full print (getPdfPages path).
///
/// Verifies that record box borders (left, right, top) survive page breaks
/// when records span multiple pages.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late pw.ThemeData testTheme;

  setUpAll(() async {
    testTheme = await PdfFonts.loadTheme();
  });

  /// Extract all stroke path commands from a page.
  Future<List<PdfStrokePathCommand>> extractStrokes(
      PdfDocument pdfDoc, int pageIndex) async {
    final page = pdfDoc.page(pageIndex);
    final device = RecordingPdfDevice();
    final interpreter = PdfInterpreter(
      cos: pdfDoc.cos,
      device: device,
    );
    interpreter.drawPage(page);
    return device.commands.whereType<PdfStrokePathCommand>().toList();
  }

  /// Get bounding box of all strokes on a page.
  /// Returns (minX, maxX, minY, maxY).
  (double, double, double, double)? getStrokeBounds(
      List<PdfStrokePathCommand> strokes) {
    double minX = double.infinity,
        maxX = double.negativeInfinity;
    double minY = double.infinity,
        maxY = double.negativeInfinity;
    for (final stroke in strokes) {
      for (final segment in stroke.path.segments) {
        double? x, y;
        if (segment is PdfMoveTo) {
          x = segment.x;
          y = segment.y;
        } else if (segment is PdfLineTo) {
          x = segment.x;
          y = segment.y;
        }
        if (x != null) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
        }
        if (y != null) {
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (minX == double.infinity) return null;
    return (minX, maxX, minY, maxY);
  }

  group('Full print multi-page borders', () {
    test('page 2 has record box top border (horizontal stroke below header)',
        skip: 'intentionally fails until border bug is fixed in getPdfPages()',
        () async {
      final person = PdfTestHelper.makePerson(id: 1);
      final boundary = await PdfTestHelper.findBoundary(person: person);
      final records = PdfTestHelper.makeRecords(
        count: boundary.recordsForPages(2) + 1,
        personId: 1,
      );

      final template = GeneratePdfTemplate();
      final pages = await template.getPdfPages(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      final bytes = await doc.save();
      final pdfDoc = PdfDocument.open(Uint8List.fromList(bytes));

      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2),
          reason: 'Need at least 2 pages');

      // Extract strokes from both pages
      final p1Strokes = await extractStrokes(pdfDoc, 0);
      final p2Strokes = await extractStrokes(pdfDoc, 1);

      // Page 1 should have 4 strokes:
      // - footer bottom bar (horizontal, full width, near page bottom)
      // - record box top border (horizontal, full width, below header)
      // - record box right border (vertical, full height of record area)
      // - record box left border (vertical, full height of record area)
      expect(p1Strokes.length, greaterThanOrEqualTo(4),
          reason: 'Page 1 should have footer + top border + left + right '
              'border strokes. Found ${p1Strokes.length}.');

      // Page 2 should have the same number of strokes as page 1:
      // - footer bottom bar
      // - record box top border (on continuation page)
      // - record box right border
      // - record box left border
      //
      // BUG: The record box Container's top border does NOT survive page breaks.
      // Page 2 currently has only 3 strokes (missing top border).
      expect(p2Strokes.length, greaterThanOrEqualTo(4),
          reason: 'Page 2 should have the same border strokes as page 1 '
              '(footer + top border + left + right). '
              'Found only ${p2Strokes.length} strokes. '
              'The record box Container decoration top border does not '
              'survive page breaks in pw.Column.');
    });

    test('page 1 and page 2 have same stroke count',
        skip: 'intentionally fails until border bug is fixed in getPdfPages()',
        () async {
      final person = PdfTestHelper.makePerson(id: 1);
      final boundary = await PdfTestHelper.findBoundary(person: person);
      final records = PdfTestHelper.makeRecords(
        count: boundary.recordsForPages(2) + 1,
        personId: 1,
      );

      final template = GeneratePdfTemplate();
      final pages = await template.getPdfPages(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      final bytes = await doc.save();
      final pdfDoc = PdfDocument.open(Uint8List.fromList(bytes));

      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2));

      final p1Strokes = await extractStrokes(pdfDoc, 0);
      final p2Strokes = await extractStrokes(pdfDoc, 1);

      // Both pages should have the same structural strokes.
      // Page 2 should NOT have fewer strokes than page 1.
      expect(p2Strokes.length, greaterThanOrEqualTo(p1Strokes.length),
          reason: 'Page 2 (${p2Strokes.length} strokes) should have at least '
              'as many strokes as page 1 (${p1Strokes.length} strokes). '
              'Missing strokes indicates borders not surviving page breaks.');
    });

    test('page 2 stroke bounding box matches page 1 structure',
        skip: 'intentionally fails until border bug is fixed in getPdfPages()',
        () async {
      final person = PdfTestHelper.makePerson(id: 1);
      final boundary = await PdfTestHelper.findBoundary(person: person);
      final records = PdfTestHelper.makeRecords(
        count: boundary.recordsForPages(2) + 1,
        personId: 1,
      );

      final template = GeneratePdfTemplate();
      final pages = await template.getPdfPages(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
      );

      final doc = pw.Document();
      for (final page in pages) {
        doc.addPage(page);
      }
      final bytes = await doc.save();
      final pdfDoc = PdfDocument.open(Uint8List.fromList(bytes));

      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2));

      final p1Strokes = await extractStrokes(pdfDoc, 0);
      final p2Strokes = await extractStrokes(pdfDoc, 1);

      final p1Bounds = getStrokeBounds(p1Strokes);
      final p2Bounds = getStrokeBounds(p2Strokes);

      expect(p1Bounds, isNotNull, reason: 'Page 1 should have strokes');
      expect(p2Bounds, isNotNull, reason: 'Page 2 should have strokes');

      // Both pages should have strokes spanning similar X range
      // (left and right borders should be at same X positions)
      final p1XSpan = p1Bounds!.$2 - p1Bounds.$1;
      final p2XSpan = p2Bounds!.$2 - p2Bounds.$1;
      expect(p2XSpan, closeTo(p1XSpan, 1.0),
          reason: 'Page 2 X span ($p2XSpan) should match page 1 ($p1XSpan). '
              'Different X span means side borders are missing or shifted.');
    });
  });
}
