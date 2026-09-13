import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/services/changelog_coordinator.dart';

class FakeChangelogDatabase implements DatabaseInterface {
  bool skipChangelog = false;
  String? lastVersion;
  final List<String> recordedVersions = [];

  @override
  Future<bool> getSkipChangelog() async => skipChangelog;

  @override
  Future<String?> getLastVersion() async => lastVersion;

  @override
  Future<void> recordVersionRun(String version) async {
    lastVersion = version;
    recordedVersions.add(version);
  }

  @override
  Future<void> setSkipChangelog(bool value) async {
    skipChangelog = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeChangelogDatabase db;

  setUp(() {
    db = FakeChangelogDatabase();
  });

  testWidgets('first run records baseline version silently without showing dialog', (tester) async {
    final coordinator = ChangelogCoordinator(
      database: db,
      versionProvider: () async => '1.0.0',
      assetLoader: (_) async => '# Changelog\n\n## 1.0.0\n- Initial',
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          return ElevatedButton(
            onPressed: () => coordinator.checkAndShowChangelog(context),
            child: const Text('Check'),
          );
        },
      ),
    ));

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(await db.getLastVersion(), equals('1.0.0'));
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('same version run does not show dialog', (tester) async {
    await db.recordVersionRun('1.0.0');

    final coordinator = ChangelogCoordinator(
      database: db,
      versionProvider: () async => '1.0.0',
      assetLoader: (_) async => '# Changelog\n\n## 1.0.0\n- Initial',
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          return ElevatedButton(
            onPressed: () => coordinator.checkAndShowChangelog(context),
            child: const Text('Check'),
          );
        },
      ),
    ));

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('version upgrade shows changelog dialog and records new version', (tester) async {
    await db.recordVersionRun('1.0.0');

    final coordinator = ChangelogCoordinator(
      database: db,
      versionProvider: () async => '1.1.0',
      assetLoader: (_) async => '# Changelog\n\n## 1.1.0\n- Feature X added',
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          return ElevatedButton(
            onPressed: () => coordinator.checkAndShowChangelog(context),
            child: const Text('Check'),
          );
        },
      ),
    ));

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(await db.getLastVersion(), equals('1.1.0'));
    expect(find.byKey(const Key('ChangelogDialog')), findsOneWidget);
    expect(find.textContaining('Co je nového'), findsOneWidget);
  });

  testWidgets('skip changelog flag ignores version bump', (tester) async {
    await db.recordVersionRun('1.0.0');
    await db.setSkipChangelog(true);

    final coordinator = ChangelogCoordinator(
      database: db,
      versionProvider: () async => '1.1.0',
      assetLoader: (_) async => '# Changelog\n\n## 1.1.0\n- Feature X added',
    );

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          return ElevatedButton(
            onPressed: () => coordinator.checkAndShowChangelog(context),
            child: const Text('Check'),
          );
        },
      ),
    ));

    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();

    expect(await db.getLastVersion(), equals('1.0.0'));
    expect(find.byKey(const Key('ChangelogDialog')), findsNothing);
  });
}
