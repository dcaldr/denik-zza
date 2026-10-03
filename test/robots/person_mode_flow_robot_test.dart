import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import '../utils/base_test_widget.dart';
import '../setup_templates/hardcoded_setup.dart';
import '../../integration_test/infrastructure/robots/person_mode_flow_robot.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('PersonModeFlowRobot', () {
    setUp(() {
      // Ignored: upstream package:printing PdfPreviewCustomState ScrollController leak
      // See docs/todos/out-of-project-printing-scrollcontroller-leak.md
      final previousSettings = LeakTesting.settings;
      LeakTesting.settings = LeakTesting.settings.withIgnored(classes: ['ScrollController']);
      addTearDown(() => LeakTesting.settings = previousSettings);
    });

    testWidgets('finds key elements and actions', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      SystemInterface.registerWith(TestSystemInterface());
      await HardcodedTestSetup.setupTestData();

      final controller = PrintCenterController(PrintCenterService());
      controller.init();
      addTearDown(() {
        controller.dispose();
      });

      await tester.pumpWidget(
        BaseTestWidget(
          child: ChangeNotifierProvider.value(
            value: controller,
            child: const PersonAndModeFlowPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final robot = PersonModeFlowRobot(tester);
      await robot.verifyPageShown();
      await robot.selectParticipant('Karel Čapek');
      await robot.selectFullPrintMode();
      await robot.tapPrintButton();
      await robot.verifyPdfPreviewShown();
      await robot.confirmPrintSuccess();
    });
  });
}
