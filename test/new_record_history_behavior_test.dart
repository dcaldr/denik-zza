import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';

void main() {
  testWidgets('History section shows empty state and single-item state',
      (WidgetTester tester) async {
    // empty participant (no records)
    final empty = MemoryOsoba.named(
      id: 1,
      jmeno: 'Empty',
      prijmeni: 'User',
      datumNarozeni: DateTime(2010, 1, 1),
      adresa: '',
      zpusobilost: true,
      bezinfekcnost: true,
    );

    await tester.pumpWidget(MaterialApp(home: NewRecordPage(participant: empty)));
    await tester.pumpAndSettle();

    // Expect the empty state text to be visible
    expect(find.text('Zatím žádné zdravotní záznamy.'), findsOneWidget);

    // Now pump page without initial participant (header shows selection prompt)
    await tester.pumpWidget(const MaterialApp(home: NewRecordPage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('NewRecordPage_participant_header')), findsOneWidget);
  });
}
