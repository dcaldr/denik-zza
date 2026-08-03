import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:denik_zza/print_ops2/models/append_analysis.dart';
import 'package:denik_zza/print_ops2/models/append_build_result.dart';
import 'package:denik_zza/print_ops2/models/doc_with_count.dart';
import 'package:denik_zza/print_ops2/models/person_print_state.dart';
import 'package:denik_zza/print_ops2/models/toggle_impact.dart';
import 'package:denik_zza/print_ops2/print_pdf_header.dart';
import 'package:denik_zza/print_ops2/pdf_header_section.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

MemoryOsoba _person(int id, {String name = 'Jan', String surname = 'Novak'}) {
  final p = MemoryOsoba.basic(name, surname);
  p.id = id;
  p.wasPrinted = false;
  return p;
}

MemoryZaznam _record(int id, {int patientId = 1, String? title, bool printed = false}) {
  final r = MemoryZaznam(title, 'desc', null, id, -1, patientId);
  r.isPrinted = printed;
  r.casZaznamu = DateTime(2025, 6, 15, 10, 30);
  return r;
}

void main() {
  group('AppendAnalysis', () {
    test('first print (baseline=0)', () {
      final a = AppendAnalysis(baselinePages: 0, pagesAfterFirst: 1, finalPages: 1);
      expect(a.reusedLastPage, false);
      expect(a.insertionPage, 1);
      expect(a.hideHeaderOnPage, isNull);
      expect(a.newPages, {1});
      expect(a.additionalPages, 1);
      expect(a.getAppendModeDescription(), contains('První tisk'));
    });

    test('append reuses last page', () {
      final a = AppendAnalysis(baselinePages: 2, pagesAfterFirst: 2, finalPages: 3);
      expect(a.reusedLastPage, true);
      expect(a.insertionPage, 2);
      expect(a.hideHeaderOnPage, 2);
      expect(a.newPages, {3});
      expect(a.additionalPages, 1);
      expect(a.getAppendModeDescription(), contains('Pokračování'));
    });

    test('append adds new page', () {
      final a = AppendAnalysis(baselinePages: 1, pagesAfterFirst: 2, finalPages: 3);
      expect(a.reusedLastPage, false);
      expect(a.insertionPage, 2);
      expect(a.hideHeaderOnPage, 1);
      expect(a.newPages, {2, 3});
      expect(a.additionalPages, 2);
      expect(a.getAppendModeDescription(), contains('Nová strana'));
    });

    test('fromPageCounts factory matches direct constructor', () {
      final direct = AppendAnalysis(baselinePages: 1, pagesAfterFirst: 2, finalPages: 3);
      final factory = AppendAnalysis.fromPageCounts(baselinePages: 1, pagesAfterFirst: 2, finalPages: 3);
      expect(direct.reusedLastPage, factory.reusedLastPage);
      expect(direct.insertionPage, factory.insertionPage);
      expect(direct.newPages, factory.newPages);
    });

    test('toString contains all fields', () {
      final a = AppendAnalysis(baselinePages: 0, pagesAfterFirst: 1, finalPages: 1);
      final s = a.toString();
      expect(s, contains('baseline'));
      expect(s, contains('final'));
      expect(s, contains('newPages'));
    });

    test('additionalPages is 0 when no new pages', () {
      final a = AppendAnalysis(baselinePages: 2, pagesAfterFirst: 2, finalPages: 2);
      expect(a.additionalPages, 0);
      expect(a.newPages, isEmpty);
    });
  });

  group('AppendBuildResult', () {
    test('stores fields correctly', () {
      final analysis = AppendAnalysis(baselinePages: 1, finalPages: 2, pagesAfterFirst: 1);
      final doc = pw.Document();
      final result = AppendBuildResult(
        analysis: analysis,
        pdfBytes: [1, 2, 3],
        document: doc,
      );
      expect(result.analysis, same(analysis));
      expect(result.pdfBytes, [1, 2, 3]);
      expect(result.document, same(doc));
    });
  });

  group('DocWithCount', () {
    test('stores fields correctly', () {
      final doc = pw.Document();
      final result = DocWithCount(doc, 3, [10, 20, 30]);
      expect(result.document, same(doc));
      expect(result.pageCount, 3);
      expect(result.bytes, [10, 20, 30]);
    });

    test('zero pages', () {
      final doc = pw.Document();
      final result = DocWithCount(doc, 0, []);
      expect(result.pageCount, 0);
      expect(result.bytes, isEmpty);
    });
  });

  group('PrintPdfHeader', () {
    test('delegates to PdfHeaderSection.buildHeader()', () {
      final person = MemoryOsoba.basic('Jan', 'Novak')
        ..datumNarozeni = DateTime(2010, 1, 1);
      final header = PrintPdfHeader(PersonPdfHeaderSection(person));
      final widget = header.buildHeader();
      expect(widget, isA<pw.Widget>());
    });
  });

  group('ToggleImpact', () {
    test('none factory has zero cascade', () {
      final t = ToggleImpact.none();
      expect(t.hasCascade, false);
      expect(t.affectedRecordCount, 0);
      expect(t.affectedRecordIds, isEmpty);
      expect(t.appendStillPossible, true);
      expect(t.requiresFullReprint, false);
    });

    test('hasCascade is true when count > 0', () {
      const t = ToggleImpact(
        affectedRecordCount: 3,
        affectedRecordIds: [10, 20, 30],
        appendStillPossible: false,
        requiresFullReprint: true,
      );
      expect(t.hasCascade, true);
      expect(t.affectedRecordCount, 3);
      expect(t.affectedRecordIds, [10, 20, 30]);
      expect(t.appendStillPossible, false);
      expect(t.requiresFullReprint, true);
    });
  });

  group('PersonPrintState', () {
    test('printedRecordCount counts printed records', () {
      final p = _person(1);
      final records = [
        _record(10, patientId: 1, printed: true),
        _record(11, patientId: 1, printed: false),
        _record(12, patientId: 1, printed: true),
      ];
      final s = PersonPrintState(
        person: p,
        records: records,
        appendPossible: true,
        hasSequenceIssue: false,
      );
      expect(s.printedRecordCount, 2);
      expect(s.totalRecordCount, 3);
    });

    test('displayName combines jmeno and prijmeni', () {
      final p = _person(1, name: 'Marie', surname: 'Svobodová');
      final s = PersonPrintState(
        person: p,
        records: [],
        appendPossible: false,
        hasSequenceIssue: false,
      );
      expect(s.displayName, 'Marie Svobodová');
    });

    test('personPrinted delegates to wasPrinted', () {
      final p = _person(1)..wasPrinted = true;
      final s = PersonPrintState(
        person: p,
        records: [],
        appendPossible: true,
        hasSequenceIssue: false,
      );
      expect(s.personPrinted, true);
    });

    test('personPrinted returns false when wasPrinted is null', () {
      final p = _person(1)..wasPrinted = null;
      final s = PersonPrintState(
        person: p,
        records: [],
        appendPossible: true,
        hasSequenceIssue: false,
      );
      expect(s.personPrinted, false);
    });

    test('equality depends on all fields', () {
      final p = _person(1);
      final r = [_record(10, patientId: 1)];
      final a = PersonPrintState(person: p, records: r, appendPossible: true, hasSequenceIssue: false);
      final b = PersonPrintState(person: p, records: r, appendPossible: true, hasSequenceIssue: false);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('inequality on different appendPossible', () {
      final p = _person(1);
      final r = [_record(10, patientId: 1)];
      final a = PersonPrintState(person: p, records: r, appendPossible: true, hasSequenceIssue: false);
      final b = PersonPrintState(person: p, records: r, appendPossible: false, hasSequenceIssue: false);
      expect(a, isNot(equals(b)));
    });

    test('inequality on different records', () {
      final p = _person(1);
      final a = PersonPrintState(person: p, records: [_record(10, patientId: 1)], appendPossible: true, hasSequenceIssue: false);
      final b = PersonPrintState(person: p, records: [_record(11, patientId: 1)], appendPossible: true, hasSequenceIssue: false);
      expect(a, isNot(equals(b)));
    });
  });
}
