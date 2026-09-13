import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/print_ops2/aggregated_print_page.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

import '../utils/base_test_widget.dart';

class _NoopDb implements DatabaseInterface {
  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _ThrowingSystemInterface extends TestSystemInterface {
  final Object errorToThrow;

  _ThrowingSystemInterface({required this.errorToThrow});

  @override
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async {
    throw errorToThrow;
  }
}

class _FakeAggregatedController extends PrintCenterController {
  _FakeAggregatedController({
    required List<MemoryOsoba> participants,
  })  : _participants = participants,
        super(PrintCenterService(database: _NoopDb()));

  final List<MemoryOsoba> _participants;

  @override
  List<MemoryOsoba> get participants => _participants;

  @override
  Future<Uint8List> generateAggregatedPdf(List<int> ids) async {
    return Uint8List.fromList(const [1, 2, 3]);
  }
}

class _FailingPdfController extends PrintCenterController {
  _FailingPdfController({
    required List<MemoryOsoba> participants,
  })  : _participants = participants,
        super(PrintCenterService(database: _NoopDb()));

  final List<MemoryOsoba> _participants;

  @override
  List<MemoryOsoba> get participants => _participants;

  @override
  Future<Uint8List> generateAggregatedPdf(List<int> ids) async {
    throw Exception('PDF generation pipeline error');
  }
}

MemoryOsoba _p(int id, String jmeno, String prijmeni) {
  return MemoryOsoba.named(
    id: id,
    jmeno: jmeno,
    prijmeni: prijmeni,
    zpusobilost: true,
    bezinfekcnost: true,
    wasPrinted: false,
  );
}

Future<void> _pumpPage(WidgetTester tester, PrintCenterController ctrl) async {
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1.0;
  await tester.pumpWidget(
    ChangeNotifierProvider<PrintCenterController>.value(
      value: ctrl,
      child: const BaseTestWidget(
        child: AggregatedPrintPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    SystemInterface.registerWith(TestSystemInterface());
  });

  group('AggregatedPrintPage Error Handling', () {
    testWidgets(
        'catches PlatformException gracefully and displays SnackBar without crashing (Desktop)',
        (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        SystemInterface.registerWith(TestSystemInterface());
      });

      SystemInterface.registerWith(_ThrowingSystemInterface(
        errorToThrow: PlatformException(
          code: 'PRINTER_ERROR',
          message: 'Printer disconnected',
        ),
      ));

      final ctrl = _FakeAggregatedController(
        participants: [
          _p(1, 'Karel', 'Capek'),
          _p(2, 'Franz', 'Kafka'),
        ],
      );

      await _pumpPage(tester, ctrl);

      // Select participant 1
      await tester.tap(find.byKey(const Key('Aggregated_participant_1')));
      await tester.pumpAndSettle();

      final printButton = find.byKey(const Key('Aggregated_printButton'));
      expect(tester.widget<FilledButton>(printButton).onPressed, isNotNull);

      // Tap print button
      await tester.tap(printButton);
      await tester.pumpAndSettle();

      // Verify exception was caught gracefully
      expect(tester.takeException(), isNull);

      // Verify error SnackBar is displayed
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Chyba tisku:'), findsOneWidget);
      expect(find.textContaining('Printer disconnected'), findsOneWidget);

      // Confirm dialog should NOT be shown
      expect(find.text('Potvrzení hromadného tisku'), findsNothing);

      // Button should be re-enabled after completion
      expect(tester.widget<FilledButton>(printButton).onPressed, isNotNull);
    });

    testWidgets(
        'catches generic exception gracefully on mobile layout', (tester) async {
      tester.view.physicalSize = const Size(500, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        SystemInterface.registerWith(TestSystemInterface());
      });

      SystemInterface.registerWith(_ThrowingSystemInterface(
        errorToThrow: Exception('Device communication failure'),
      ));

      final ctrl = _FakeAggregatedController(
        participants: [
          _p(1, 'Karel', 'Capek'),
        ],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<PrintCenterController>.value(
          value: ctrl,
          child: const BaseTestWidget(
            child: AggregatedPrintPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Select participant 1
      await tester.tap(find.byKey(const Key('Aggregated_participant_1')));
      await tester.pumpAndSettle();

      // Tap mobile print button
      final printButton = find.byKey(const Key('Aggregated_printButton'));
      await tester.tap(printButton);
      await tester.pumpAndSettle();

      // Verify graceful error handling
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Chyba tisku:'), findsOneWidget);
      expect(find.textContaining('Device communication failure'), findsOneWidget);
      expect(find.text('Potvrzení hromadného tisku'), findsNothing);
    });

    testWidgets('handles PDF generation failure during layout gracefully',
        (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        SystemInterface.registerWith(TestSystemInterface());
      });

      SystemInterface.registerWith(TestSystemInterface());

      final ctrl = _FailingPdfController(
        participants: [_p(1, 'Karel', 'Capek')],
      );

      await _pumpPage(tester, ctrl);

      await tester.tap(find.byKey(const Key('Aggregated_participant_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('Aggregated_printButton')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.textContaining('Chyba tisku:'), findsOneWidget);
      expect(find.textContaining('PDF generation pipeline error'), findsOneWidget);
    });
  });
}
