import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/widgets/instruction_step_row.dart';
import 'package:denik_zza/print_ops2/widgets/print_status_badge.dart';
import 'package:denik_zza/print_ops2/widgets/append_instructions_view.dart';
import 'package:denik_zza/print_ops2/widgets/feature_card.dart';
import 'package:denik_zza/print_ops2/widgets/step_badge.dart';
import 'package:denik_zza/print_ops2/widgets/step_helpers.dart';

import '../utils/base_test_widget.dart';

void main() {
  group('InstructionStepRow', () {
    testWidgets('renders text content', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const InstructionStepRow(text: 'Test step'),
      ));
      expect(find.byType(InstructionStepRow), findsOneWidget);
      expect(find.byType(Text), findsWidgets);
    });

    testWidgets('bold when isStrong is true', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const InstructionStepRow(text: 'Bold step', isStrong: true),
      ));
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(InstructionStepRow),
          matching: find.byType(Text).last,
        ),
      );
      expect(text.style?.fontWeight, FontWeight.bold);
    });

    testWidgets('normal weight when isStrong is false', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const InstructionStepRow(text: 'Normal step'),
      ));
      final texts = tester.widgetList<Text>(
        find.descendant(
          of: find.byType(InstructionStepRow),
          matching: find.byType(Text),
        ),
      );
      final contentText = texts.last;
      expect(contentText.style?.fontWeight, isNot(FontWeight.bold));
    });

    testWidgets('circle icon is present', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const InstructionStepRow(text: 'Step'),
      ));
      expect(find.byIcon(Icons.circle), findsOneWidget);
    });
  });

  group('PrintStatusBadge', () {
    testWidgets('renders label and icon', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PrintStatusBadge(
          backgroundColor: Colors.blue,
          textColor: Colors.white,
          iconColor: Colors.white,
          label: 'Printed',
          icon: Icons.check,
          onTap: () {},
        ),
      ));
      expect(find.byType(PrintStatusBadge), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.byType(Text), findsWidgets);
    });

    testWidgets('disabled badge does not fire onTap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(BaseTestWidget(
        child: PrintStatusBadge(
          backgroundColor: Colors.grey,
          textColor: Colors.white,
          iconColor: Colors.white,
          label: 'Locked',
          icon: Icons.lock,
          enabled: false,
          onTap: () => tapped = true,
        ),
      ));
      await tester.tap(find.byType(PrintStatusBadge));
      expect(tapped, false);
    });

    testWidgets('enabled badge fires onTap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(BaseTestWidget(
        child: PrintStatusBadge(
          backgroundColor: Colors.green,
          textColor: Colors.white,
          iconColor: Colors.white,
          label: 'OK',
          icon: Icons.check,
          enabled: true,
          onTap: () => tapped = true,
        ),
      ));
      await tester.tap(find.byType(PrintStatusBadge));
      expect(tapped, true);
    });

    testWidgets('custom borderColor builds without error', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: PrintStatusBadge(
          backgroundColor: Colors.white,
          textColor: Colors.black,
          iconColor: Colors.black,
          label: 'Bordered',
          icon: Icons.star,
          borderColor: Colors.red,
          onTap: () {},
        ),
      ));
      expect(find.byType(PrintStatusBadge), findsOneWidget);
    });
  });

  group('AppendInstructionsView', () {
    testWidgets('renders steps and title', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const AppendInstructionsView(
          steps: [
            Text('Step 1'),
            Text('Step 2'),
          ],
        ),
      ));
      expect(find.byType(AppendInstructionsView), findsOneWidget);
      expect(find.text('Step 1'), findsOneWidget);
      expect(find.text('Step 2'), findsOneWidget);
    });

    testWidgets('warningWidget shown when provided', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const AppendInstructionsView(
          steps: [Text('Step 1')],
          warningWidget: Text('Warning!'),
        ),
      ));
      expect(find.text('Warning!'), findsOneWidget);
    });

    testWidgets('infoWidget shown when provided', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const AppendInstructionsView(
          steps: [Text('Step 1')],
          infoWidget: Text('Some info'),
        ),
      ));
      expect(find.text('Some info'), findsOneWidget);
    });
  });

  group('FeatureCard', () {
    testWidgets('renders with title and icon', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FeatureCard(
          title: 'My Feature',
          subtitle: 'Subtitle text',
          icon: Icons.star,
          onTap: () {},
        ),
      ));
      expect(find.byType(FeatureCard), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.byType(Text), findsWidgets);
    });

    testWidgets('unimplemented: lock icon, no onTap', (tester) async {
      var tapped = false;
      await tester.pumpWidget(BaseTestWidget(
        child: FeatureCard(
          title: 'Soon',
          subtitle: 'Coming later',
          icon: Icons.build,
          implemented: false,
          onTap: () => tapped = true,
        ),
      ));
      expect(find.byIcon(Icons.lock), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
      await tester.tap(find.byType(FeatureCard));
      expect(tapped, false);
    });

    testWidgets('implemented: chevron, onTap fires', (tester) async {
      var tapped = false;
      await tester.pumpWidget(BaseTestWidget(
        child: FeatureCard(
          title: 'Ready',
          subtitle: 'Available now',
          icon: Icons.print,
          implemented: true,
          onTap: () => tapped = true,
        ),
      ));
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byIcon(Icons.lock), findsNothing);
      await tester.tap(find.byType(FeatureCard));
      expect(tapped, true);
    });

    testWidgets('emphasize: builds without error', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FeatureCard(
          title: 'Important',
          subtitle: 'Highlighted',
          icon: Icons.star,
          emphasize: true,
          onTap: () {},
        ),
      ));
      expect(find.byType(FeatureCard), findsOneWidget);
    });
  });

  group('StepBadge and StepBadgeRow', () {
    testWidgets('active badge renders', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepBadge(text: 'Step 1', active: true),
      ));
      expect(find.byType(StepBadge), findsOneWidget);
    });

    testWidgets('done badge shows check icon', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepBadge(text: 'Done', done: true),
      ));
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('StepBadgeRow renders correct count and states',
        (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepBadgeRow(
          stepLabels: ['A', 'B', 'C'],
          currentStep: 1,
        ),
      ));
      expect(find.byType(StepBadge), findsNWidgets(3));

      final badges =
          tester.widgetList<StepBadge>(find.byType(StepBadge)).toList();
      expect(badges[0].done, true, reason: 'step 0 done');
      expect(badges[0].active, false, reason: 'step 0 not active');
      expect(badges[1].active, true, reason: 'step 1 is current');
      expect(badges[1].done, false, reason: 'step 1 not done');
      expect(badges[2].active, false, reason: 'step 2 not active');
      expect(badges[2].done, false, reason: 'step 2 not done');
    });

    testWidgets('StepBadgeRow shows right-edge fade only while overflowing',
        (tester) async {
      Finder fadeOverlay() => find.descendant(
            of: find.byType(StepBadgeRow),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).gradient is LinearGradient,
            ),
          );

      // Narrow viewport overflows -> fade visible initially, hidden at end
      await tester.pumpWidget(BaseTestWidget(
        child: const SizedBox(
          width: 220,
          child: StepBadgeRow(
            stepLabels: [
              'Vysvětlení',
              'Příprava papírů',
              'Testovací tisk',
              'Vyhodnocení',
            ],
            currentStep: 0,
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(fadeOverlay(), findsOneWidget,
          reason: 'fade should appear when badges overflow horizontally');

      final scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(StepBadgeRow),
          matching: find.byType(Scrollable),
        ),
      );
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pumpAndSettle();

      expect(fadeOverlay(), findsNothing,
          reason: 'fade should disappear once scrolled to the end');

      // Wide viewport fits all badges -> no fade
      await tester.pumpWidget(BaseTestWidget(
        child: const SizedBox(
          width: 1200,
          child: StepBadgeRow(
            stepLabels: ['A', 'B', 'C'],
            currentStep: 0,
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(fadeOverlay(), findsNothing,
          reason: 'fade should not appear when all badges fit');
    });
  });

  group('StepContent', () {
    testWidgets('renders children', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: const StepContent(
          stepIndex: 0,
          children: [Text('Child 1'), Text('Child 2')],
        ),
      ));
      expect(find.byType(StepContent), findsOneWidget);
      expect(find.text('Child 1'), findsOneWidget);
      expect(find.text('Child 2'), findsOneWidget);
    });

    testWidgets('is scrollable', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: StepContent(
          stepIndex: 0,
          children: List.generate(50, (i) => Text('Item $i')),
        ),
      ));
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
      expect(find.byType(StepHeader), findsOneWidget);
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
      await tester.pumpWidget(BaseTestWidget(child: const StepSpacing.small()));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, lessThan(20));
    });

    testWidgets('medium produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(child: const StepSpacing.medium()));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, greaterThan(10));
    });

    testWidgets('large produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(child: const StepSpacing.large()));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, greaterThan(20));
    });

    testWidgets('xlarge produces SizedBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(child: const StepSpacing.xlarge()));
      final box = tester.widget<SizedBox>(find.byType(SizedBox));
      expect(box.height, isNotNull);
      expect(box.height!, greaterThan(25));
    });
  });
}
