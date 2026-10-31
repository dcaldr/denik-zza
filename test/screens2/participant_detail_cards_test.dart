import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database/database.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/participant_detail.dart';
import 'package:denik_zza/screens2/widgets/birthday_badge.dart';
import 'package:denik_zza/screens2/widgets/participant_detail_health_card.dart';
import 'package:denik_zza/screens2/widgets/participant_detail_info_card.dart';
import 'package:denik_zza/screens2/widgets/record_list_widget.dart';
import '../setup_templates/hardcoded_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrapWithMaterial(Widget child) {
    return MaterialApp(
      home: Scaffold(body: child),
    );
  }

  group('ParticipantDetailHealthCard', () {
    testWidgets('renders "Bez omezení" when no issues exist', (tester) async {
      await tester.pumpWidget(
        wrapWithMaterial(
          const ParticipantDetailHealthCard(
            omezeniList: [],
            lekyList: [],
          ),
        ),
      );

      expect(find.byKey(const Key('ParticipantDetail_health_all_clear')), findsOneWidget);
      expect(find.text('Bez omezení'), findsOneWidget);
    });

    testWidgets('renders allergies, restrictions, and medications chips', (tester) async {
      final omezeni = [
        MemoryOmezeni(id: 1, typOmezeni: 2, omezeni: 'Alergie na vosí bodnutí'),
        MemoryOmezeni(id: 2, typOmezeni: 1, omezeni: 'Omezení v běhu'),
      ];
      final leky = [
        MemoryLek.fullNamed(id: 1, idOsoby: 1, nazev: 'Zyrtec', popisDavkovani: '1 kapka'),
      ];

      await tester.pumpWidget(
        wrapWithMaterial(
          ParticipantDetailHealthCard(
            omezeniList: omezeni,
            lekyList: leky,
          ),
        ),
      );

      expect(find.text('Alergie'), findsOneWidget);
      expect(find.text('Alergie na vosí bodnutí'), findsOneWidget);
      expect(find.text('Omezení'), findsOneWidget);
      expect(find.text('Omezení v běhu'), findsOneWidget);
      expect(find.text('Léky v úschově'), findsOneWidget);
      expect(find.text('Zyrtec (1 kapka)'), findsOneWidget);
    });
  });

  group('ParticipantDetailInfoCard', () {
    testWidgets('copies phone and birth number to clipboard', (tester) async {
      final participant = MemoryOsoba.named(
        id: 1,
        jmeno: 'Jan',
        prijmeni: 'Novák',
        zpusobilost: true,
        bezinfekcnost: true,
        telefonRodice: '+420 777 123 456',
        cisloPojisteni: '100515/1234',
        datumNarozeni: DateTime(2010, 5, 15),
      );

      final log = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (methodCall) async {
        log.add(methodCall);
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(
        wrapWithMaterial(
          ParticipantDetailInfoCard(participant: participant),
        ),
      );

      // Verify formatted date
      expect(find.text('15.05.2010'), findsOneWidget);

      // Tap copy phone
      await tester.tap(find.byKey(const Key('ParticipantDetail_copy_telefon')));
      await tester.pump();

      // Tap copy birth number
      await tester.tap(find.byKey(const Key('ParticipantDetail_copy_cisloPojisteni')));
      await tester.pump();

      final setClipboardCalls = log.where((call) => call.method == 'Clipboard.setData').toList();
      expect(setClipboardCalls.length, 2);
      expect(setClipboardCalls[0].arguments['text'], '+420 777 123 456');
      expect(setClipboardCalls[1].arguments['text'], '100515/1234');
    });

    testWidgets('displays arrival status switch and triggers onToggleArrival', (tester) async {
      final nonArrived = MemoryOsoba.basic('Eva', 'Zelená');
      nonArrived.id = 2;
      nonArrived.pohlavi = MemoryOsoba.POHLAVI_ZENA;
      nonArrived.prisel = false;

      bool toggled = false;
      await tester.pumpWidget(
        wrapWithMaterial(
          ParticipantDetailInfoCard(
            participant: nonArrived,
            onToggleArrival: () => toggled = true,
          ),
        ),
      );

      // Gender-aware label for female participant
      expect(find.text('Přítomna:'), findsOneWidget);

      final toggleSwitch = find.byKey(const Key('ParticipantDetail_toggleArrival_button'));
      expect(toggleSwitch, findsOneWidget);
      final switchWidget = tester.widget<Switch>(toggleSwitch);
      expect(switchWidget.value, isFalse);

      await tester.tap(toggleSwitch);
      await tester.pump();
      expect(toggled, isTrue);
    });
  });

  group('ParticipantDetailPage Integration', () {
    late AppDatabase database;

    setUp(() async {
      database = await HardcodedTestSetup.setupTestData();
    });

    tearDown(() async {
      await HardcodedTestSetup.cleanup(database);
    });

    testWidgets('renders BirthdayBadge when participant has birthday today', (tester) async {
      final now = DateTime.now();
      final birthdayPerson = MemoryOsoba.named(
        id: 999,
        jmeno: 'Oslavenec',
        prijmeni: 'Dnešní',
        zpusobilost: true,
        bezinfekcnost: true,
        datumNarozeni: DateTime(2012, now.month, now.day),
      );

      await tester.pumpWidget(
        wrapWithMaterial(
          ParticipantDetailPage(participant: birthdayPerson),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(BirthdayBadge), findsOneWidget);
    });

    testWidgets('toggles arrival status in database when toggle button clicked', (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final participants = await db.getParticipantsByCurrentEvent();
      final p = participants.first;
      final initialArrival = p.prisel;

      await tester.pumpWidget(
        wrapWithMaterial(
          ParticipantDetailPage(participant: p),
        ),
      );
      await tester.pumpAndSettle();

      final toggleBtn = find.byKey(const Key('ParticipantDetail_toggleArrival_button'));
      expect(toggleBtn, findsOneWidget);
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();

      final updated = await db.getOsobaById(p.id);
      expect(updated.prisel, !initialArrival);
    });

    testWidgets('embeds RecordListWidget and handles records display', (tester) async {
      final db = DatabaseWrapper.getDatabase();
      final participants = await db.getParticipantsByCurrentEvent();
      final p = participants.first;

      await tester.pumpWidget(
        wrapWithMaterial(
          ParticipantDetailPage(participant: p),
        ),
      );
      await tester.pumpAndSettle();

      final listFinder = find.byKey(const Key('ParticipantDetail_scroll_list'));
      expect(listFinder, findsOneWidget);

      // Scroll to reveal RecordListWidget and action buttons
      await tester.drag(listFinder, const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(find.byType(RecordListWidget), findsOneWidget);
      expect(find.byKey(const Key('ParticipantDetail_newRecord_button')), findsOneWidget);
      expect(find.byKey(const Key('ParticipantDetail_print_button')), findsOneWidget);
    });
  });
}
