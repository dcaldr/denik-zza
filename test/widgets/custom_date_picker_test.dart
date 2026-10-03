import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/widgets/custom_date_picker.dart';
import '../utils/base_test_widget.dart';

void main() {
  group('CustomDatePicker', () {
    group('Rendering', () {
      testWidgets('shows label text and calendar icon', (tester) async {
        final controller = TextEditingController();
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
            ),
          ),
        );

        expect(find.text('Datum'), findsOneWidget);
        expect(find.byIcon(Icons.calendar_today), findsOneWidget);
        controller.dispose();
      });

      testWidgets('pre-fills controller text', (tester) async {
        final controller = TextEditingController(text: '15.07.2026');
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
            ),
          ),
        );

        expect(find.text('15.07.2026'), findsOneWidget);
        controller.dispose();
      });
    });

    group('Validation', () {
      testWidgets('empty field with validatorText shows error', (tester) async {
        final controller = TextEditingController();
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          BaseTestWidget(
            child: Form(
              key: formKey,
              child: CustomDatePicker(
                controller: controller,
                labelText: 'Datum',
                validatorText: 'Prosím zadejte datum',
              ),
            ),
          ),
        );

        formKey.currentState!.validate();
        await tester.pumpAndSettle();

        expect(find.text('Prosím zadejte datum'), findsOneWidget);
        controller.dispose();
      });

      testWidgets('invalid date format shows error', (tester) async {
        final controller = TextEditingController(text: 'not-a-date');
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          BaseTestWidget(
            child: Form(
              key: formKey,
              child: CustomDatePicker(
                controller: controller,
                labelText: 'Datum',
                validatorText: 'Prosím zadejte datum',
              ),
            ),
          ),
        );

        formKey.currentState!.validate();
        await tester.pumpAndSettle();

        expect(find.text('Neplatný formát data'), findsOneWidget);
        controller.dispose();
      });

      testWidgets('displays hint text DD.MM.RRRR', (tester) async {
        final controller = TextEditingController();
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
            ),
          ),
        );

        expect(find.text('DD.MM.RRRR'), findsOneWidget);
        controller.dispose();
      });

      testWidgets('valid date format passes validation', (tester) async {
        final controller = TextEditingController(text: '15.07.2026');
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          BaseTestWidget(
            child: Form(
              key: formKey,
              child: CustomDatePicker(
                controller: controller,
                labelText: 'Datum',
                validatorText: 'Prosím zadejte datum',
              ),
            ),
          ),
        );

        final result = formKey.currentState!.validate();
        await tester.pumpAndSettle();

        expect(result, isTrue);
        controller.dispose();
      });
    });

    group('Parameters', () {
      testWidgets('without params defaults are used', (tester) async {
        final controller = TextEditingController();
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
            ),
          ),
        );

        // Label is visible, calendar icon is present — widget works with defaults
        expect(find.text('Datum'), findsOneWidget);
        expect(find.byIcon(Icons.calendar_today), findsOneWidget);
        controller.dispose();
      });
    });

    group('Manual entry', () {
      testWidgets('allows typing date directly', (tester) async {
        final controller = TextEditingController();
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
            ),
          ),
        );

        await tester.enterText(find.byType(TextFormField), '01.01.2025');
        await tester.pumpAndSettle();

        expect(controller.text, '01.01.2025');
        controller.dispose();
      });
    });

    group('Date picker dialog interaction', () {
      testWidgets(
          'tapping calendar icon opens showDatePicker and selecting date updates text',
          (tester) async {
        final controller = TextEditingController();
        final initialDate = DateTime(2026, 7, 15);
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
              initialDate: initialDate,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.calendar_today));
        await tester.pumpAndSettle();

        expect(find.byType(DatePickerDialog), findsOneWidget);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.byType(DatePickerDialog), findsNothing);
        expect(controller.text, '15.07.2026');
        controller.dispose();
      });

      testWidgets(
          'tapping calendar icon and canceling leaves controller unchanged',
          (tester) async {
        final controller = TextEditingController(text: '01.01.2025');
        final initialDate = DateTime(2026, 7, 15);
        await tester.pumpWidget(
          BaseTestWidget(
            child: CustomDatePicker(
              controller: controller,
              labelText: 'Datum',
              initialDate: initialDate,
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.calendar_today));
        await tester.pumpAndSettle();

        expect(find.byType(DatePickerDialog), findsOneWidget);

        final cancelButton = find.text('Zrušit');
        if (cancelButton.evaluate().isNotEmpty) {
          await tester.tap(cancelButton);
        } else {
          await tester.tap(find.text('Cancel'));
        }
        await tester.pumpAndSettle();

        expect(find.byType(DatePickerDialog), findsNothing);
        expect(controller.text, '01.01.2025');
        controller.dispose();
      });
    });
  });
}

