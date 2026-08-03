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
/// Verifies that the record box borders (left, right, top) survive page breaks
/// when records span multiple pages.
///
/// NOTE on the stroke model (why these tests count what they count):
///  - The footer bar is a FILL (`pw.Container(color: ...)`), so it NEVER
///    appears as a `PdfStrokePathCommand`. It is not counted.
///  - The header box (page 1 only) is a closed 4-sided border path — one extra
///    stroke that legitimately does not exist on continuation pages.
///  - A well-formed record box page therefore has exactly 3 strokes:
///    top border (horizontal, full record-box width) + left + right borders.
/// A single straight segment between two path points.
class Segment {
  final double x0, y0, x1, y1;
  Segment(this.x0, this.y0, this.x1, this.y1);
  double get dx => x1 - x0;
  double get dy => y1 - y0;
  bool get isHorizontal => dy.abs() < 0.05;
  bool get isVertical => dx.abs() < 0.05;
  double get span => isHorizontal ? dx.abs() : dy.abs();
  @override
  String toString() => isHorizontal
      ? 'horizontal at y=${y0.toStringAsFixed(1)}, x ${x0.toStringAsFixed(1)}->${x1.toStringAsFixed(1)} (${span.toStringAsFixed(1)}pt)'
      : isVertical
          ? 'vertical at x=${x0.toStringAsFixed(1)}, y ${y0.toStringAsFixed(1)}->${y1.toStringAsFixed(1)} (${span.toStringAsFixed(1)}pt)'
          : 'diagonal (${x0.toStringAsFixed(1)},${y0.toStringAsFixed(1)})->(${x1.toStringAsFixed(1)},${y1.toStringAsFixed(1)})';
}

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

  /// All straight segments of all strokes (moveTo/lineTo chains).
  List<Segment> allSegments(List<PdfStrokePathCommand> strokes) {
    final out = <Segment>[];
    for (final stroke in strokes) {
      double? cx, cy;
      double? startX, startY;
      for (final seg in stroke.path.segments) {
        if (seg is PdfMoveTo) {
          cx = seg.x;
          cy = seg.y;
          startX = seg.x;
          startY = seg.y;
        } else if (seg is PdfLineTo) {
          if (cx != null) out.add(Segment(cx, cy!, seg.x, seg.y));
          cx = seg.x;
          cy = seg.y;
        } else if (seg is PdfClosePath) {
          if (cx != null && startX != null) {
            out.add(Segment(cx, cy!, startX, startY!));
            cx = startX;
            cy = startY;
          }
        }
      }
    }
    return out;
  }

  /// Bounding box of all segment endpoints. Returns null when there are none.
  (double, double, double, double)? bbox(List<Segment> segments) {
    double minX = double.infinity, maxX = double.negativeInfinity;
    double minY = double.infinity, maxY = double.negativeInfinity;
    for (final s in segments) {
      for (final (x, y) in [(s.x0, s.y0), (s.x1, s.y1)]) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    if (minX == double.infinity) return null;
    return (minX, maxX, minY, maxY);
  }

  /// Human-readable one-line description of a single stroke's geometry.
  String describeStroke(PdfStrokePathCommand stroke) {
    final segs = <Segment>[];
    double? cx, cy;
    for (final seg in stroke.path.segments) {
      if (seg is PdfMoveTo) {
        cx = seg.x;
        cy = seg.y;
      } else if (seg is PdfLineTo) {
        if (cx != null) segs.add(Segment(cx, cy!, seg.x, seg.y));
        cx = seg.x;
        cy = seg.y;
      }
    }
    final b = bbox(segs);
    String geo;
    if (b == null) {
      geo = 'empty path';
    } else if (segs.length == 1) {
      geo = segs.single.toString();
    } else {
      final (minX, maxX, minY, maxY) = b;
      final onBoxEdge = segs.every((s) =>
          (s.x0 == minX || s.x0 == maxX) &&
          (s.y0 == minY || s.y0 == maxY) &&
          (s.x1 == minX || s.x1 == maxX) &&
          (s.y1 == minY || s.y1 == maxY));
      geo = onBoxEdge && segs.every((s) => s.isHorizontal || s.isVertical)
          ? 'box (closed rectangle) from ($minX,$minY) to ($maxX,$maxY)'
          : 'path of ${stroke.path.segments.length} segments from '
              '(${minX.toStringAsFixed(1)},${maxY.toStringAsFixed(1)}) to '
              '(${maxX.toStringAsFixed(1)},${minY.toStringAsFixed(1)})';
    }
    final r = (stroke.color.red * 255).round();
    final g = (stroke.color.green * 255).round();
    final bl = (stroke.color.blue * 255).round();
    return '$geo [width=${stroke.stroke.width.toStringAsFixed(1)}pt, '
        'color=rgb($r,$g,$bl)]';
  }

  /// One-line-per-stroke rendering of the page, for assertion reasons.
  String renderPageStructure(
      List<PdfStrokePathCommand> strokes, List<Segment> segments) {
    final buf = StringBuffer('${strokes.length} stroke command(s):\n');
    for (var i = 0; i < strokes.length; i++) {
      buf.writeln('  stroke[$i]: ${describeStroke(strokes[i])}');
    }
    final h = segments.where((s) => s.isHorizontal).toList();
    if (h.isEmpty) {
      buf.writeln('  (no horizontal segments found)');
    } else {
      buf.writeln('  horizontal segments: ${h.join('; ')}');
    }
    return buf.toString();
  }

  /// Builds the shared multi-page full-print scenario and returns the opened
  /// document. Guarantees at least 3 pages so page index 1 is a true
  /// continuation page (records span the break).
  Future<(PdfDocument, int)> buildScenario() async {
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
    return (PdfDocument.open(Uint8List.fromList(bytes)), records.length);
  }

  /// Asserts that page [pageIndex] carries a complete record box:
  /// a full-width top border line above the records, plus left and right
  /// side borders at the page's own left/right extent.
  ///
  /// Every failure reason prints the actual page geometry in plain language
  /// (positions, spans, widths, colors) so a human can see what happened.
  Future<void> expectCompleteRecordBox(
      PdfDocument pdfDoc, int pageIndex, String label) async {
    final strokes = await extractStrokes(pdfDoc, pageIndex);
    final segments = allSegments(strokes);
    final b = bbox(segments);
    final structure = renderPageStructure(strokes, segments);

    expect(b, isNotNull,
        reason: '$label (page ${pageIndex + 1}) should render at least one '
            'stroke (the record box borders). $structure');

    final (minX, maxX, minY, maxY) = b!;
    final boxWidth = maxX - minX;
    final topHalfY = (minY + maxY) / 2;

    // 1) Structural sanity: 3 strokes (top + left + right) minimum.
    expect(strokes.length, greaterThanOrEqualTo(3),
        reason: '$label (page ${pageIndex + 1}) should have a complete record '
            'box: top border + left + right = 3 strokes minimum.\n'
            '$structure'
            'The footer bar is a fill, not a stroke, so it is never counted. '
            'On page 1 the header box is an extra 4th stroke.');

    // 2) Top border: a horizontal line spanning ~the full box width, located
    //    in the top half of the page (above the records).
    final fullWidth = segments
        .where((s) => s.isHorizontal && s.span >= boxWidth * 0.9)
        .toList();
    final topLines = fullWidth.where((s) => s.y0 >= topHalfY).toList();
    expect(topLines, isNotEmpty,
        reason: '$label (page ${pageIndex + 1}) should start with a record-box '
            'top border: a horizontal line spanning at least '
            '${(boxWidth * 0.9).toStringAsFixed(1)}pt (90% of the record box '
            'width ${boxWidth.toStringAsFixed(1)}pt, self-calibrated from this '
            'page\'s own left/right borders) in the top half '
            '(y >= ${topHalfY.toStringAsFixed(1)}).\n'
            '$structure'
            'Full-width horizontal lines in the top half: '
            '${topLines.isEmpty ? 'NONE — the top border is missing' : topLines.join('; ')}.\n'
            'A missing top border here means the box edge did not survive the '
            'page break, or the border is now drawn as a fill instead of a '
            'stroke.');

    // 3) Side borders: a vertical line at the page's left edge and one at the
    //    right edge, each a real border (at least 20pt long).
    final verticals = segments.where((s) => s.isVertical).toList();
    final lefts = verticals.where((s) => (s.x0 - minX).abs() < 1.0).toList();
    final rights = verticals.where((s) => (s.x0 - maxX).abs() < 1.0).toList();
    expect(lefts.any((s) => s.span >= 20), isTrue,
        reason: '$label (page ${pageIndex + 1}) should have a left border: a '
            'vertical line at x=${minX.toStringAsFixed(1)} at least 20pt long.\n'
            '$structure'
            'Vertical lines at the left edge (x≈${minX.toStringAsFixed(1)}): '
            '${lefts.isEmpty ? 'NONE' : lefts.join('; ')}.');
    expect(rights.any((s) => s.span >= 20), isTrue,
        reason: '$label (page ${pageIndex + 1}) should have a right border: a '
            'vertical line at x=${maxX.toStringAsFixed(1)} at least 20pt long.\n'
            '$structure'
            'Vertical lines at the right edge (x≈${maxX.toStringAsFixed(1)}): '
            '${rights.isEmpty ? 'NONE' : rights.join('; ')}.');
  }

  /// Left and right border X positions of a page, self-calibrated from its
  /// vertical strokes.
  Future<(double, double)> sideBorderXs(
      PdfDocument pdfDoc, int pageIndex) async {
    final strokes = await extractStrokes(pdfDoc, pageIndex);
    final segments = allSegments(strokes);
    final verticals =
        segments.where((s) => s.isVertical && s.span >= 20).toList();
    var minX = double.infinity, maxX = double.negativeInfinity;
    for (final s in verticals) {
      if (s.x0 < minX) minX = s.x0;
      if (s.x0 > maxX) maxX = s.x0;
    }
    return (minX, maxX);
  }

  group('Full print multi-page borders', () {
    test('page 2 has a complete record box (top border above the records)',
        () async {
      final (pdfDoc, _) = await buildScenario();

      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2),
          reason: 'Scenario must span at least 2 pages so page 2 is a '
              'continuation page.');

      await expectCompleteRecordBox(pdfDoc, 1, 'Page 2');
    });

    test('page 1 has a complete record box plus the header box (regression '
        'guard)', () async {
      final (pdfDoc, _) = await buildScenario();

      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2),
          reason: 'Scenario must span at least 2 pages.');

      await expectCompleteRecordBox(pdfDoc, 0, 'Page 1');

      // Page 1 additionally carries the header box: a closed 4-sided border
      // path. It legitimately does not appear on continuation pages, so the
      // count here is 4 (header box + top + left + right), not 3.
      final p1Strokes = await extractStrokes(pdfDoc, 0);
      final p1Segments = allSegments(p1Strokes);
      final b = bbox(p1Segments);
      final boxes = p1Strokes.where((s) =>
          b != null &&
          describeStroke(s).startsWith('box (closed rectangle)'));
      expect(boxes.isNotEmpty, isTrue,
          reason: 'Page 1 should render the header box (a closed 4-sided '
              'rectangle) in addition to the record box borders.\n'
              '${renderPageStructure(p1Strokes, p1Segments)}'
              'Strokes that look like a box: '
              '${boxes.isEmpty ? 'NONE' : boxes.map(describeStroke).join('; ')}.');
    });

    test('side borders align across pages (same X positions)', () async {
      final (pdfDoc, _) = await buildScenario();

      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2),
          reason: 'Scenario must span at least 2 pages.');

      final p1 = await sideBorderXs(pdfDoc, 0);
      final p2 = await sideBorderXs(pdfDoc, 1);

      expect(p1.$1, isNot(equals(double.infinity)),
          reason: 'Page 1 should have left/right vertical borders to compare '
              'against.');
      expect(p2.$1, isNot(equals(double.infinity)),
          reason: 'Page 2 should have left/right vertical borders to compare '
              'against.');

      expect(p2.$1, closeTo(p1.$1, 1.0),
          reason: 'Left border X should match across pages. Page 1: '
              'x=${p1.$1.toStringAsFixed(1)}; page 2: x=${p2.$1.toStringAsFixed(1)}. '
              'A mismatch means the left border is missing or shifted on the '
              'continuation page.');
      expect(p2.$2, closeTo(p1.$2, 1.0),
          reason: 'Right border X should match across pages. Page 1: '
              'x=${p1.$2.toStringAsFixed(1)}; page 2: x=${p2.$2.toStringAsFixed(1)}. '
              'A mismatch means the right border is missing or shifted on the '
              'continuation page.');
    });
  });
}
