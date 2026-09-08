import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:flutter/material.dart';

/// Development entry point for a completely fresh application state.
///
/// Run with:
/// ```bash
/// flutter run -t lib/dev/dev_main_clean.dart
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DevEnvironment.initializeFresh();

  runApp(buildDevAppWithBanner(
    title: 'Deník ZZA - Fresh Development Mode',
    bannerMessage: 'Fresh Start (Empty In-Memory DB)',
    bannerIcon: Icons.cleaning_services,
    home: const EventList(),
  ));
}