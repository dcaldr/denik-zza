import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_action_buttons.dart';

void main() {
  Widget buildTestWidget({required double width, required bool isNarrow}) {
    return MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: NewRecordActionButtons(
            isCompact: false,
            isNarrow: isNarrow,
            isSaving: false,
            onSave: () {},
            onCancel: () {},
          ),
        ),
      ),
    );
  }

  final saveButton = find.byKey(const Key('NewRecordPage_save_button'));
  final cancelButton = find.byKey(const Key('NewRecordPage_cancel_button'));

  testWidgets('desktop actions place cancel before save', (tester) async {
    await tester.pumpWidget(buildTestWidget(width: 900, isNarrow: false));

    expect(tester.getTopLeft(cancelButton).dx,
        lessThan(tester.getTopLeft(saveButton).dx));
  });

  testWidgets('mobile actions keep save above cancel and fit the column',
      (tester) async {
    await tester.pumpWidget(buildTestWidget(width: 400, isNarrow: true));

    expect(tester.getTopLeft(saveButton).dy,
        lessThan(tester.getTopLeft(cancelButton).dy));
    expect(tester.getSize(saveButton).width, lessThanOrEqualTo(400));
    expect(tester.getSize(cancelButton).width, lessThanOrEqualTo(400));
    expect(tester.getSize(saveButton).width, greaterThan(0));
    expect(tester.getSize(cancelButton).width, greaterThan(0));
  });

  testWidgets('save and cancel remain attached to their functional keys',
      (tester) async {
    var saveCalls = 0;
    var cancelCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: NewRecordActionButtons(
          isCompact: false,
          isNarrow: true,
          isSaving: false,
          onSave: () => saveCalls++,
          onCancel: () => cancelCalls++,
        ),
      ),
    );

    await tester.tap(saveButton);
    await tester.tap(cancelButton);
    await tester.pump();

    expect(saveCalls, 1);
    expect(cancelCalls, 1);
  });
}
