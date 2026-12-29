import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/dev/ui/dev_banner.dart';
import 'package:denik_zza/screens2/new_record/new_record_page.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_action_buttons.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_history_section.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_title_row.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import 'package:denik_zza/utils/app_logger.dart';

import 'setup_templates/hardcoded_setup.dart';
import 'utils/widget_test_helpers.dart';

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
      setTestViewport(tester, size: size);
      await tester.pumpWidget(
        MaterialApp(
          home: NewRecordPage(participant: participant),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('renders on narrow phone size', (tester) async {
      await pumpWithSize(
        tester,
        const Size(360, 640),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      expect(find.text('Nový záznam úrazu'), findsOneWidget);
      expect(tester.takeException(), isNull);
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
    });

    testWidgets(
        'narrow NewRecordTitleRow keeps date chip with reset and all 3 icons on one row without overflow',
        (tester) async {
      final titleController = TextEditingController();
      final temperatureController = TextEditingController();
      addTearDown(titleController.dispose);
      addTearDown(temperatureController.dispose);

      // 360px screen minus 2 * 20px AppSpacing.screenPadding = 320px inner width
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: NewRecordTitleRow(
                isNarrow: true,
                isParticipantSelected: true,
                titleController: titleController,
                temperatureController: temperatureController,
                dateTimeLabel: 'Datum a čas (aktuální)',
                onSelectDateTime: () {},
                showDateTimeReset: true,
                onResetDateTime: () {},
                onPrintFull: () {},
                onPrintAppend: () {},
                zpusobilostButton: IconButton(
                  key: const Key('NewRecordPage_zpusobilost_button'),
                  icon: const Icon(Icons.description_outlined),
                  iconSize: 20,
                  onPressed: () {},
                ),
                titleValidator: null,
                temperatureValidator: null,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final chipDy =
          tester.getCenter(find.byKey(const Key('datetime_change_button'))).dy;
      final printDy = tester
          .getCenter(find.byKey(const Key('NewRecordPage_print_full_button')))
          .dy;
      final zpusobilostDy = tester
          .getCenter(find.byKey(const Key('NewRecordPage_zpusobilost_button')))
          .dy;
      expect((chipDy - printDy).abs(), lessThan(2.0));
      expect((chipDy - zpusobilostDy).abs(), lessThan(2.0));
      expect(
        tester.getSize(find.byKey(const Key('NewRecordPage_temperature_input'))).width,
        equals(132.0),
      );
    });

    testWidgets('renders on short height window', (tester) async {
      await pumpWithSize(
        tester,
        const Size(900, 520),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      expect(find.text('Nový záznam úrazu'), findsOneWidget);
      expect(tester.takeException(), isNull);

    });

    testWidgets('renders on wide tablet size', (tester) async {
      await pumpWithSize(
        tester,
        const Size(1100, 800),
        participant: participants.isNotEmpty ? participants.first : null,
      );

      expect(find.text('Nový záznam úrazu'), findsOneWidget);
      expect(tester.takeException(), isNull);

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

      // With 1 record, history section is tightly wrapped around the item and header (under 200px)
      // and NOT expanded to fill the entire remaining screen (>400px).
      final historyFinder = find.byType(NewRecordHistorySection);
      expect(historyFinder, findsOneWidget);
      final historyHeight = tester.getSize(historyFinder).height;
      expect(historyHeight, lessThan(200.0));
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
      expect(scaffold.bottomNavigationBar, isNotNull);

      expect(find.byType(NewRecordActionButtons), findsOneWidget);

      final listViewFinder = find.byType(ListView);
      expect(listViewFinder, findsOneWidget);
      final ListView listView = tester.widget<ListView>(listViewFinder);
      expect(listView.physics, isA<NeverScrollableScrollPhysics>());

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

    });

    testWidgets(
        'desktop viewport with short client height (1280x681) fits without outer page scroll',
        (tester) async {
      final participant = participants.isNotEmpty ? participants.first : null;
      await pumpWithSize(
        tester,
        const Size(1280, 681),
        participant: participant,
      );

      final outerScrollFinder = find.byType(SingleChildScrollView);
      expect(outerScrollFinder, findsOneWidget);
      final outerScrollable = tester.state<ScrollableState>(
        find.descendant(
          of: outerScrollFinder,
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(outerScrollable.position.maxScrollExtent, equals(0.0));
      expect(
        find.byKey(const Key('NewRecordPage_title_input')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('NewRecordPage_save_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'desktop tight height (1280x479) scrolls smoothly without overflow',
        (tester) async {
      final participant = participants.isNotEmpty ? participants.first : null;
      await pumpWithSize(
        tester,
        const Size(1280, 479),
        participant: participant,
      );

      final outerScrollFinder = find.byType(SingleChildScrollView);
      expect(outerScrollFinder, findsOneWidget);
      final outerScrollable = tester.state<ScrollableState>(
        find.descendant(
          of: outerScrollFinder,
          matching: find.byType(Scrollable),
        ).first,
      );
      expect(outerScrollable.position.maxScrollExtent, greaterThan(0.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'desktop at textScaleFactor 2.0 scrolls cleanly without overflow',
        (tester) async {
      final participant = participants.isNotEmpty ? participants.first : null;
      setTestViewport(tester, size: const Size(1280, 720));
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(1280, 720),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            home: NewRecordPage(participant: participant),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('DevBannerWrapper safe area and viewInsets contract', () {
    testWidgets(
        'keeps DevBanner below top status bar, strips duplicate top padding, and forwards viewInsets.bottom',
        (tester) async {
      setTestViewport(tester, size: const Size(411, 914));
      tester.view.padding = const FakeViewPadding(top: 40.0, bottom: 24.0);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240.0);

      double? childTopPadding;
      double? childBottomViewInset;

      await tester.pumpWidget(
        MaterialApp(
          home: DevBannerWrapper(
            message: 'Test banner',
            child: Builder(
              builder: (context) {
                childTopPadding = MediaQuery.paddingOf(context).top;
                childBottomViewInset = MediaQuery.viewInsetsOf(context).bottom;
                return const Scaffold(body: SizedBox.expand());
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bannerTop = tester.getTopLeft(find.byType(DevBanner)).dy;
      expect(bannerTop, greaterThanOrEqualTo(40.0));
      expect(childTopPadding, equals(0.0));
      expect(childBottomViewInset, greaterThan(0.0));
      expect(tester.takeException(), isNull);
    });
  });
}
