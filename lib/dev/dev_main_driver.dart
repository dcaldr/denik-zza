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
Future<void> main() async {
  enableFlutterDriverExtension();
  WidgetsFlutterBinding.ensureInitialized();
  SystemInterface.registerWith(TestSystemInterface());

  // Sandbox FileManager + DB so nothing touches user storage, yet remains inspectable
  final sandboxDir = Directory.systemTemp.createTempSync('denik_zza_sandbox_');
  final dbPath = p.join(sandboxDir.path, 'db.sqlite');
  AppLogger.l.i('Inspect DB at: $dbPath');

  await DevEnvironment.initializeFresh(dbPath: dbPath);
  FileManager(homeDir: sandboxDir, testOutputPath: sandboxDir.path);

  runApp(buildDevAppWithBanner(
    title: 'Deník ZZA - Driver Evaluation Mode',
    bannerMessage: 'Driver Mode (Empty In-Memory DB)',
    bannerIcon: Icons.cleaning_services,
    home: const EventList(),
  ));
}
