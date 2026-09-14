import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/models/append_analysis.dart';

void main() {
  group('AppendAnalysis', () {
    test('creates analysis from page counts - first print scenario', () {
      final analysis = AppendAnalysis.fromPageCounts(
        baselinePages: 0,
        pagesAfterFirst: 0,
        finalPages: 2,
      );

      expect(analysis.baselinePages, 0);
      expect(analysis.finalPages, 2);
      expect(analysis.reusedLastPage, false);
      expect(analysis.insertionPage, 1); // Should be 1 for first print, not 0
      expect(analysis.hideHeaderOnPage, null);
      expect(analysis.additionalPages, 2);
    });

    test('creates analysis from page counts - reused last page scenario', () {
      final analysis = AppendAnalysis.fromPageCounts(
        baselinePages: 3,
        pagesAfterFirst: 3,
        finalPages: 4,
      );

      expect(analysis.baselinePages, 3);
      expect(analysis.finalPages, 4);
      expect(analysis.reusedLastPage, true);
      expect(analysis.insertionPage, 3);
      expect(analysis.hideHeaderOnPage, 3);
      expect(analysis.additionalPages, 1);
    });

    test('creates analysis from page counts - new page scenario', () {
      final analysis = AppendAnalysis.fromPageCounts(
        baselinePages: 2,
        pagesAfterFirst: 3,
        finalPages: 4,
      );

      expect(analysis.baselinePages, 2);
      expect(analysis.finalPages, 4);
      expect(analysis.reusedLastPage, false);
      expect(analysis.insertionPage, 3);
      expect(analysis.hideHeaderOnPage, 2);
      expect(analysis.additionalPages, 2);
    });

    test('getAppendModeDescription returns correct Czech descriptions', () {
      // First print
      final firstPrint = AppendAnalysis.fromPageCounts(
        baselinePages: 0,
        pagesAfterFirst: 0,
        finalPages: 2,
      );
      expect(firstPrint.getAppendModeDescription(), 'První tisk (2 stran)');

      // Reused last page
      final reusedPage = AppendAnalysis.fromPageCounts(
        baselinePages: 3,
        pagesAfterFirst: 3,
        finalPages: 4,
      );
      expect(reusedPage.getAppendModeDescription(), 'Pokračování na straně 3 (celkem 4 stran)');

      // New page
      final newPage = AppendAnalysis.fromPageCounts(
        baselinePages: 2,
        pagesAfterFirst: 3,
        finalPages: 4,
      );
      expect(newPage.getAppendModeDescription(), 'Nová strana 3 (celkem 4 stran)');
    });

    test('toString returns detailed information', () {
      final analysis = AppendAnalysis.fromPageCounts(
        baselinePages: 2,
        pagesAfterFirst: 3,
        finalPages: 4,
      );

      final str = analysis.toString();
      expect(str, contains('baseline: 2'));
      expect(str, contains('afterFirst: 3'));
      expect(str, contains('final: 4'));
      expect(str, contains('reused: false'));
      expect(str, contains('insertion: 3'));
      expect(str, contains('hideHeader: 2'));
    });

    group('newPages', () {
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

      test('edge case: single baseline, final extends to 3 pages', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 1,
          pagesAfterFirst: 1,
          finalPages: 3,
        );
        expect(a.reusedLastPage, true);
        expect(a.newPages, {2, 3});
        expect(a.insertionPage, 1);
      });
    });

    group('hideHeaderOnPage', () {
      test('first print: no hiding', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 0,
          pagesAfterFirst: 0,
          finalPages: 2,
        );
        expect(a.hideHeaderOnPage, null);
      });

      test('append with baseline: hide on last baseline page', () {
        final s3 = AppendAnalysis.fromPageCounts(
          baselinePages: 1,
          pagesAfterFirst: 2,
          finalPages: 2,
        );
        expect(s3.hideHeaderOnPage, 1);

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

    group('zeroBasedPrintIndices', () {
      test('S1 first print: all pages printed', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 0,
          pagesAfterFirst: 0,
          finalPages: 2,
        );
        expect(a.zeroBasedPrintIndices, [0, 1]);
      });

      test('S2 fits on last page: only last baseline page printed', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 1,
          pagesAfterFirst: 1,
          finalPages: 1,
        );
        expect(a.reusedLastPage, isTrue);
        expect(a.insertionPage, 1);
        expect(a.zeroBasedPrintIndices, [0]);
      });

      test('S3 overflow: baseline page plus new pages printed', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 1,
          pagesAfterFirst: 1,
          finalPages: 2,
        );
        expect(a.reusedLastPage, isTrue);
        expect(a.insertionPage, 1);
        expect(a.zeroBasedPrintIndices, [0, 1]);
      });

      test('S4 new page (no reuse): only new page printed', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 1,
          pagesAfterFirst: 2,
          finalPages: 2,
        );
        expect(a.reusedLastPage, isFalse);
        expect(a.insertionPage, 2);
        expect(a.zeroBasedPrintIndices, [1]);
      });

      test('S5 multi-page fits on last: only last baseline page printed', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 2,
          pagesAfterFirst: 2,
          finalPages: 2,
        );
        expect(a.reusedLastPage, isTrue);
        expect(a.insertionPage, 2);
        expect(a.zeroBasedPrintIndices, [1]);
      });

      test('S6 multi-page overflow: last baseline page plus new pages', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 2,
          pagesAfterFirst: 2,
          finalPages: 3,
        );
        expect(a.reusedLastPage, isTrue);
        expect(a.insertionPage, 2);
        expect(a.zeroBasedPrintIndices, [1, 2]);
      });

      test('S7 multi-page new page (no reuse): only new page printed', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 2,
          pagesAfterFirst: 3,
          finalPages: 3,
        );
        expect(a.reusedLastPage, isFalse);
        expect(a.insertionPage, 3);
        expect(a.zeroBasedPrintIndices, [2]);
      });

      test('empty when finalPages < insertionPage', () {
        final a = AppendAnalysis.fromPageCounts(
          baselinePages: 2,
          pagesAfterFirst: 3,
          finalPages: 0,
        );
        expect(a.zeroBasedPrintIndices, isEmpty);
      });
    });
  });
}
