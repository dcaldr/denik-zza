import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/widgets/birthday_badge.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_header_section.dart';

void main() {
  group('BirthdayBadge widget tests', () {
    testWidgets('BirthdayBadge renders icon and displays tooltip on tap',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: BirthdayBadge(),
            ),
          ),
        ),
      );

      // Verify cake icon is rendered
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
      expect(find.byKey(const Key('BirthdayBadge_iconButton')), findsOneWidget);

      // Tooltip is not visible initially
      expect(find.text('Dnes má narozeniny! 🎂'), findsNothing);

      // Tap the badge
      await tester.tap(find.byKey(const Key('BirthdayBadge_iconButton')));
      await tester.pumpAndSettle();

      // Tooltip text should be visible after tap
      expect(find.text('Dnes má narozeniny! 🎂'), findsOneWidget);
    });
  });

  group('NewRecordHeaderSection birthday integration tests', () {
    testWidgets(
        'shows BirthdayBadge when participant has birthday today',
        (WidgetTester tester) async {
      final now = DateTime.now();
      final birthdayParticipant = MemoryOsoba.named(
        id: 10,
        jmeno: 'Jana',
        prijmeni: 'Králová',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2012, now.month, now.day),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewRecordHeaderSection(
              isCompact: false,
              isNarrow: false,
              hasParticipant: true,
              hasUnsavedChanges: false,
              participantTitle: 'Účastník',
              participantSubtitle: 'Jana Králová, 14 let',
              showBirthdateInfo: true,
              onBirthdateInfo: () {},
              healthInfo: null,
              availableParticipants: [birthdayParticipant],
              onParticipantSelected: (_) {},
              selectedParticipant: birthdayParticipant,
              onParticipantTapped: (_) {},
              onRefresh: () {},
              headerKey: GlobalKey(),
            ),
          ),
        ),
      );

      expect(find.byType(BirthdayBadge), findsOneWidget);
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
    });

    testWidgets(
        'does not show BirthdayBadge when participant has no birthday today',
        (WidgetTester tester) async {
      final now = DateTime.now();
      final nonBirthdayParticipant = MemoryOsoba.named(
        id: 11,
        jmeno: 'Petr',
        prijmeni: 'Malý',
        zpusobilost: false,
        bezinfekcnost: false,
        datumNarozeni: DateTime(2012, (now.month % 12) + 1, now.day),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NewRecordHeaderSection(
              isCompact: false,
              isNarrow: false,
              hasParticipant: true,
              hasUnsavedChanges: false,
              participantTitle: 'Účastník',
              participantSubtitle: 'Petr Malý, 14 let',
              showBirthdateInfo: true,
              onBirthdateInfo: () {},
              healthInfo: null,
              availableParticipants: [nonBirthdayParticipant],
              onParticipantSelected: (_) {},
              selectedParticipant: nonBirthdayParticipant,
              onParticipantTapped: (_) {},
              onRefresh: () {},
              headerKey: GlobalKey(),
            ),
          ),
        ),
      );

      expect(find.byType(BirthdayBadge), findsNothing);
      expect(find.byIcon(Icons.cake_outlined), findsNothing);
    });
  });
}
