import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/print_ops2/services/pdf_page_slicer.dart';

class _SliceTestMockService extends PrintCenterService {
  List<MemoryZaznam> records = [];

  @override
  Stream<List<MemoryOsoba>> watchCurrentEventParticipants() => Stream.value([]);

  @override
  Future<List<MemoryZaznam>> getRecords(int id) async => records;
}

void main() {
  test('PrintCenterController.generateCurrentPdf slices sub-PDF when pageIndices provided', () async {
    final mockService = _SliceTestMockService();
    final controller = PrintCenterController(mockService);

    final person = PdfTestHelper.makePerson(id: 1, wasPrinted: false);
    final records = PdfTestHelper.makeRecords(count: 35, personId: 1);

    mockService.records = records;
    await controller.selectParticipant(person);

    // Full document spans >= 2 pages
    final fullBytes = await controller.generateCurrentPdf();
    final fullCount = PdfPageSlicer.getPageCount(fullBytes);
    expect(fullCount, greaterThan(1));

    // Request sub-PDF with only the second page (index 1)
    final slicedBytes = await controller.generateCurrentPdf(pageIndices: [1]);
    final slicedCount = PdfPageSlicer.getPageCount(slicedBytes);
    expect(slicedCount, equals(1));

    controller.dispose();
  });

  test('PrintCenterController.generateCurrentPdf automatically slices append sub-PDF', () async {
    final mockService = _SliceTestMockService();
    final controller = PrintCenterController(mockService);

    // Person was printed, has 3 printed records and 1 unprinted record
    final person = PdfTestHelper.makePerson(id: 1, wasPrinted: true);
    final printedRecords = PdfTestHelper.makeRecords(count: 3, personId: 1);
    for (final r in printedRecords) {
      r.isPrinted = true;
    }
    final unprintedRecord = PdfTestHelper.makeRecords(count: 1, personId: 1).first
      ..idZaznamu = 999
      ..casZaznamu = DateTime.now().add(const Duration(minutes: 10))
      ..isPrinted = false
      ..nazev = 'Nová zpráva';

    mockService.records = [...printedRecords, unprintedRecord];
    await controller.selectParticipant(person);
    controller.changeMode(PrintMode.append);

    // Generate append PDF without specifying pageIndices
    final appendBytes = await controller.generateCurrentPdf();
    final appendPageCount = PdfPageSlicer.getPageCount(appendBytes);

    // Should return exactly the sliced delta pages (1 page in this scenario, not 2 or 3)
    expect(appendPageCount, equals(1));

    controller.dispose();
  });

  test('PrintCenterController.generateCurrentPdf throws StateError if append is impossible', () async {
    final mockService = _SliceTestMockService();
    final controller = PrintCenterController(mockService);

    // Person was NOT printed (first print), but append mode is forced
    final person = PdfTestHelper.makePerson(id: 1, wasPrinted: false);
    final unprintedRecord = PdfTestHelper.makeRecords(count: 1, personId: 1).first
      ..idZaznamu = 101
      ..isPrinted = false;

    mockService.records = [unprintedRecord];
    await controller.selectParticipant(person);
    controller.changeMode(PrintMode.append);

    // Must throw StateError rather than silently falling back to full print and overwriting paper
    expect(
      () => controller.generateCurrentPdf(),
      throwsA(isA<StateError>().having(
        (e) => e.message,
        'message',
        contains('podmínky pro append nejsou splněny'),
      )),
    );

    controller.dispose();
  });
}
