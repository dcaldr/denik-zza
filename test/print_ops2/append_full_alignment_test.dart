import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/print_ops2/pdf_page_scoped_decoration.dart';
import 'package:denik_zza/print_ops2/models/append_build_result.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';

import 'pdf_geometry_probe.dart';

/// Parity & zero-ink guards between append print and full print.
///
/// Goal: append and full print must produce the SAME page layout (record
/// positions, border extents, page counts). Append only differs in ink
/// visibility: baseline pages (already on paper) carry zero visible ink;
/// only `newPages` receive border/footer/record ink.
///
/// Task-1 probe measured deltas (pre-fix), quoted here:
///  - cap (full-print page-1 capacity) = 19, but append fits 20 raw rows on 1
///    page → page-count drift (full=2 pages, append=1).
///  - page 1 first-record pos: full=(124.66, 698.92), append=(116.66, 706.92)
///    → append is 8.00pt left AND 8.00pt up (Δe=Δf=8.00).
///  - baseline-page ink: masked records/header arrive WHITE (1,1,1); the
///    transparent proxy is COLOR-based, never alpha (alpha is always 1.0).
///  - title runs extract as one 'Záznam'-containing run per record (position
///    anchor). Run texts are NOT unique per record → match by sorted position.
///
/// Colors: black (0,0,0) = visible ink; white (1,1,1) = transparent proxy.
/// A page that is "already printed" must contain NOTHING non-white.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemoryOsoba person;
  late pw.ThemeData testTheme;

  setUpAll(() async {
    testTheme = await PdfFonts.loadTheme();
    person = PdfTestHelper.makePerson(id: 1, wasPrinted: true);
  });

  /// Page count of a full-print build (getPdfPages path).
  Future<int> fullPrintPageCount(List<MemoryZaznam> records) async {
    final t = GeneratePdfTemplate();
    final pages = await t.getPdfPages(
      theme: testTheme,
      osoba: person,
      zaznamList: records,
    );
    final doc = pw.Document();
    for (final page in pages) {
      doc.addPage(page);
    }
    await doc.save();
    return doc.document.pdfPageList.pages.length;
  }

  /// Max records that fit on page 1 of a FULL print (header consumes space).
  Future<int> fullPrintPage1Capacity() async {
    for (int i = 1; i < 100; i++) {
      final records = PdfTestHelper.makeRecords(count: i, personId: 1);
      if (await fullPrintPageCount(records) > 1) return i - 1;
    }
    return 18;
  }

  /// Max records that fill exactly [target] pages of a FULL print.
  Future<int> fullPrintCapacityForPages(int target) async {
    final cap = await fullPrintPage1Capacity();
    for (int i = cap * target; i < cap * target + cap + 10; i++) {
      final records = PdfTestHelper.makeRecords(count: i, personId: 1);
      if (await fullPrintPageCount(records) > target) return i - 1;
    }
    return cap * target;
  }

  /// Builds the S3 scenario: `cap` full-print records printed + 1 new.
  /// Returns the full-print doc, the append result, and the opened append doc.
  Future<({PdfDocument fullDoc, AppendBuildResult appendResult, PdfDocument appendDoc})>
      buildS3() async {
    final cap = await fullPrintPage1Capacity();
    final records = PdfTestHelper.makeRecords(count: cap + 1, personId: 1);
    for (int i = 0; i < cap; i++) {
      records[i].isPrinted = true;
    }

    final t = GeneratePdfTemplate();
    final pages = await t.getPdfPages(
      theme: testTheme,
      osoba: person,
      zaznamList: records,
    );
    final fullDoc = pw.Document();
    for (final page in pages) {
      fullDoc.addPage(page);
    }
    final fullBytes = await fullDoc.save();

    final appendResult = await t.analyzeAndBuildAppend(
      theme: testTheme,
      osoba: person,
      zaznamList: records,
      validate: false,
    );

    return (
      fullDoc: PdfDocument.open(Uint8List.fromList(fullBytes)),
      appendResult: appendResult,
      appendDoc:
          PdfDocument.open(Uint8List.fromList(appendResult.pdfBytes)),
    );
  }

  /// 'Záznam' title runs of a page, sorted top→bottom then left→right.
  /// A missing page (pageIndex >= pageCount) yields an empty list.
  Future<List<PdfTextRun>> anchorRuns(PdfDocument doc, int pageIndex) async {
    if (pageIndex >= doc.pageCount) return [];
    final runs = await extractTextRuns(doc, pageIndex);
    final anchors =
        runs.where((r) => r.text.contains('Záznam')).toList();
    anchors.sort((a, b) {
      final byY = b.transform.f.compareTo(a.transform.f);
      return byY != 0 ? byY : a.transform.e.compareTo(b.transform.e);
    });
    return anchors;
  }

  /// Side borders of a page: vertical segments >= 20pt from strokes with
  /// VISIBLE ink (white-transparent proxy strokes are excluded).
  Future<List<Segment>> visibleSideBorders(PdfDocument doc, int pageIndex) async {
    final strokes = await extractStrokes(doc, pageIndex);
    final visible = strokes.where((s) => isVisibleInk(s.color)).toList();
    final segments = allSegments(visible);
    return segments.where((s) => s.isVertical && s.span >= 20).toList();
  }

  group('PdfPageScopedDecoration predicate', () {
    test('isVisibleOnPage: null visiblePages = every page', () {
      final deco = PdfPageScopedDecoration(visiblePages: null);
      expect(deco.isVisibleOnPage(1), isTrue);
      expect(deco.isVisibleOnPage(2), isTrue);
      expect(deco.isVisibleOnPage(99), isTrue);
    });

    test('isVisibleOnPage: page set restricts pages', () {
      final deco = PdfPageScopedDecoration(visiblePages: {2, 3});
      expect(deco.isVisibleOnPage(1), isFalse);
      expect(deco.isVisibleOnPage(2), isTrue);
      expect(deco.isVisibleOnPage(3), isTrue);
      expect(deco.isVisibleOnPage(4), isFalse);
    });
  });

  group('Append/full print alignment', () {
    test('A: page-count parity (append final pages == full print pages)', () async {
      final s3 = await buildS3();

      expect(s3.fullDoc.pageCount, 2,
          reason: 'Sanity: S3 has `cap` printed + 1 new record, which must '
              'span 2 full-print pages. Actual full-print page count: '
              '${s3.fullDoc.pageCount}.');

      expect(s3.appendResult.analysis.finalPages, s3.fullDoc.pageCount,
          reason: 'Append and full print must agree on total page count for '
              'the same records. Append analysis says '
              '${s3.appendResult.analysis.finalPages} page(s), full print '
              'renders ${s3.fullDoc.pageCount} page(s). A mismatch means '
              'append packs raw (unboxed) rows more densely than full print, '
              'so printed and newly printed content land on different pages.');
    });

    test('B: record position parity (same X/Y on every page)', () async {
      final s3 = await buildS3();

      expect(s3.fullDoc.pageCount, greaterThanOrEqualTo(2),
          reason: 'S3 must span 2 pages so both modes have a continuation '
              'page to compare.');

      for (var pageIndex = 0; pageIndex < s3.fullDoc.pageCount; pageIndex++) {
        final fullAnchors = await anchorRuns(s3.fullDoc, pageIndex);
        final appendAnchors = await anchorRuns(s3.appendDoc, pageIndex);

        expect(fullAnchors.length, appendAnchors.length,
            reason: 'Page ${pageIndex + 1}: append renders '
                '${appendAnchors.length} record title(s) but full print '
                'renders ${fullAnchors.length}. Append without the record-box '
                'padding packs more rows per page, so the record layout '
                'diverges from full print.');

        for (var i = 0; i < fullAnchors.length; i++) {
          final fx = fullAnchors[i].transform.e;
          final fy = fullAnchors[i].transform.f;
          final ax = appendAnchors[i].transform.e;
          final ay = appendAnchors[i].transform.f;
          expect(ax, closeTo(fx, 1.0),
              reason: 'Page ${pageIndex + 1}, record ${i + 1}: append X '
                  '($ax) differs from full print X ($fx) by more than 1pt. '
                  'Append rows are rendered without the record box padding '
                  '(8pt), shifting them left.');
          expect(ay, closeTo(fy, 1.0),
              reason: 'Page ${pageIndex + 1}, record ${i + 1}: append Y '
                  '($ay) differs from full print Y ($fy) by more than 1pt. '
                  'Append rows are rendered without the record box top '
                  'border/padding, shifting them up.');
        }
      }
    });

    test('C: border extent parity on the final page', () async {
      final s3 = await buildS3();
      final fullFinal = s3.fullDoc.pageCount - 1;
      final appendFinal = s3.appendDoc.pageCount - 1;

      final appendSides = await visibleSideBorders(s3.appendDoc, appendFinal);
      expect(appendSides, isNotEmpty,
          reason: 'The final page of append (page ${appendFinal + 1}) must '
              'carry visible side borders. Pre-fix append has no new page at '
              'all (page-count drift), so the final page is a baseline page '
              'with zero border ink.');

      final fullSides = await visibleSideBorders(s3.fullDoc, fullFinal);
      expect(fullSides, isNotEmpty,
          reason: 'The final page of full print (page ${fullFinal + 1}) must '
              'carry visible side borders.');

      double minOf(double Function(Segment) f) =>
          fullSides.map(f).reduce((a, b) => a < b ? a : b);
      double maxOf(double Function(Segment) f) =>
          fullSides.map(f).reduce((a, b) => a > b ? a : b);
      final fMinY = minOf((s) => s.y0 < s.y1 ? s.y0 : s.y1);
      final fMaxY = maxOf((s) => s.y0 > s.y1 ? s.y0 : s.y1);
      final fLeftX = minOf((s) => s.x0);
      final fRightX = maxOf((s) => s.x0);

      double aMinOf(double Function(Segment) f) =>
          appendSides.map(f).reduce((a, b) => a < b ? a : b);
      double aMaxOf(double Function(Segment) f) =>
          appendSides.map(f).reduce((a, b) => a > b ? a : b);
      final aMinY = aMinOf((s) => s.y0 < s.y1 ? s.y0 : s.y1);
      final aMaxY = aMaxOf((s) => s.y0 > s.y1 ? s.y0 : s.y1);
      final aLeftX = aMinOf((s) => s.x0);
      final aRightX = aMaxOf((s) => s.x0);

      expect(aMinY, closeTo(fMinY, 1.0),
          reason: 'Final-page side border top Y differs between append '
              '($aMinY) and full print ($fMinY).');
      expect(aMaxY, closeTo(fMaxY, 1.0),
          reason: 'Final-page side border bottom Y differs between append '
              '($aMaxY) and full print ($fMaxY).');
      expect(aLeftX, closeTo(fLeftX, 1.0),
          reason: 'Final-page left border X differs between append '
              '($aLeftX) and full print ($fLeftX).');
      expect(aRightX, closeTo(fRightX, 1.0),
          reason: 'Final-page right border X differs between append '
              '($aRightX) and full print ($fRightX).');

      // Borders hug content — they must NOT run the full page height.
      for (final (label, sides) in [
        ('full print', fullSides),
        ('append', appendSides),
      ]) {
        final minY = sides
            .map((s) => s.y0 < s.y1 ? s.y0 : s.y1)
            .reduce((a, b) => a < b ? a : b);
        final maxY = sides
            .map((s) => s.y0 > s.y1 ? s.y0 : s.y1)
            .reduce((a, b) => a > b ? a : b);
        expect(maxY - minY, lessThan(pdf.PdfPageFormat.a4.height * 0.5),
            reason: '$label final-page side borders span '
                '${(maxY - minY).toStringAsFixed(1)}pt — more than half the '
                'A4 height. Borders must hug the record content, not run the '
                'full page height (full-height borders are the append '
                'buildBackground artifact).');
      }

      // Top border: a black horizontal stroke spanning >= 90% of the box width
      // in the top half of the page.
      for (final (label, doc, finalIdx) in [
        ('full print', s3.fullDoc, fullFinal),
        ('append', s3.appendDoc, appendFinal),
      ]) {
        final strokes = await extractStrokes(doc, finalIdx);
        final visible = strokes.where((s) => isVisibleInk(s.color)).toList();
        final segments = allSegments(visible);
        final b = bbox(segments);
        final topLines = b == null
            ? <Segment>[]
            : segments
                .where((s) =>
                    s.isHorizontal &&
                    s.span >= (b.$2 - b.$1) * 0.9 &&
                    s.y0 >= (b.$3 + b.$4) / 2)
                .toList();
        expect(topLines, isNotEmpty,
            reason: '$label final page (page ${finalIdx + 1}) must have a '
                'visible top border (horizontal stroke spanning >= 90% of the '
                'record box width in the top half). Pre-fix append draws the '
                'top border as a header-slot bar only on new pages, which are '
                'missing here.${b == null ? '' : renderPageStructure(strokes, segments)}');
      }
    });

    test('D: zero visible ink on baseline pages (already on paper)', () async {
      final cap2 = await fullPrintCapacityForPages(2);
      final records = PdfTestHelper.makeRecords(count: cap2 + 1, personId: 1);
      for (int i = 0; i < cap2; i++) {
        records[i].isPrinted = true;
      }

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
        validate: false,
      );

      expect(result.analysis.baselinePages, 2,
          reason: 'S6 scenario must start from a 2-page baseline. Analysis: '
              '${result.analysis}');

      final doc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));

      for (var i = 0; i < result.analysis.baselinePages; i++) {
        final runs = await extractTextRuns(doc, i);
        final badRuns = runs.where((r) => isVisibleInk(r.color)).toList();
        expect(badRuns, isEmpty,
            reason: 'Baseline page ${i + 1} is already on paper — any '
                'non-white text double-prints and smears. Found '
                '${badRuns.length} visible run(s), e.g. '
                '${badRuns.take(3).map((r) => r.text).join(', ')}. Pre-fix '
                'the page-1 header re-inks because hideHeaderOnPage is '
                'evaluated in build where pageNumber throws (falls back to '
                '1, only correct for a 1-page baseline).');

        final strokes = await extractStrokes(doc, i);
        final badStrokes =
            strokes.where((s) => isVisibleInk(s.color)).toList();
        expect(badStrokes, isEmpty,
            reason: 'Baseline page ${i + 1} must have no visible border '
                'strokes (borders already on paper). Found '
                '${badStrokes.length}.');

        final fills = await extractFills(doc, i);
        final badFills = fills.where((f) => isVisibleInk(f.color)).toList();
        expect(badFills, isEmpty,
            reason: 'Baseline page ${i + 1} must have no visible fills '
                '(footer bar already on paper). Found ${badFills.length}.');
      }
    });

    test('E: new pages fully inked (records + borders)', () async {
      final s3 = await buildS3();
      final fullFinal = s3.fullDoc.pageCount - 1;
      final appendFinal = s3.appendDoc.pageCount - 1;

      for (final (label, doc, finalIdx) in [
        ('full print', s3.fullDoc, fullFinal),
        ('append', s3.appendDoc, appendFinal),
      ]) {
        final runs = await extractTextRuns(doc, finalIdx);
        expect(runs.any((r) => isVisibleInk(r.color)), isTrue,
            reason: '$label final page (page ${finalIdx + 1}) must contain at '
                'least one visible (black) record run — new pages carry ink.');

        final strokes = await extractStrokes(doc, finalIdx);
        expect(strokes.any((s) => isVisibleInk(s.color)), isTrue,
            reason: '$label final page (page ${finalIdx + 1}) must contain at '
                'least one visible (black) border stroke — new pages get '
                'record-box borders. Pre-fix append\'s final page is the '
                'baseline page, whose borders are transparent (already on '
                'paper), so it has black text but zero black strokes.');
      }
    });
  });
}
