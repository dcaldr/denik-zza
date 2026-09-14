import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/print_ops2/widgets/page_selection_input.dart';

class _MockService extends PrintCenterService {}

void main() {
  testWidgets('PageSelectionInput updates controller on valid input', (tester) async {
    final controller = PrintCenterController(_MockService());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageSelectionInput(
            controller: controller,
            totalPages: 5,
          ),
        ),
      ),
    );

    final inputFinder = find.byKey(const Key('PersonMode_pageRangeInput'));
    expect(inputFinder, findsOneWidget);

    await tester.enterText(inputFinder, '1, 3');
    await tester.pump();

    expect(controller.customPageIndices, equals([0, 2]));
    expect(find.byKey(const Key('PersonMode_pageRangeError')), findsNothing);

    // Invalid input displays error message
    await tester.enterText(inputFinder, '8');
    await tester.pump();

    expect(find.byKey(const Key('PersonMode_pageRangeError')), findsOneWidget);
    expect(find.textContaining('mimo meze'), findsOneWidget);

    controller.dispose();
  });
}
