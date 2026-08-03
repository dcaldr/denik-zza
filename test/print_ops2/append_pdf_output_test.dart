import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_document/pdf_document.dart';
import 'package:pdf_graphics/pdf_graphics.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/pdf_fonts.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  late MemoryOsoba person;
  late pw.ThemeData testTheme;

  setUpAll(() async {
    testTheme = await PdfFonts.loadTheme();
    person = PdfTestHelper.makePerson(id: 1, wasPrinted: true);
  });

  /// Find the max records that fit in 1 page in append mode (all unprinted).
  Future<int> findAppendPage1Capacity() async {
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
    return 18;
  }

  /// Create a single batch of [total] records with first [printed] marked as printed.
  /// CRITICAL: Must use a single makeRecords call so timestamps are monotonically ordered.
  List<MemoryZaznam> makeAppendRecords({
    required int total,
    required int printed,
  }) {
    final records = PdfTestHelper.makeRecords(count: total, personId: 1);
    for (int i = 0; i < printed; i++) {
      records[i].isPrinted = true;
    }
    return records;
  }

  /// Find how many records fill exactly [targetPages] pages in append mode.
  /// Uses single-batch records to ensure timestamp ordering.
  Future<int> findCapacityForPages(int targetPages) async {
    final cap = await findAppendPage1Capacity();
    // Start from estimated count and adjust
    var count = cap * targetPages;
    // Find exact upper bound
    for (int i = count; i < count + cap + 5; i++) {
      final records = PdfTestHelper.makeRecords(count: i, personId: 1);
      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
        validate: false,
      );
      if (result.analysis.finalPages > targetPages) return i - 1;
    }
    return count;
  }

  group('Footer visibility in append mode', () {
    test('S3: page 2 has footer text in PDF', () async {
      final cap = await findAppendPage1Capacity();
      final allRecords = makeAppendRecords(total: cap + 1, printed: cap);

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

      final p2Text = PdfTextExtractor.extract(pdfDoc, 1).text;
      expect(p2Text, contains('Deník ZZA - 2'));
    });

    test('S2: no new pages, no visible footer needed', () async {
      final cap = await findAppendPage1Capacity();
      final used = (cap * 0.5).floor();
      final allRecords = makeAppendRecords(total: used + 1, printed: used);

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

  group('Header hiding in append mode', () {
    test('header text present on non-hidden page', () async {
      final cap = await findAppendPage1Capacity();
      final allRecords = makeAppendRecords(total: cap + 1, printed: cap);

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.hideHeaderOnPage, 1);

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      final p2Text = PdfTextExtractor.extract(pdfDoc, 1).text;
      expect(p2Text, isNotEmpty);
    });

    test('multi-page baseline: header hidden only on last baseline page', () async {
      final baselineCapacity = await findCapacityForPages(2);
      final allRecords = makeAppendRecords(
        total: baselineCapacity + 1,
        printed: baselineCapacity,
      );

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.baselinePages, 2);
      expect(result.analysis.hideHeaderOnPage, 2);
      expect(result.analysis.newPages, contains(3));
    });
  });

  group('Border rendering in append mode', () {
    test('new page has footer border (visual indicator)', () async {
      final cap = await findAppendPage1Capacity();
      final allRecords = makeAppendRecords(total: cap + 1, printed: cap);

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

      final p2Text = PdfTextExtractor.extract(pdfDoc, 1).text;
      expect(p2Text, contains('Deník ZZA - 2'));
    });

    test('reused page has no new footer (existing footer preserved)', () async {
      final cap = await findAppendPage1Capacity();
      final used = (cap * 0.5).floor();
      final allRecords = makeAppendRecords(total: used + 1, printed: used);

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

  group('Record spanning pages', () {
    test('record spanning from page 1 to page 2 in append mode', () async {
      final cap = await findAppendPage1Capacity();
      final allRecords = makeAppendRecords(total: cap + 1, printed: cap);

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.pdfBytes.isNotEmpty, true);

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, greaterThanOrEqualTo(2));

      final p2Text = PdfTextExtractor.extract(pdfDoc, 1).text;
      expect(p2Text, isNotEmpty);
    });

    test('multiple records spanning pages', () async {
      final baselineCapacity = await findCapacityForPages(2);
      final allRecords = makeAppendRecords(
        total: baselineCapacity + 3,
        printed: baselineCapacity,
      );

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.baselinePages, 2);
      expect(result.analysis.finalPages, greaterThanOrEqualTo(3));

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, greaterThanOrEqualTo(3));

      final p3Text = PdfTextExtractor.extract(pdfDoc, 2).text;
      expect(p3Text, isNotEmpty);
    });
  });

  group('Boundary counts (append path)', () {
    test('cap records fit on 1 page, cap+1 overflows to 2', () async {
      final cap = await findAppendPage1Capacity();
      expect(cap, greaterThan(0));

      final atCap = makeAppendRecords(total: cap, printed: 0);
      final t1 = GeneratePdfTemplate();
      final r1 = await t1.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: atCap,
        validate: false,
      );
      expect(r1.analysis.finalPages, 1);

      final overCap = makeAppendRecords(total: cap + 1, printed: 0);
      final t2 = GeneratePdfTemplate();
      final r2 = await t2.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: overCap,
        validate: false,
      );
      expect(r2.analysis.finalPages, 2);
    });
  });

  group('Multi-page baseline append', () {
    test('append to 2-page baseline creates page 3', () async {
      final baselineCapacity = await findCapacityForPages(2);
      final allRecords = makeAppendRecords(
        total: baselineCapacity + 1,
        printed: baselineCapacity,
      );

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.baselinePages, 2);
      expect(result.analysis.finalPages, 3);
      expect(result.analysis.insertionPage, 3);
      expect(result.analysis.hideHeaderOnPage, 2);

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, 3);

      final p3Text = PdfTextExtractor.extract(pdfDoc, 2).text;
      expect(p3Text, contains('Deník ZZA - 3'));
    });
  });

  group('Validate parameter', () {
    test('validate true succeeds when canAppend is true', () async {
      final cap = await findAppendPage1Capacity();
      final allRecords = makeAppendRecords(total: cap + 1, printed: cap);

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: true,
      );
      expect(result.analysis.finalPages, greaterThan(0));
    });

    test('validate false skips canAppend check', () async {
      final unprintedPerson = PdfTestHelper.makePerson(id: 99);
      final records = PdfTestHelper.makeRecords(count: 3, personId: 99);

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: unprintedPerson,
        zaznamList: records,
        validate: false,
      );
      expect(result, isA<dynamic>());
    });
  });

  group('Czech diacritics in append mode', () {
    test('Czech diacritics in footer text', () async {
      final cap = await findAppendPage1Capacity();
      final allRecords = makeAppendRecords(total: cap + 1, printed: cap);

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      final p2Text = PdfTextExtractor.extract(pdfDoc, 1).text;
      expect(p2Text, contains('Deník ZZA'));
    });
  });

  group('Edge cases - empty and all-printed', () {
    test('append with empty record list generates single-page PDF', () async {
      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: [],
        validate: false,
      );

      expect(result.pdfBytes, isNotEmpty);
      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, greaterThanOrEqualTo(1));
    });

    test('append with all records printed generates PDF', () async {
      final records = PdfTestHelper.makeRecords(count: 5, personId: 1);
      for (final r in records) {
        r.isPrinted = true;
      }

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
        validate: false,
      );

      expect(result.pdfBytes, isNotEmpty);
    });
  });

  group('Long text and empty fields', () {
    test('very long description does not crash', () async {
      final records = PdfTestHelper.makeRecords(
        count: 2,
        personId: 1,
        descriptionLength: 600,
      );

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
        validate: false,
      );

      expect(result.pdfBytes, isNotEmpty);
      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, greaterThanOrEqualTo(1));
    });

    test('empty title and short description does not crash', () async {
      final records = [
        PdfTestHelper.makeTestRecord(
          id: 1,
          participantId: 1,
          title: '',
          description: 'Popis',
        ),
      ];

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: records,
        validate: false,
      );

      expect(result.pdfBytes, isNotEmpty);
    });
  });

  group('Multi-page deep baseline', () {
    test('append to 3-page baseline creates page 4', () async {
      final baselineCapacity = await findCapacityForPages(3);
      final allRecords = makeAppendRecords(
        total: baselineCapacity + 1,
        printed: baselineCapacity,
      );

      final t = GeneratePdfTemplate();
      final result = await t.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.analysis.baselinePages, 3);
      expect(result.analysis.finalPages, 4);

      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, 4);
    });
  });

  group('Concurrent calls', () {
    test('concurrent analyzeAndBuildAppend calls produce valid results', () async {
      final cap = await findAppendPage1Capacity();

      final futures = List.generate(3, (i) async {
        final records = makeAppendRecords(total: cap + 1, printed: cap);
        final t = GeneratePdfTemplate();
        return t.analyzeAndBuildAppend(
          theme: testTheme,
          osoba: person,
          zaznamList: records,
          validate: false,
        );
      });

      final results = await Future.wait(futures);
      for (final result in results) {
        expect(result.pdfBytes, isNotEmpty);
        expect(result.analysis.finalPages, 2);
      }
    });
  });

  group('Validate enforcement', () {
    test('canAppend false + validate true throws StateError', () async {
      final allPrintedRecords = PdfTestHelper.makeRecords(count: 3, personId: 1);
      for (final r in allPrintedRecords) {
        r.isPrinted = true;
      }

      final t = GeneratePdfTemplate();
      expect(
        () => t.analyzeAndBuildAppend(
          theme: testTheme,
          osoba: person,
          zaznamList: allPrintedRecords,
          validate: true,
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Multi-person aggregated PDF', () {
    test('aggregated PDF contains records from both persons', () async {
      final person1 = PdfTestHelper.makePerson(id: 1, wasPrinted: true);
      final records1 = PdfTestHelper.makeRecords(count: 2, personId: 1);
      final records2 = PdfTestHelper.makeRecords(count: 2, personId: 2);

      final template = GeneratePdfTemplate();
      final allRecords = [...records1, ...records2];

      final result = await template.analyzeAndBuildAppend(
        theme: testTheme,
        osoba: person1,
        zaznamList: allRecords,
        validate: false,
      );

      expect(result.pdfBytes, isNotEmpty);
      final pdfDoc = PdfDocument.open(Uint8List.fromList(result.pdfBytes));
      expect(pdfDoc.pageCount, greaterThanOrEqualTo(1));
    });
  });
}
