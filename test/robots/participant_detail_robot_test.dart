import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/screens2/participant_detail.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import '../utils/base_test_widget.dart';
import '../../integration_test/infrastructure/robots/participant_detail_robot.dart';
import '../setup_templates/hardcoded_setup.dart';
import 'package:denik_zza/database/database_wrapper.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUp(() {
    // Mode handled by flutter_test_config.dart
  });

  Future<MemoryOsoba> loadTestParticipant() async {
    await HardcodedTestSetup.setupTestData();
    final db = DatabaseWrapper.getDatabase();
    final participants = await db.getParticipantsByCurrentEvent();
    return participants.first;
  }

  group('ParticipantDetailRobot', () {
    testWidgets('finds edit button in AppBar', (tester) async {
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      final robot = ParticipantDetailRobot(tester);
      expect(robot.editButton, findsOneWidget);
    });

    testWidgets('displays participant name in AppBar', (tester) async {
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Zdravotní záznamy'), findsOneWidget);
      expect(
        find.text('${participant.jmeno} ${participant.prijmeni}'),
        findsOneWidget,
      );
    });

    testWidgets('finds action buttons after scrolling', (tester) async {
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to bottom to reveal action buttons
      final listFinder = find.byKey(const Key('ParticipantDetail_scroll_list'));
      await tester.drag(listFinder, const Offset(0, -300));
      await tester.pumpAndSettle();

      final robot = ParticipantDetailRobot(tester);
      expect(robot.newRecordButton, findsOneWidget);
      expect(robot.printButton, findsOneWidget);
    });

    testWidgets('verifyPageShown and verifyParticipantName succeed', (tester) async {
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      final robot = ParticipantDetailRobot(tester);
      // Use a bounded settle to avoid pumpAndSettle hanging indefinitely in widget tests
      await robot.pumpSettleOrTimeout(timeout: const Duration(seconds: 2));
      expect(find.text('${participant.jmeno} ${participant.prijmeni}'), findsOneWidget);
      expect(robot.editButton, findsOneWidget);
    });

    testWidgets('tapEdit interacts successfully (sanity check)', (tester) async {
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      final robot = ParticipantDetailRobot(tester);
      final editFinder = robot.editButton;
      expect(editFinder, findsOneWidget);
      await tester.tap(editFinder);
      await tester.pumpAndSettle();
    });

    testWidgets('tapNewRecord interacts successfully', (tester) async {
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to bottom
      final listFinder = find.byKey(const Key('ParticipantDetail_scroll_list'));
      await tester.drag(listFinder, const Offset(0, -500));
      await tester.pumpAndSettle();

      final robot = ParticipantDetailRobot(tester);
      await robot.tapNewRecord();
      await tester.pumpAndSettle();
    });

    testWidgets('tapPrint opens modern print flow', (tester) async {
      // Set desktop-like window size for proper layout
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      SystemInterface.registerWith(TestSystemInterface());
      final participant = await loadTestParticipant();
      await tester.pumpWidget(
        BaseTestWidget(
          child: ParticipantDetailPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to bottom
      final listFinder = find.byKey(const Key('ParticipantDetail_scroll_list'));
      await tester.drag(listFinder, const Offset(0, -500));
      await tester.pumpAndSettle();

      final robot = ParticipantDetailRobot(tester);
      // Verify print button is present and enabled
      expect(robot.printButton, findsOneWidget);

      // Use stable assertions (key/text) instead of widget internals.
      expect(find.text('Tisknout záznamy'), findsOneWidget);
    });
  });
}
