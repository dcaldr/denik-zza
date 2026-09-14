import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_document/pdf_document.dart' as pdoc;
import 'package:pdf_graphics/pdf_graphics.dart' as pgraf;
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/print_ops2/pdf_constants.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

Future<({double headerBottom, double separatorY})> _measureHeaderAndSeparator(
  MemoryOsoba person,
) async {
  final theme = await PdfFonts.loadTheme();
  final record = MemoryZaznam('T', 'D', null, 1, 1, person.id)
    ..casZaznamu = DateTime(2024, 1, 1);
  final template = GeneratePdfTemplate.named(osoba: person, zaznamList: [record]);
  final pages = await template.getPdfPages(theme: theme, osoba: person, zaznamList: [record]);
  final doc = pw.Document(theme: theme);
  for (final page in pages) {
    doc.addPage(page);
  }
  final bytes = Uint8List.fromList(await doc.save());

  final pdfDoc = pdoc.PdfDocument.open(bytes);
  final page = pdfDoc.page(0);
  final device = pgraf.RecordingPdfDevice();
  pgraf.PdfInterpreter(cos: pdfDoc.cos, device: device).drawPage(page);

  final strokes = device.commands.whereType<pgraf.PdfStrokePathCommand>().toList();

  double separatorY = 0.0;
  double headerBottom = 0.0;

  for (final stroke in strokes) {
    final segs = stroke.path.segments.toList();
    final ys = <double>[];
    final xs = <double>[];
    for (final seg in segs) {
      if (seg is pgraf.PdfMoveTo) {
        ys.add(seg.y);
        xs.add(seg.x);
      }
      if (seg is pgraf.PdfLineTo) {
        ys.add(seg.y);
        xs.add(seg.x);
      }
    }
    if (ys.isEmpty) continue;
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    final minX = xs.reduce((a, b) => a < b ? a : b);
    final maxX = xs.reduce((a, b) => a > b ? a : b);

    final isHoriz = (maxY - minY) < 0.5;
    final isFullWidth = (maxX - minX) > 400;

    if (isHoriz && isFullWidth && segs.length == 2) {
      // Record-box top separator stroke
      separatorY = minY;
    } else if (segs.length == 5 && (maxY - minY) > 30) {
      // Header box rectangular border (moveTo + 4 lineTo)
      headerBottom = minY;
    }
  }

  return (headerBottom: headerBottom, separatorY: separatorY);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PDF Header Overflow & Content-Driven Layout Regression', () {
    test('multiline header does not strike through record-box separator', () async {
      final multilinePerson = MemoryOsoba.basic('Jan', 'Novák')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1)
        ..adresa =
            'Velmi dlouhá adresa na Příkladní ulici číslo 123/45, Praha 10 - Vinohrady'
        ..cisloPojisteni = '1234567890'
        ..zdravotniPojistovna = 'Revírní bratrská pokladna číslo 213'
        ..jmenoRodice = 'Mgr. Petr Novotný-Schwarzenberg DiS.'
        ..telefonRodice = '+420 777 888 999';

      final result = await _measureHeaderAndSeparator(multilinePerson);

      // In PDF coordinates (y=0 bottom, increasing upwards):
      // The header bottom must be ABOVE the separator (headerBottom > separatorY)
      // by approximately kPdfHeaderRecordsGap (5.0 pt).
      final gap = result.headerBottom - result.separatorY;

      expect(
        result.headerBottom,
        greaterThan(result.separatorY),
        reason:
            'Header box bottom (${result.headerBottom.toStringAsFixed(2)} pt) must be strictly above '
            'record-box separator (${result.separatorY.toStringAsFixed(2)} pt). '
            'Negative gap indicates the separator strikes through the header box.',
      );

      expect(gap, closeTo(kPdfHeaderRecordsGap, 0.5),
          reason:
              'Gap between header bottom and record box separator must match kPdfHeaderRecordsGap ($kPdfHeaderRecordsGap pt).');
    });

    test('single-line header maintains expected gap without regression', () async {
      final singlePerson = MemoryOsoba.basic('Jan', 'Novák')
        ..id = 1
        ..datumNarozeni = DateTime(2010, 1, 1)
        ..cisloPojisteni = '1234567890'
        ..zdravotniPojistovna = 'VZP';

      final result = await _measureHeaderAndSeparator(singlePerson);
      final gap = result.headerBottom - result.separatorY;

      expect(
        result.headerBottom,
        greaterThan(result.separatorY),
        reason: 'Single-line header bottom must be above separator',
      );

      expect(gap, closeTo(kPdfHeaderRecordsGap, 0.5),
          reason: 'Single-line gap must also match kPdfHeaderRecordsGap.');
    });
  });
}
