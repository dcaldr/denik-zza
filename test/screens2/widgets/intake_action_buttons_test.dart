import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/widgets/intake_bottom_row.dart';

void main() {
  final participant = MemoryOsoba.basic('Test', 'Participant');

  Widget buildTestWidget({MemoryOsoba? person}) {
    return MaterialApp(
      home: IntakeBottomRow(
        selectedPerson: person ?? participant,
        handleSave: (_) async {},
        onCancel: () {},
      ),
    );
  }

  void setViewport(WidgetTester tester, double width) {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Finder button(String key) => find.byKey(Key(key));

  testWidgets('desktop actions place cancel before save actions',
      (tester) async {
    setViewport(tester, 900);
    await tester.pumpWidget(buildTestWidget());

    final cancelLeft = tester.getTopLeft(button('IntakeForm_cancel_button')).dx;
    final saveLeft = tester.getTopLeft(button('IntakeBottomRow_save_button')).dx;
    final arrivedLeft =
        tester.getTopLeft(button('IntakeForm_saveAndArrived_button')).dx;

    expect(cancelLeft, lessThan(saveLeft));
    expect(saveLeft, lessThan(arrivedLeft));
  });

  testWidgets('mobile actions use a primary-first vertical column',
      (tester) async {
    setViewport(tester, 400);
    await tester.pumpWidget(buildTestWidget());

    final arrivedTop =
        tester.getTopLeft(button('IntakeForm_saveAndArrived_button')).dy;
    final saveTop = tester.getTopLeft(button('IntakeBottomRow_save_button')).dy;
    final cancelTop = tester.getTopLeft(button('IntakeForm_cancel_button')).dy;

    expect(arrivedTop, lessThan(saveTop));
    expect(saveTop, lessThan(cancelTop));
    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(tester.getSize(button('IntakeForm_saveAndArrived_button')).width,
      lessThanOrEqualTo(400));
  });

  testWidgets('actions keep their save and cancel callback identities',
      (tester) async {
    final calls = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: IntakeBottomRow(
          selectedPerson: participant,
          handleSave: (arrived) async {
            calls.add(arrived == true ? 'arrived' : (arrived == false ? 'not_arrived' : 'saved'));
          },
          onCancel: () => calls.add('cancelled'),
        ),
      ),
    );

    await tester.tap(button('IntakeForm_saveAndArrived_button'));
    await tester.tap(button('IntakeBottomRow_save_button'));
    await tester.tap(button('IntakeForm_cancel_button'));
    await tester.pump();

    expect(calls, ['arrived', 'saved', 'cancelled']);
  });

  testWidgets('shows orange not-arrived button when person already arrived',
      (tester) async {
    final arrivedPerson = MemoryOsoba.basic('Arrived', 'Person');
    arrivedPerson.prisel = true;

    final calls = <bool?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: IntakeBottomRow(
          selectedPerson: arrivedPerson,
          handleSave: (arrived) async {
            calls.add(arrived);
          },
          onCancel: () {},
        ),
      ),
    );

    expect(find.text('nepřišel a uložit'), findsOneWidget);

    await tester.tap(button('IntakeForm_saveAndArrived_button'));
    await tester.pump();

    expect(calls, [false]);
  });
}
