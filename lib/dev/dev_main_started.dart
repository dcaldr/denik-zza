import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';

/// Development entry point with the shared hardcoded-style test data loaded.
///
/// Run with:
/// ```bash
/// flutter run -t lib/dev/dev_main_started.dart
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DevEnvironment.initialize();

  runApp(buildDevAppWithBanner(
    title: 'Deník ZZA - Started Development Mode',
    bannerMessage: 'Test Data Loaded (10 participants + records)',
    bannerIcon: Icons.bug_report,
    home: const EventList(),
  ));
}