import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/print_ops2/first_print.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_explanation.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_prepare_paper.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_test_print.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_evaluation.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_reinsert_paper.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_append_test.dart';
import 'package:denik_zza/print_ops2/widgets/first_print/step_confirmation.dart';
import 'package:denik_zza/print_ops2/widgets/append_instructions_view.dart';
import 'package:denik_zza/print_ops2/widgets/step_helpers.dart';

import '../utils/base_test_widget.dart';

void main() {
  Widget nav() => const Text('nav');

  group('FirstPrintStepExplanation', () {
    testWidgets('renders StepContent with stepIndex 0', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepExplanation(navigation: nav()),
      ));
      expect(find.byType(FirstPrintStepExplanation), findsOneWidget);
      expect(find.byType(StepContent), findsOneWidget);
      expect(find.byType(StepHeader), findsOneWidget);
      expect(find.byType(InfoBox), findsAtLeast(1));
    });
  });

  group('FirstPrintStepPreparePaper', () {
    testWidgets('renders StepContent with InfoBox', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepPreparePaper(navigation: nav()),
      ));
      expect(find.byType(FirstPrintStepPreparePaper), findsOneWidget);
      expect(find.byType(StepContent), findsOneWidget);
      expect(find.byType(InfoBox), findsAtLeast(1));
    });
  });

  group('FirstPrintStepTestPrint', () {
    testWidgets('idle shows print button, printing shows spinner', (tester) async {
      var printed = false;
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepTestPrint(
          isPrinting: false,
          onPrint: () => printed = true,
          navigation: nav(),
        ),
      ));
      expect(find.byKey(const Key('FirstPrint_initial_print')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.byKey(const Key('FirstPrint_initial_print')));
      expect(printed, true);
    });

    testWidgets('printing shows spinner, hides button', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepTestPrint(
          isPrinting: true,
          onPrint: () {},
          navigation: nav(),
        ),
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(const Key('FirstPrint_initial_print')), findsNothing);
    });
  });

  group('FirstPrintStepEvaluation', () {
    testWidgets('tap page 1 card fires callback with true', (tester) async {
      bool? selected;
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepEvaluation(
          page1OnTop: null,
          onPage1OnTopChanged: (v) => selected = v,
          navigation: nav(),
        ),
      ));
      await tester.tap(find.byKey(const Key('FirstPrint_page1_on_top')));
      expect(selected, true);
    });

    testWidgets('tap page 2 card fires callback with false', (tester) async {
      bool? selected;
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepEvaluation(
          page1OnTop: null,
          onPage1OnTopChanged: (v) => selected = v,
          navigation: nav(),
        ),
      ));
      await tester.tap(find.byKey(const Key('FirstPrint_page2_on_top')));
      expect(selected, false);
    });
  });

  group('FirstPrintStepReinsertPaper', () {
    testWidgets('renders with normal order', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepReinsertPaper(
          isNormalOrder: true,
          navigation: nav(),
        ),
      ));
      expect(find.byType(FirstPrintStepReinsertPaper), findsOneWidget);
      expect(find.byType(AppendInstructionsView), findsOneWidget);
    });

    testWidgets('renders with reversed order', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepReinsertPaper(
          isNormalOrder: false,
          navigation: nav(),
        ),
      ));
      expect(find.byType(FirstPrintStepReinsertPaper), findsOneWidget);
      expect(find.byType(AppendInstructionsView), findsOneWidget);
    });
  });

  group('FirstPrintStepAppendTest', () {
    testWidgets('idle shows button, tapping fires onPrint', (tester) async {
      var printed = false;
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepAppendTest(
          isPrinting: false,
          onPrint: () => printed = true,
          navigation: nav(),
        ),
      ));
      expect(find.byKey(const Key('FirstPrint_append_print')), findsOneWidget);
      await tester.tap(find.byKey(const Key('FirstPrint_append_print')));
      expect(printed, true);
    });

    testWidgets('printing shows spinner', (tester) async {
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepAppendTest(
          isPrinting: true,
          onPrint: () {},
          navigation: nav(),
        ),
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('FirstPrintStepConfirmation', () {
    testWidgets('complete button fires onComplete', (tester) async {
      var completed = false;
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepConfirmation(
          onComplete: () => completed = true,
          onBack: () {},
        ),
      ));
      await tester.tap(find.byKey(const Key('FirstPrint_complete')));
      expect(completed, true);
    });

    testWidgets('back button fires onBack', (tester) async {
      var backed = false;
      await tester.pumpWidget(BaseTestWidget(
        child: FirstPrintStepConfirmation(
          onComplete: () {},
          onBack: () => backed = true,
        ),
      ));
      await tester.tap(find.byKey(const Key('FirstPrint_back_final')));
      expect(backed, true);
    });
  });

  Future<void> pushFirstPrint(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1080, 1920));
    await tester.pumpWidget(MaterialApp(
      locale: ZzaAppConfig.supportedLocales.first,
      supportedLocales: ZzaAppConfig.supportedLocales,
      localizationsDelegates: ZzaAppConfig.delegates,
      theme: ZzaAppConfig.theme,
      home: const FirstPrint(),
    ));
  }

  group('FirstPrint wizard', () {
    testWidgets('renders step badges', (tester) async {
      await pushFirstPrint(tester);
      expect(find.byKey(const Key('FirstPrint_stepBadges')), findsOneWidget);
    });

    testWidgets('back button hidden on first step', (tester) async {
      await pushFirstPrint(tester);
      expect(find.byKey(const Key('FirstPrint_back')), findsNothing);
    });

    testWidgets('next button present on first step', (tester) async {
      await pushFirstPrint(tester);
      expect(find.byKey(const Key('FirstPrint_next')), findsOneWidget);
    });

    testWidgets('step 0 renders explanation content', (tester) async {
      await pushFirstPrint(tester);
      expect(find.byType(FirstPrintStepExplanation), findsOneWidget);
    });

    testWidgets('next advances to step 1', (tester) async {
      await pushFirstPrint(tester);
      expect(find.byType(FirstPrintStepExplanation), findsOneWidget);

      await tester.tap(find.byKey(const Key('FirstPrint_next')));
      await tester.pumpAndSettle();

      expect(find.byType(FirstPrintStepExplanation), findsNothing);
      expect(find.byType(FirstPrintStepPreparePaper), findsOneWidget);
    });

    testWidgets('back after advancing returns to step 0', (tester) async {
      await pushFirstPrint(tester);

      // Advance to step 1
      await tester.tap(find.byKey(const Key('FirstPrint_next')));
      await tester.pumpAndSettle();
      expect(find.byType(FirstPrintStepPreparePaper), findsOneWidget);

      // Go back to step 0
      await tester.tap(find.byKey(const Key('FirstPrint_back')));
      await tester.pumpAndSettle();
      expect(find.byType(FirstPrintStepExplanation), findsOneWidget);
    });
  });
}
