import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/print_ops2/services/pdf_page_slicer.dart';

void main() {
  late Uint8List source3PagePdf;

  setUpAll(() async {
    final theme = await PdfFonts.loadTheme();
    final doc = pw.Document(theme: theme);
    for (int i = 1; i <= 3; i++) {
      doc.addPage(
        pw.Page(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Center(
            child: pw.Text('Page $i of 3', style: const pw.TextStyle(fontSize: 24)),
          ),
        ),
      );
    }
    source3PagePdf = await doc.save();
  });

  test('slicePdfBytes returns original bytes when indices is null or empty', () {
    expect(PdfPageSlicer.slicePdfBytes(source3PagePdf, null), equals(source3PagePdf));
    expect(PdfPageSlicer.slicePdfBytes(source3PagePdf, const []), equals(source3PagePdf));
  });

  test('slicePdfBytes extracts single page as 1-page standalone sub-PDF', () {
    // Extract page 2 (0-indexed 1)
    final sliced = PdfPageSlicer.slicePdfBytes(source3PagePdf, [1]);
    expect(PdfPageSlicer.getPageCount(sliced), equals(1));
  });

  test('slicePdfBytes extracts non-contiguous subset [0, 2]', () {
    final sliced = PdfPageSlicer.slicePdfBytes(source3PagePdf, [0, 2]);
    expect(PdfPageSlicer.getPageCount(sliced), equals(2));
  });

  test('slicePdfBytes throws RangeError on invalid index', () {
    expect(
      () => PdfPageSlicer.slicePdfBytes(source3PagePdf, [3]),
      throwsA(isA<RangeError>()),
    );
  });

  group('PdfPageSlicer.parsePageSelection', () {
    test('null, empty, or whitespace returns null (all pages)', () {
      expect(PdfPageSlicer.parsePageSelection(null, totalPages: 5), isNull);
      expect(PdfPageSlicer.parsePageSelection('', totalPages: 5), isNull);
      expect(PdfPageSlicer.parsePageSelection('   ', totalPages: 5), isNull);
    });

    test('"all" or "vše" returns null (all pages)', () {
      expect(PdfPageSlicer.parsePageSelection('all', totalPages: 5), isNull);
      expect(PdfPageSlicer.parsePageSelection('ALL', totalPages: 5), isNull);
      expect(PdfPageSlicer.parsePageSelection('vše', totalPages: 5), isNull);
    });

    test('single page parses to 0-based index', () {
      expect(PdfPageSlicer.parsePageSelection('1', totalPages: 5), equals([0]));
      expect(PdfPageSlicer.parsePageSelection('3', totalPages: 5), equals([2]));
      expect(PdfPageSlicer.parsePageSelection('5', totalPages: 5), equals([4]));
    });

    test('comma-separated pages parse and sort without duplicates', () {
      expect(
        PdfPageSlicer.parsePageSelection('4, 2, 2, 1', totalPages: 5),
        equals([0, 1, 3]),
      );
    });

    test('ranges parse correctly', () {
      expect(
        PdfPageSlicer.parsePageSelection('2-4', totalPages: 5),
        equals([1, 2, 3]),
      );
    });

    test('combined ranges and single pages parse correctly', () {
      expect(
        PdfPageSlicer.parsePageSelection('1-2, 4, 5', totalPages: 5),
        equals([0, 1, 3, 4]),
      );
    });

    test('selecting all pages returns null', () {
      expect(
        PdfPageSlicer.parsePageSelection('1-5', totalPages: 5),
        isNull,
      );
      expect(
        PdfPageSlicer.parsePageSelection('1, 2, 3, 4, 5', totalPages: 5),
        isNull,
      );
    });

    test('throws FormatException on invalid page number', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('abc', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Neplatné číslo strany'),
        )),
      );
    });

    test('throws FormatException on page below 1', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('0', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('mimo meze dokumentu'),
        )),
      );
    });

    test('throws FormatException on page exceeding totalPages', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('6', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('mimo meze dokumentu'),
        )),
      );
    });

    test('throws FormatException on reversed range', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('4-2', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Rozsah nesmí být obrácen'),
        )),
      );
    });

    test('throws FormatException on malformed range', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('1-2-3', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Neplatný formát rozsahu'),
        )),
      );
    });

    test('throws FormatException on invalid numbers in range', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('1-abc', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Neplatná čísla v rozsahu'),
        )),
      );
      expect(
        () => PdfPageSlicer.parsePageSelection('abc-3', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Neplatná čísla v rozsahu'),
        )),
      );
    });

    test('throws FormatException on range start below 1 or end exceeding totalPages', () {
      expect(
        () => PdfPageSlicer.parsePageSelection('0-3', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('mimo meze dokumentu'),
        )),
      );
      expect(
        () => PdfPageSlicer.parsePageSelection('3-6', totalPages: 5),
        throwsA(isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('mimo meze dokumentu'),
        )),
      );
    });
  });
}
