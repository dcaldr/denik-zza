import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';
import 'package:denik_zza/print_ops2/aggregated_print_page.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/print_center_service.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:pdf/pdf.dart';

import '../utils/base_test_widget.dart';

class _NoopDb implements DatabaseInterface {
  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

class _CancelledSystemInterface extends SystemInterface {
  bool printCalled = false;
  @override
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async {
    printCalled = true;
    return false; // User cancels dialog
  }
}

class _FakePrintCenterController extends PrintCenterController {
  _FakePrintCenterController({
    required List<MemoryOsoba> participants,
    MemoryOsoba? selected,
    PrintMode mode = PrintMode.full,
    bool simulatedPrinted = false,
    bool selectionAbandoned = false,
  })  : _participants = participants,
        _selected = selected,
        _mode = mode,
        _simulatedPrinted = simulatedPrinted,
        _selectionAbandoned = selectionAbandoned,
        super(PrintCenterService(database: _NoopDb()));

  final List<MemoryOsoba> _participants;
  MemoryOsoba? _selected;
  PrintMode _mode;
  bool _simulatedPrinted;
  bool _selectionAbandoned;

  @override
  List<MemoryOsoba> get participants => _participants;

  @override
  bool get loadingParticipants => false;

  @override
  MemoryOsoba? get selected => _selected;

  @override
  PrintMode get mode => _mode;

  @override
  bool get simulatedPrinted => _simulatedPrinted;

  @override
  bool get selectionAbandoned => _selectionAbandoned;

  @override
  bool? get appendPossible => true;

  @override
  bool get appendChecking => false;

  @override
  String? get appendError => null;

  @override
  Future<void> selectParticipant(MemoryOsoba osoba) async {
    _selected = osoba;
    _selectionAbandoned = false;
    notifyListeners();
  }

  @override
  void changeMode(PrintMode m) {
    _mode = m;
    notifyListeners();
  }

  @override
  void resetFlow() {
    _selected = null;
    _mode = PrintMode.full;
    _simulatedPrinted = false;
    _selectionAbandoned = false;
    notifyListeners();
  }

  @override
  void markSelectionAbandoned() {
    _selectionAbandoned = true;
    _simulatedPrinted = false;
    notifyListeners();
  }

  @override
  Future<Uint8List> generateCurrentPdf({List<int>? pageIndices}) async {
    return Uint8List.fromList(const [1, 2, 3]);
  }

  @override
  Future<Uint8List> generateAggregatedPdf(List<int> ids) async {
    return Uint8List.fromList(const [1, 2, 3]);
  }

  @override
  Future<List<int>> confirmAggregatedPrint(List<int> ids) async {
    return const [];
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

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    SystemInterface.registerWith(TestSystemInterface());
  });

  group('PersonAndModeFlowPage Responsiveness', () {
    testWidgets('Desktop View (1200x800) lays out settings and preview horizontally', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final person = _p(1, 'Karel', 'Capek');
      final ctrl = _FakePrintCenterController(
        participants: [person],
        selected: person,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<PrintCenterController>.value(
          value: ctrl,
          child: const BaseTestWidget(
            child: PersonAndModeFlowPage(),
          ),
        ),
      );

      // timed pump to let PdfPreview build and avoid infinite animation timeout
      await tester.pump(const Duration(seconds: 1));

      final leftFinder = find.text('Osoba');
      final rightFinder = find.text('Náhled PDF');

      expect(leftFinder, findsOneWidget);
      expect(rightFinder, findsOneWidget);

      final leftPos = tester.getCenter(leftFinder);
      final rightPos = tester.getCenter(rightFinder);

      // In row/desktop mode, the left widget should be horizontally to the left of the right widget
      expect(leftPos.dx < rightPos.dx, isTrue, reason: 'Settings should be to the left of PDF preview on desktop');
    });

    testWidgets('Mobile View (500x800) lays out settings and preview vertically', (tester) async {
      tester.view.physicalSize = const Size(500, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final person = _p(1, 'Karel', 'Capek');
      final ctrl = _FakePrintCenterController(
        participants: [person],
        selected: person,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<PrintCenterController>.value(
          value: ctrl,
          child: const BaseTestWidget(
            child: PersonAndModeFlowPage(),
          ),
        ),
      );

      // timed pump to let PdfPreview build and avoid infinite animation timeout
      await tester.pump(const Duration(seconds: 1));

      final leftFinder = find.text('Osoba');
      final rightFinder = find.text('Náhled PDF');

      expect(leftFinder, findsOneWidget);
      expect(rightFinder, findsOneWidget);

      final leftPos = tester.getCenter(leftFinder);
      final rightPos = tester.getCenter(rightFinder);

      // In column/mobile mode, the left widget should be vertically above the right widget
      expect(leftPos.dy < rightPos.dy, isTrue, reason: 'Settings should be above PDF preview on mobile');
    });

    testWidgets('when OS print is cancelled (printPdf returns false), confirm dialog is NOT shown', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Set up mock system interface to return false (user cancelled)
      final fakeSystem = _CancelledSystemInterface();
      SystemInterface.registerWith(fakeSystem);

      final person = _p(1, 'Karel', 'Capek');
      final ctrl = _FakePrintCenterController(
        participants: [person],
        selected: person,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<PrintCenterController>.value(
          value: ctrl,
          child: const BaseTestWidget(
            child: PersonAndModeFlowPage(),
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 1));

      // Tap print button
      final printBtn = find.byKey(const Key('PersonMode_printButton'));
      expect(printBtn, findsOneWidget);
      await tester.tap(printBtn);
      await tester.pump(const Duration(milliseconds: 500));

      // Verify print was called
      expect(fakeSystem.printCalled, isTrue);

      // Verify cancellation SnackBar was shown
      expect(find.text('Tisk byl zrušen'), findsOneWidget);

      // Verify confirmation dialog was NOT opened
      expect(find.byKey(const Key('PrintConfirm_success')), findsNothing);
    });
  });

  group('SelectedAggregatedPrintPage Responsiveness', () {
    testWidgets('Desktop View (1200x800) bottom bar elements are laid out horizontally', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final ctrl = _FakePrintCenterController(
        participants: [
          _p(1, 'Karel', 'Capek'),
          _p(2, 'Franz', 'Kafka'),
        ],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<PrintCenterController>.value(
          value: ctrl,
          child: const BaseTestWidget(
            child: SelectedAggregatedPrintPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Select a participant to enable the print button
      await tester.tap(find.byKey(const Key('Aggregated_participant_1')));
      await tester.pumpAndSettle();

      final selectAllFinder = find.text('Vybrat vše');
      final printButtonFinder = find.byKey(const Key('Aggregated_printButton'));

      expect(selectAllFinder, findsOneWidget);
      expect(printButtonFinder, findsOneWidget);

      final selectAllPos = tester.getCenter(selectAllFinder);
      final printButtonPos = tester.getCenter(printButtonFinder);

      // In desktop mode, bottom bar has horizontal layout
      expect(selectAllPos.dx < printButtonPos.dx, isTrue, reason: 'Select all should be to the left of the print button on desktop');
    });

    testWidgets('Mobile View (500x800) bottom bar elements are laid out vertically', (tester) async {
      tester.view.physicalSize = const Size(500, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final ctrl = _FakePrintCenterController(
        participants: [
          _p(1, 'Karel', 'Capek'),
          _p(2, 'Franz', 'Kafka'),
        ],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<PrintCenterController>.value(
          value: ctrl,
          child: const BaseTestWidget(
            child: SelectedAggregatedPrintPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Select a participant to enable the print button
      await tester.tap(find.byKey(const Key('Aggregated_participant_1')));
      await tester.pumpAndSettle();

      final selectAllFinder = find.text('Vybrat vše');
      final printButtonFinder = find.byKey(const Key('Aggregated_printButton'));

      expect(selectAllFinder, findsOneWidget);
      expect(printButtonFinder, findsOneWidget);

      final selectAllPos = tester.getCenter(selectAllFinder);
      final printButtonPos = tester.getCenter(printButtonFinder);

      // In mobile mode, bottom bar has vertical layout
      expect(selectAllPos.dy < printButtonPos.dy, isTrue, reason: 'Select all should be above the print button on mobile');
    });
  });
}
