import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/widgets/step_helpers.dart';

import '../utils/base_test_widget.dart';

void main() {
  group('StepContent', () {
    testWidgets('renders children', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepContent(
          stepIndex: 0,
          children: [Text('Child 1'), Text('Child 2')],
        ),
      ));
      expect(find.text('Child 1'), findsOneWidget);
      expect(find.text('Child 2'), findsOneWidget);
    });

    testWidgets('is scrollable', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: StepContent(
          stepIndex: 0,
          children: List.generate(
            50,
            (i) => Text('Item $i'),
          ),
        ),
      ));
      // SingleChildScrollView should be present
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });

  group('StepHeader', () {
    testWidgets('renders icon and title', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepHeader(
          icon: Icons.info_outline,
          title: 'My Header',
        ),
      ));
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.text('My Header'), findsOneWidget);
    });
  });

  group('InfoBox', () {
    testWidgets('renders icon, title, content', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const InfoBox(
          icon: Icons.lightbulb_outline,
          title: 'Tip',
          content: 'This is helpful info',
        ),
      ));
      expect(find.byIcon(Icons.lightbulb_outline), findsOneWidget);
      expect(find.text('Tip'), findsOneWidget);
      expect(find.text('This is helpful info'), findsOneWidget);
    });
  });

  group('SectionTitle', () {
    testWidgets('renders bold text', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const SectionTitle('Section'),
      ));
      final text = tester.widget<Text>(find.text('Section'));
      expect(text.style?.fontWeight, FontWeight.bold);
    });
  });

  group('StepSpacing', () {
    testWidgets('small produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepSpacing.small(),
      ));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, lessThan(20));
    });

    testWidgets('medium produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepSpacing.medium(),
      ));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, greaterThan(10));
    });

    testWidgets('large produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepSpacing.large(),
      ));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, greaterThan(20));
    });

    testWidgets('xlarge produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepSpacing.xlarge(),
      ));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, greaterThan(25));
    });
  });
}
