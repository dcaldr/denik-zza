import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/dev/utils/pdf_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Print PDF page counts', () {
    test('minimal header — records yield expected pages', () async {
      final person = PdfTestHelper.makePerson(id: 1);

      final one = await PdfTestHelper.countPages(
        person: person,
        records: PdfTestHelper.makeRecords(count: 1, personId: 1),
      );
      final two = await PdfTestHelper.countPages(
        person: person,
        records: PdfTestHelper.makeRecords(count: 2, personId: 1),
      );
      final three = await PdfTestHelper.countPages(
        person: person,
        records: PdfTestHelper.makeRecords(count: 3, personId: 1),
      );

      expect(one, 1);
      expect(two, 1);
      expect(three, 1);
    });

    test('realistic header with omezeni and lek yields expected pages',
        () async {
      final person = PdfTestHelper.makeDevPerson(id: 2);
      final omezeni = PdfTestHelper.makeOmezeniList(count: 3, personId: 2);
      final leky = PdfTestHelper.makeLekList(count: 3, personId: 2);

      final one = await PdfTestHelper.countPages(
        person: person,
        records: PdfTestHelper.makeRecords(count: 1, personId: 2),
        omezeniList: omezeni,
        lekList: leky,
      );
      final two = await PdfTestHelper.countPages(
        person: person,
        records: PdfTestHelper.makeRecords(count: 2, personId: 2),
        omezeniList: omezeni,
        lekList: leky,
      );
      final three = await PdfTestHelper.countPages(
        person: person,
        records: PdfTestHelper.makeRecords(count: 3, personId: 2),
        omezeniList: omezeni,
        lekList: leky,
      );

      expect(one, 1);
      expect(two, 1);
      expect(three, 1);
    });

    test('heavy header capacity — fewer records than minimal header',
        () async {
      final person = PdfTestHelper.makeDevPerson(id: 3);

      final minimalBoundary = await PdfTestHelper.findBoundary(
        person: person,
      );

      final heavyBoundary = await PdfTestHelper.findBoundary(
        person: person,
        omezeniList: PdfTestHelper.makeOmezeniList(count: 5, personId: 3),
        lekList: PdfTestHelper.makeLekList(count: 5, personId: 3),
      );

      expect(heavyBoundary.page1Capacity,
          lessThanOrEqualTo(minimalBoundary.page1Capacity));
      expect(heavyBoundary.page1Capacity, greaterThan(0));
    });

    test('omezeni and lek list length affects capacity', () async {
      final person = PdfTestHelper.makeDevPerson(id: 4);

      final minimal = await PdfTestHelper.findBoundary(person: person);

      final withOmezeni = await PdfTestHelper.findBoundary(
        person: person,
        omezeniList: PdfTestHelper.makeOmezeniList(count: 5, personId: 4),
      );

      final withBoth = await PdfTestHelper.findBoundary(
        person: person,
        omezeniList: PdfTestHelper.makeOmezeniList(count: 5, personId: 4),
        lekList: PdfTestHelper.makeLekList(count: 5, personId: 4),
      );

      expect(minimal.page1Capacity,
          greaterThanOrEqualTo(withOmezeni.page1Capacity));
      expect(withOmezeni.page1Capacity,
          greaterThanOrEqualTo(withBoth.page1Capacity));
      expect(withBoth.page1Capacity, greaterThan(0));
    });
  });
}
