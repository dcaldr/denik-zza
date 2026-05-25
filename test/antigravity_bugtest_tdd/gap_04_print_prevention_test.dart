import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/print_utils.dart' as print_utils;
import 'package:pdf/widgets.dart' as pw;

void main() {
  group('Gap #4: Blocked Append When No New Records Exist', () {
    MemoryZaznam makeRecord({
      required int id,
      required bool isPrinted,
      int minutesAgo = 60,
    }) {
      return MemoryZaznam.fullNamed(
        idZaznamu: id,
        casZaznamu: DateTime.now().subtract(Duration(minutes: minutesAgo)),
        nazev: 'Test Záznam $id',
        popis: 'Popis $id',
        lecba: null,
        isPrinted: isPrinted,
        idAuthor: 1,
        idPacient: 1,
        poznamka: null,
        teplota: null,
        obrazekPath: null,
      );
    }

    test(
        'Scenario G4a: canAppend returns false when all records already printed',
        () {
      // Setup: participant who was printed (wasPrinted = true)
      // with 3 records all having isPrinted = true
      final participant = MemoryOsoba.basic('TestJan', 'Novák')
        ..wasPrinted = true;

      final records = <MemoryZaznam>[
        makeRecord(id: 1, isPrinted: true, minutesAgo: 180),
        makeRecord(id: 2, isPrinted: true, minutesAgo: 120),
        makeRecord(id: 3, isPrinted: true, minutesAgo: 60),
      ];

      // Act: check if append is possible
      final template = GeneratePdfTemplate.named(
        osoba: participant,
        zaznamList: records,
      );
      final canAppend = template.canAppend();

      // Assert (GREEN - this guard logic IS correct): canAppend should be false
      // because all records are already printed, there's nothing new to append.
      expect(
        canAppend,
        isFalse,
        reason:
            'canAppend should be false when all records are already printed. '
            'There are no new records to add in append mode.',
      );
    });

    test(
        'Scenario G4a (utility level): canAppendPrint returns false when all flags are true',
        () {
      // Direct unit test of the utility function — confirming it correctly prevents append.
      final allPrinted = [true, true, true];
      final result = print_utils.canAppendPrint(
        wasPrinted: true,
        isPrintedFlags: allPrinted,
      );

      // GREEN: the utility correctly returns false
      expect(
        result,
        isFalse,
        reason: 'canAppendPrint must return false when all records are printed.',
      );
    });

    test(
        'Scenario G4a (RED): Attempt to print append with no unprinted records throws an exception',
        () async {
      // This exposes the gap: when canAppend() is false,
      // attempting to build the append PDF should throw an exception.
      // Instead, the current implementation allows it and generates a blank PDF.
      final participant = MemoryOsoba.basic('TestJan', 'Novák')
        ..id = 1
        ..wasPrinted = true;

      final records = <MemoryZaznam>[
        makeRecord(id: 1, isPrinted: true), // already printed
      ];

      final template = GeneratePdfTemplate.named(
        osoba: participant,
        zaznamList: records,
      );

      // Verify the gate logic correctly detects the condition
      expect(
        template.canAppend(),
        isFalse,
        reason:
            'All 1 record is already printed — no append content available.',
      );

      // RED: We assert that analyzeAndBuildAppend throws a StateError when there are no unprinted records.
      // But because the current implementation allows it and generates an empty/blank PDF, this test will fail (making it RED).
      expect(
        () => template.analyzeAndBuildAppend(
          theme: pw.ThemeData.withFont(),
          osoba: participant,
          zaznamList: records,
        ),
        throwsA(isA<StateError>()),
        reason:
            'Expected analyzeAndBuildAppend to throw StateError or block when there are no unprinted records '
            '(canAppend is false), but it allowed the generation of a blank/empty PDF.',
      );
    });
  });
}
