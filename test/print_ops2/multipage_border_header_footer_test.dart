import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';
import 'package:denik_zza/print_ops2/models/append_analysis.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  group('AppendAnalysis — newPages', () {
    test('first print: all pages new', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 0,
        pagesAfterFirst: 0,
        finalPages: 2,
      );
      expect(a.newPages, {1, 2});
    });

    test('reused last page: only beyond baseline', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 3,
        pagesAfterFirst: 3,
        finalPages: 4,
      );
      expect(a.newPages, {4});
    });

    test('S3 overflow: page 2 is new', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 1,
        pagesAfterFirst: 2,
        finalPages: 2,
      );
      expect(a.newPages, {2});
    });

    test('all new pages: beyond baseline', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 2,
        pagesAfterFirst: 3,
        finalPages: 4,
      );
      expect(a.newPages, {3, 4});
    });

    test('newPages empty when final equals baseline', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 3,
        pagesAfterFirst: 3,
        finalPages: 3,
      );
      expect(a.newPages, isEmpty);
    });
  });

  group('AppendAnalysis — hideHeaderOnPage', () {
    test('first print: no hiding', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 0,
        pagesAfterFirst: 0,
        finalPages: 2,
      );
      expect(a.hideHeaderOnPage, -1);
    });

    test('append with baseline: hide on last baseline page', () {
      // S3: page 1 full, new record overflows
      final s3 = AppendAnalysis.fromPageCounts(
        baselinePages: 1,
        pagesAfterFirst: 2,
        finalPages: 2,
      );
      expect(s3.hideHeaderOnPage, 1);

      // Reused last page
      final reused = AppendAnalysis.fromPageCounts(
        baselinePages: 3,
        pagesAfterFirst: 3,
        finalPages: 4,
      );
      expect(reused.hideHeaderOnPage, 3);
    });

    test('append to multi-page baseline: hide on last baseline page', () {
      final a = AppendAnalysis.fromPageCounts(
        baselinePages: 2,
        pagesAfterFirst: 3,
        finalPages: 4,
      );
      expect(a.hideHeaderOnPage, 2);
    });
  });

  group('Footer visibility in append mode', () {
    late MemoryOsoba person;
    late pw.ThemeData testTheme;

    setUpAll(() async {
      testTheme = await PdfFonts.loadTheme();
      person = PdfTestHelper.makePerson(id: 1);
    });

    Future<int> findPage1Capacity() async {
      for (int i = 1; i < 100; i++) {
        final records = PdfTestHelper.makeRecords(count: i, personId: 1);
        final t = GeneratePdfTemplate();
        final result = await t.analyzeAndBuildAppend(
          theme: testTheme,
          osoba: person,
          zaznamList: records,
          validate: false,
        );
        if (result.analysis.finalPages > 1) return i - 1;
      }
      return 18; // fallback
    }

    test('S3: page 2 has footer text in PDF', () async {
      final cap = await findPage1Capacity();
      final allRecords = [
        ...PdfTestHelper.makeRecords(count: cap, personId: 1),
        ...PdfTestHelper.makeRecords(
          count: 1,
          personId: 1,
        ).map((r) => r..isPrinted = false),
      ];
      // Mark first batch as printed
      for (int i = 0; i < cap; i++) {
        allRecords[i].isPrinted = true;
      }

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.newPages, contains(2));

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, 2);

      // Page 2 should have footer "Deník ZZA - 2"
      final p2Text = PdfTextExtractor.extract(pdfDoc, 1).text;
      expect(p2Text, contains('Deník ZZA - 2'));
    });

    test('S2: no new pages, no visible footer needed', () async {
      final cap = await findPage1Capacity();
      final used = (cap * 0.5).floor();
      final allRecords = [
        ...PdfTestHelper.makeRecords(count: used, personId: 1),
        ...PdfTestHelper.makeRecords(
          count: 1,
          personId: 1,
        ).map((r) => r..isPrinted = false),
      ];
      // Mark first batch as printed
      for (int i = 0; i < used; i++) {
        allRecords[i].isPrinted = true;
      }

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.newPages, isEmpty);
      expect(result.analysis.reusedLastPage, true);
    });
  });
}
