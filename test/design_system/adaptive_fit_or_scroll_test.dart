import 'package:denik_zza/design_system/widgets/adaptive_fit_or_scroll.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdaptiveFitOrScroll', () {
    testWidgets(
        'fits without outer scrolling when available space >= minMiddleHeight (FlexFit.loose)',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 500,
              child: AdaptiveFitOrScroll(
                controller: controller,
                minMiddleHeight: 100,
                middleFit: FlexFit.loose,
                spacing: 12,
                padding: const EdgeInsets.all(16),
                top: const SizedBox(height: 80),
                middle: const SizedBox(key: Key('middle'), height: 60),
                bottom: const SizedBox(key: Key('bottom'), height: 100),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.position.maxScrollExtent, equals(0.0));
      // Loose middle shrink-wraps to its 60px child height rather than filling remaining space.
      expect(tester.getSize(find.byKey(const Key('middle'))).height, equals(60.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'pins bottom and keeps maxScrollExtent == 0.0 bit-for-bit on fractional heights (FlexFit.tight)',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 500.3333333,
              child: AdaptiveFitOrScroll(
                controller: controller,
                minMiddleHeight: 99.7,
                middleFit: FlexFit.tight,
                spacing: 7.3,
                padding: const EdgeInsets.symmetric(vertical: 11.7, horizontal: 16),
                top: const SizedBox(height: 80.1),
                middle: const SizedBox.expand(key: Key('middle')),
                bottom: const SizedBox(key: Key('bottom'), height: 60.2),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.position.maxScrollExtent, equals(0.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'seamlessly scrolls excess when space is tight or bottom is null',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 800,
              height: 220,
              child: AdaptiveFitOrScroll(
                controller: controller,
                minMiddleHeight: 120,
                middleFit: FlexFit.tight,
                spacing: 8,
                top: const SizedBox(height: 150),
                middle: const SizedBox.expand(key: Key('middle')),
                bottom: null,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.position.maxScrollExtent, greaterThan(0.0));
      expect(tester.getSize(find.byKey(const Key('middle'))).height, equals(120.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'preserves TextField focus and entered text across fit -> scroll -> fit resizes and dynamic top growth',
        (tester) async {
      final controller = ScrollController();
      final textController = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(textController.dispose);
      addTearDown(focusNode.dispose);

      double viewportHeight = 600;
      double topHeight = 100;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return SizedBox(
                  width: 800,
                  height: viewportHeight,
                  child: AdaptiveFitOrScroll(
                    controller: controller,
                    minMiddleHeight: 150,
                    middleFit: FlexFit.loose,
                    spacing: 12,
                    top: SizedBox(height: topHeight),
                    middle: const SizedBox(height: 150),
                    bottom: TextField(
                      key: const Key('adaptive_input'),
                      controller: textController,
                      focusNode: focusNode,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('adaptive_input')));
      await tester.enterText(find.byKey(const Key('adaptive_input')), 'Odřenina');
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isTrue);
      expect(controller.position.maxScrollExtent, equals(0.0));

      // Shrink viewport + grow top (simulating validation error / chip expansion)
      outerSetState(() {
        viewportHeight = 260;
        topHeight = 160;
      });
      await tester.pumpAndSettle();

      expect(focusNode.hasFocus, isTrue);
      expect(textController.text, equals('Odřenina'));
      expect(controller.position.maxScrollExtent, greaterThan(0.0));
      expect(tester.takeException(), isNull);

      // Grow viewport back -> returns to zero page scroll without losing focus
      outerSetState(() {
        viewportHeight = 600;
        topHeight = 100;
      });
      await tester.pumpAndSettle();

      expect(focusNode.hasFocus, isTrue);
      expect(textController.text, equals('Odřenina'));
      expect(controller.position.maxScrollExtent, equals(0.0));
      expect(tester.takeException(), isNull);
    });
  });
}
