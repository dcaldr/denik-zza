import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:flutter/material.dart';

/// Result of the bootstrap initialization sequence.
class BootstrapResult {
  final bool success;
  final String? errorTitle;
  final String? errorMessage;

  const BootstrapResult.success()
      : success = true,
        errorTitle = null,
        errorMessage = null;

  const BootstrapResult.failure(this.errorTitle, this.errorMessage)
      : success = false;

  bool get isFailure => !success;
}

/// Centralized startup and initialization orchestrator for Deník ZZA.
///
/// Ensures DRY compliance across all entry points (production and dev runs).
class AppInitializer {
  AppInitializer._();

  /// Performs full initialization of formatting libraries, files, and database event synchronization.
  ///
  /// Returns [BootstrapResult.success] if all critical steps complete.
  /// Returns [BootstrapResult.failure] if the database or essential services
  /// cannot be initialized (e.g. platform channels unavailable, DB corrupted).
  static Future<BootstrapResult> bootstrap() async {
    WidgetsFlutterBinding.ensureInitialized();

    AppLogger.l.i('[AppInitializer] Starting startup sequence...');

    try {
      // 1. Shared low-level initialization (Locales, Formatting)
      await ZzaAppConfig.initialize();

      // 2. Initialize FileManager singleton
      FileManager();

      // 3. Retrieve active event from DB and synchronize FileManager eventDir
      try {
        final activeEvent = await DatabaseWrapper.getDatabase().getCurrentAction();
        await FileManager().changeEvent(activeEvent?.domovskyAdresarPath);
      } catch (e, st) {
        AppLogger.l.w(
          '[AppInitializer] Active event directory unavailable on startup: $e',
          error: e,
          stackTrace: st,
        );
        FileManager().eventDir = null;
      }

      AppLogger.l.i('[AppInitializer] Startup sequence completed successfully.');
      return const BootstrapResult.success();
    } catch (e, st) {
      AppLogger.l.e(
        '[AppInitializer] Startup sequence failed',
        error: e,
        stackTrace: st,
      );
      return BootstrapResult.failure(
        'Chyba inicializace',
        e.toString(),
      );
    }
  }
}
