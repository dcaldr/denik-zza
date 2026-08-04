import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';

/// Shared PDF-geometry probe helpers for print_ops2 tests.
///
/// NOTE on the stroke model (why these probes count what they count):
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

/// Text runs on a page. Transparent text arrives as WHITE (1,1,1) with no
/// alpha — pdf_graphics drops text alpha; kPdfTransparentColor is white+a0.
Future<List<PdfTextRun>> extractTextRuns(PdfDocument pdfDoc, int pageIndex) async {
  final page = pdfDoc.page(pageIndex);
  final device = RecordingPdfDevice();
  PdfInterpreter(cos: pdfDoc.cos, device: device).drawPage(page);
  return device.commands.whereType<PdfDrawTextCommand>().map((c) => c.run).toList();
}

/// Fill commands on a page (fills DO carry alpha).
Future<List<PdfFillPathCommand>> extractFills(PdfDocument pdfDoc, int pageIndex) async {
  final page = pdfDoc.page(pageIndex);
  final device = RecordingPdfDevice();
  PdfInterpreter(cos: pdfDoc.cos, device: device).drawPage(page);
  return device.commands.whereType<PdfFillPathCommand>().toList();
}

/// White ink = the on-paper-transparent proxy (see [extractTextRuns]).
bool isTransparentInk(PdfColor c) => c.red > 0.99 && c.green > 0.99 && c.blue > 0.99;

/// Non-white ink = visible on paper.
bool isVisibleInk(PdfColor c) => !isTransparentInk(c);
