import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:flutter/material.dart';

/// Centralized startup and initialization orchestrator for Deník ZZA.
///
/// Ensures DRY compliance across all entry points (production and dev runs).
class AppInitializer {
  AppInitializer._();

  /// Performs full initialization of formatting libraries, files, and database event synchronization.
  static Future<void> bootstrap() async {
    WidgetsFlutterBinding.ensureInitialized();

    AppLogger.l.i('[AppInitializer] Starting startup sequence...');

    // 1. Shared low-level initialization (Locales, Formatting)
    await ZzaAppConfig.initialize();

    // 2. Initialize FileManager singleton
    FileManager();

    // 3. Retrieve active event from DB and synchronize FileManager eventDir
    try {
      final activeEvent = await DatabaseWrapper.getDatabase().getCurrentAction();
      await FileManager().changeEvent(activeEvent?.domovskyAdresarPath);
      AppLogger.l.i('[AppInitializer] Startup sequence completed successfully.');
    } catch (e, st) {
      AppLogger.l.e('[AppInitializer] Graceful catch for startup desync / missing folder issues', error: e, stackTrace: st);
    }
  }
}
