import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_action_buttons.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import 'package:denik_zza/utils/app_logger.dart';

import 'setup_templates/hardcoded_setup.dart';

void main() {
  group('NewRecordPage responsive viewport tests', () {
    late List<MemoryOsoba> participants;

    setUp(() async {
      AppLogger.configureForTests(level: Level.error);
      await HardcodedTestSetup.setupTestData();
      final db = DatabaseWrapper.getDatabase();
      participants = await db.getParticipantsByCurrentEvent();
    });

    Future<void> pumpWithSize(
      WidgetTester tester,
      Size size, {
      MemoryOsoba? participant,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          home: NewRecordPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> resetSurface(WidgetTester tester) async {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }

    testWidgets('renders on narrow phone size', (tester) async {
      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      expect(find.text('Nový záznam úrazu'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await resetSurface(tester);
    });

    testWidgets('keeps title and temperature on same row in narrow viewport',
        (tester) async {
      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      final titleFinder = find.byKey(const Key('NewRecordPage_title_input'));
      final temperatureFinder =
          find.byKey(const Key('NewRecordPage_temperature_input'));

      expect(titleFinder, findsOneWidget);
      expect(temperatureFinder, findsOneWidget);

      final titleTopLeft = tester.getTopLeft(titleFinder);
      final temperatureTopLeft = tester.getTopLeft(temperatureFinder);

      // They should remain in one row block on narrow layouts.
      expect((titleTopLeft.dy - temperatureTopLeft.dy).abs(), lessThan(2.0));
      expect(temperatureTopLeft.dx, greaterThan(titleTopLeft.dx));

      await resetSurface(tester);
    });

    testWidgets('title and temperature fields have matching heights and styling elements',
        (tester) async {
      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      final titleFinder = find.byKey(const Key('NewRecordPage_title_input'));
      final temperatureFinder =
          find.byKey(const Key('NewRecordPage_temperature_input'));

      expect(titleFinder, findsOneWidget);
      expect(temperatureFinder, findsOneWidget);

      final titlePrefixFinder = find.descendant(
        of: titleFinder,
        matching: find.byType(Container),
      ).first;
      final temperaturePrefixFinder = find.descendant(
        of: temperatureFinder,
        matching: find.byType(Container),
      ).first;

      final titlePrefixHeight = tester.getSize(titlePrefixFinder).height;
      final temperaturePrefixHeight = tester.getSize(temperaturePrefixFinder).height;

      // Prefix icon heights should match exactly.
      expect(titlePrefixHeight, equals(temperaturePrefixHeight));

      // Verify that temperature field has the thermostat icon.
      expect(find.byIcon(Icons.thermostat), findsOneWidget);

      await resetSurface(tester);
    });

    testWidgets('keeps date chip and print buttons on the same horizontal row in narrow layout',
        (tester) async {
      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      final dateChipFinder = find.byKey(const Key('datetime_change_button'));
      final printButtonFinder = find.byKey(const Key('NewRecordPage_print_full_button'));

      expect(dateChipFinder, findsOneWidget);
      expect(printButtonFinder, findsOneWidget);

      final dateChipTopLeft = tester.getTopLeft(dateChipFinder);
      final printButtonTopLeft = tester.getTopLeft(printButtonFinder);

      // They should sit on the same horizontal row (vertical differences less than 15px).
      expect((dateChipTopLeft.dy - printButtonTopLeft.dy).abs(), lessThan(15.0));

      await resetSurface(tester);
    });

    testWidgets('renders on short height window', (tester) async {
      await pumpWithSize(
        tester,
        const Size(900, 520),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      expect(find.text('Nový záznam úrazu'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await resetSurface(tester);
    });

    testWidgets('renders on wide tablet size', (tester) async {
      await pumpWithSize(
        tester,
        const Size(1100, 800),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      expect(find.text('Nový záznam úrazu'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await resetSurface(tester);
    });

    testWidgets('desktop viewport (1280x720) layout characteristics',
        (tester) async {
      await pumpWithSize(
        tester,
        const Size(1280, 720),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      final scaffoldFinder = find.byType(Scaffold);
      expect(scaffoldFinder, findsOneWidget);
      final Scaffold scaffold = tester.widget<Scaffold>(scaffoldFinder);
      expect(scaffold.bottomNavigationBar, isNotNull);

      final listViewFinder = find.byType(ListView);
      expect(listViewFinder, findsOneWidget);
      final ListView listView = tester.widget<ListView>(listViewFinder);
      expect(listView.physics, isA<ClampingScrollPhysics>());

      await resetSurface(tester);
    });

    testWidgets('desktop viewport (1280x720) empty state uses a Card',
        (tester) async {
      final dummyParticipant = MemoryOsoba.named(
        id: 99999,
        jmeno: 'Test',
        prijmeni: 'Dummy',
        datumNarozeni: DateTime(2015, 5, 20),
        zpusobilost: true,
        bezinfekcnost: true,
      );

      await pumpWithSize(
        tester,
        const Size(1280, 720),
        participant: dummyParticipant,
      );

      expect(
        find.descendant(
          of: find.byType(RecordListWidget),
          matching: find.byType(Card),
        ),
        findsOneWidget,
      );
      expect(find.text('Zatím žádné zdravotní záznamy.'), findsOneWidget);

      await resetSurface(tester);
    });

    testWidgets('mobile viewport (360x640) layout characteristics',
        (tester) async {
      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      final scaffoldFinder = find.byType(Scaffold);
      expect(scaffoldFinder, findsOneWidget);
      final Scaffold scaffold = tester.widget<Scaffold>(scaffoldFinder);
      expect(scaffold.bottomNavigationBar, isNull);

      expect(find.byType(NewRecordActionButtons), findsOneWidget);

      final listViewFinder = find.byType(ListView);
      expect(listViewFinder, findsOneWidget);
      final ListView listView = tester.widget<ListView>(listViewFinder);
      expect(listView.physics, isA<NeverScrollableScrollPhysics>());

      await resetSurface(tester);
    });

    testWidgets('mobile viewport (360x640) empty state uses compact text',
        (tester) async {
      final dummyParticipant = MemoryOsoba.named(
        id: 99999,
        jmeno: 'Test',
        prijmeni: 'Dummy',
        datumNarozeni: DateTime(2015, 5, 20),
        zpusobilost: true,
        bezinfekcnost: true,
      );

      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: dummyParticipant,
      );

      expect(
        find.descendant(
          of: find.byType(RecordListWidget),
          matching: find.byType(Card),
        ),
        findsNothing,
      );
      expect(find.text('Zatím žádné zdravotní záznamy.'), findsOneWidget);

      await resetSurface(tester);
    });
  });
}
