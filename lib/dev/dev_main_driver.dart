// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_driver/driver_extension.dart';
import 'package:path/path.dart' as p;
import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:denik_zza/screens2/event_list.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/utils/app_logger.dart';

/// Development entry point configured for Flutter Driver exploration.
///
/// Features:
/// - Enables Flutter Driver extension for MCP interaction.
/// - Registers TestSystemInterface to neutralize native print and file dialogs.
/// - Initializes a fresh, empty database (no seed data) persisted to a sandbox
///   temp directory for post-run inspection.
/// - Sandboxes FileManager in the same temp directory so event folder creation succeeds.
Future<void> main(List<String> args) async {
  enableFlutterDriverExtension();
  WidgetsFlutterBinding.ensureInitialized();
  SystemInterface.registerWith(TestSystemInterface());

  final isMultiMode = args.contains('--seed-multi') ||
      const String.fromEnvironment('DEV_SEED_MODE') == 'multi';

  // Sandbox FileManager + DB so nothing touches user storage, yet remains inspectable
  final sandboxDir = Directory.systemTemp.createTempSync('denik_zza_sandbox_');
  final dbPath = p.join(sandboxDir.path, 'db.sqlite');
  AppLogger.l.i('Inspect DB at: $dbPath (multiMode: $isMultiMode)');

  final database = await DevEnvironment.initializeFresh(dbPath: dbPath);
  FileManager(homeDir: sandboxDir, testOutputPath: sandboxDir.path);

  if (isMultiMode) {
    bool seeded = false;
    database.select(database.zzaActions).watch().listen((actions) async {
      if (!seeded && actions.isNotEmpty) {
        seeded = true;
        final eventId = actions.first.id;
        AppLogger.l.i('Auto-seeding mini-roster for action ID: $eventId');
        await DevEnvironment.seedMiniRoster(database, eventId);
      }
    });
  }

  runApp(buildDevAppWithBanner(
    title: 'Deník ZZA - Driver Evaluation Mode',
    bannerMessage: isMultiMode
        ? 'Driver Mode (Multi-Person Roster)'
        : 'Driver Mode (Sandboxed DB)',
    bannerIcon: Icons.cleaning_services,
    home: const EventList(),
  ));
}
