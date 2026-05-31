import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:denik_zza/main.dart'; // Imports MyApp
import 'package:denik_zza/design_system/zza_app_config.dart';
import 'package:denik_zza/input/file_manager.dart'; // Standard generic-enabled FileManager
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:path/path.dart' as path;
import 'package:drift/drift.dart';
import 'package:pdf/pdf.dart';
import 'package:file_picker/file_picker.dart';

import '../../integration_test/infrastructure/data/datasets/jursky_park_data.dart';
import '../../integration_test/infrastructure/data/shared_infrastructure.dart';

/// Custom SystemInterface that stub-simulates blocking system operations (like File Picker)
/// but captures and physically persists generated PDF layouts to the active event folder.
class SimulatedPersistedSystemInterface implements SystemInterface {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic onFileLoading,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    // Return null representing user cancellation/mock during direct manual intake.
    // E2E automation tests inject their own mocks directly at run-time.
    return null;
  }

  @override
  Future<void> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async {
    AppLogger.l.i('🖨️ Simulated Print: Compiling layout for "$name"...');

    // 1. Generate the PDF bytes
    final bytes = await onLayout(format);
    AppLogger.l.i('📄 Layout compilation complete (${bytes.length} bytes).');

    // 2. Resolve production directories via generic FileManager
    try {
      final fileManager = FileManager();
      final eventDir = fileManager.eventDir;
      if (eventDir != null) {
        final printOutputDir =
            Directory(path.join(eventDir.path, 'vystupy_tisku'));
        if (!printOutputDir.existsSync()) {
          await printOutputDir.create(recursive: true);
        }

        // Formulate structured file name: YY-MM-DD_HH-MM-SS_Name.pdf
        final now = DateTime.now();
        final timestamp = '${now.year.toString().substring(2)}-'
            '${now.month.toString().padLeft(2, '0')}-'
            '${now.day.toString().padLeft(2, '0')}_'
            '${now.hour.toString().padLeft(2, '0')}-'
            '${now.minute.toString().padLeft(2, '0')}-'
            '${now.second.toString().padLeft(2, '0')}';

        final sanitizedName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
        final pdfFile = File(
            path.join(printOutputDir.path, '${timestamp}_$sanitizedName.pdf'));

        // 3. Persist bytes to disk
        await pdfFile.writeAsBytes(bytes);
        AppLogger.l.i('💾 Saved simulated print PDF to: ${pdfFile.path}');
      }
    } catch (e, st) {
      AppLogger.l.e('❌ Failed to save simulated print PDF: $e',
          error: e, stackTrace: st);
    }
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Simulated print interface is active by default to prevent blocking OS dialogs in headless CI runs.
  // TODO: Add support for real printer interaction once headless human-input interfaces are established.
  SystemInterface.registerWith(SimulatedPersistedSystemInterface());
  AppLogger.l.i(
      '🚀 Starting Jurský Park E2E with PERSISTED SIMULATED PRINTER (Default E2E Setup)');

  // Shared initialization (Locales, Formatting)
  await ZzaAppConfig.initialize();

  // 2. Initialize FileManager and database wrapper in standard Production Mode (Real persistence)
  final fileManager = FileManager();
  await fileManager.changeEvent();

  final dbInterface = DatabaseWrapper.getDatabase();

  // Seed Jurský Park event if not already present in the production SQLite file
  if (dbInterface is DriftDatabaseConnector) {
    try {
      final allEvents = await dbInterface.getAllZzaActions();
      final hasJurskyPark = allEvents.any((e) =>
          e.nadpis == 'jursky_park_2025' ||
          e.nadpis == 'Jurský park' ||
          e.nadpis == 'Jurský Park');

      if (!hasJurskyPark) {
        AppLogger.l.i(
            'Jurský Park event not found in production SQLite DB. Creating event...');

        // Re-use standard seeder helpers to inject Drift companions
        final eventId = await createTestEvent(
          dbInterface.appDatabase,
          title: jurskyParkEvent.title,
          description: jurskyParkEvent.description,
          dateFrom: DateTime.parse(jurskyParkEvent.dateFrom),
          dateTo: DateTime.parse(jurskyParkEvent.dateTo),
          homeDirectory: jurskyParkEvent.homeDirectory,
        );

        await createTestParamedics(dbInterface.appDatabase);
        await createTestInsuranceCompanies(dbInterface.appDatabase);

        // 3. Create physical event folder structure using the generic interface
        final eventDir = await fileManager
            .createNewEventDataDir(jurskyParkEvent.homeDirectory);
        if (eventDir != null) {
          AppLogger.l.i(
              'Created physical production event folders at: ${eventDir.path}');
        }

        // Update current selected event in cache and FileManager
        await dbInterface.updateCurrentEvent(eventId);
        await fileManager.changeEvent(eventDir?.path);
        AppLogger.l
            .i('Successfully created Jurský Park event with ID: $eventId');
      } else {
        AppLogger.l
            .i('Jurský Park event already exists in production SQLite DB.');
        // Ensure it is selected as the current active event
        final currentEvent = allEvents.firstWhere((e) =>
            e.nadpis == 'jursky_park_2025' ||
            e.nadpis == 'Jurský park' ||
            e.nadpis == 'Jurský Park');
        await dbInterface.updateCurrentEvent(currentEvent.idAkce);
        await fileManager.changeEvent(currentEvent.domovskyAdresarPath);
      }
      AppLogger.l.i(
          '✅ Database ready with real persistence and Jurský Park event active.');
    } catch (e, st) {
      AppLogger.l.e('❌ Failed to verify/create Jurský Park event: $e',
          error: e, stackTrace: st);
    }
  }

  // Start the application UI
  runApp(const MyApp());
}
