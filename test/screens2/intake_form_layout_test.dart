import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/intake_form_improved.dart';
import 'package:denik_zza/design_system/theme/zza_theme.dart';


void main() {
  group('NewIntakeFormImproved Layout Tests (No Overflow)', () {
    // Helper function to build the widget
    Widget buildTestWidget(Size size) {
      return MaterialApp(
        theme: ZzaTheme.desktopTheme, // Theme adaptive platform density is handled inside
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: const NewIntakeFormImproved(),
        ),
      );
    }

    testWidgets('Desktop layout (1920x1080) does not overflow', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestWidget(const Size(1920, 1080)));
      await tester.pumpAndSettle();

      expect(find.byType(NewIntakeFormImproved), findsOneWidget);
      // If there was an overflow, the test would fail automatically during pumpAndSettle
      // because Flutter throws an exception on RenderFlex overflow in test mode.

      // Reset view
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets('Tablet layout (800x1024) does not overflow', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1024);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestWidget(const Size(800, 1024)));
      await tester.pumpAndSettle();

      expect(find.byType(NewIntakeFormImproved), findsOneWidget);

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets('Mobile layout (400x800) does not overflow', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(buildTestWidget(const Size(400, 800)));
      await tester.pumpAndSettle();

      expect(find.byType(NewIntakeFormImproved), findsOneWidget);

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
