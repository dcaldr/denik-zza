import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as path;
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:logger/logger.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:path_provider/path_provider.dart';
import 'package:denik_zza/utils/file_exceptions.dart';
import 'package:denik_zza/utils/file_ops_atomic.dart';
import 'package:denik_zza/utils/temp_file_helper.dart';
import 'package:denik_zza/design_system/zza_app_config.dart';

/// File Manager Mode enumeration following DatabaseWrapper pattern
enum FileManagerMode {
  /// In-memory testing mode - no disk operations, compatible with existing isTesting=true
  inMemory('inMemory'),

  /// Persistent testing mode - writes to test/test_outputs directory for debugging
  persist('persist'),

  /// Production mode - normal filesystem operations
  production('production');

  const FileManagerMode(this.value);
  final String value;

  /// Create FileManagerMode from string value
  static FileManagerMode fromString(String value) {
    switch (value.toLowerCase()) {
      case 'inmemory':
        return FileManagerMode.inMemory;
      case 'persist':
        return FileManagerMode.persist;
      case 'production':
        return FileManagerMode.production;
      default:
        throw ArgumentError('Invalid FileManager mode: $value');
    }
  }
}

/// Class to manage file operations - ie. "data directory"
///
/// Provides db location, folder structure for each event, uploading file to each event
/// Also handles possible same name errors
///
/// Enhanced with three-mode architecture for testing infrastructure:
/// - inMemory: No disk operations (compatible with existing isTesting=true)
/// - persist: Writes to test/test_outputs directory for debugging
/// - production: Normal filesystem operations
class FileManager {
  //TODO: test if eventDir is updated and returned as is in db

  static final FileManager _instance = FileManager._internal();
  static const String homeFolderName = 'Deník ZZA';

  /// entire app directory
  Directory? homeDir;
  Directory? eventDir;
  Logger logger = AppLogger.l;

  /// DEPRECATED: Use _mode instead. Maintained for backward compatibility.
  /// if true, [FileManager] is in testing mode and does not create directories
  bool isTesting;

  /// Current FileManager mode (inMemory, persist, production)
  FileManagerMode _mode;
  FileManagerMode get mode => _mode;
  bool get isInMemory => _mode == FileManagerMode.inMemory;

  /// Optional path for persistent testing mode
  String? _testOutputPath;

  /// Set of subdirectories that should be created in each event directory
  List<String> subFolders = []; // Set by _updateSubFoldersForMode()

  /// Lightweight toggle: when true, run IO sanity check during changeEvent()
  bool _ioCheckOnChange = false;

  /// Standard event subdirectories for persistent modes
  static const List<String> _standardSubFolders = [
    'backup',
    'zpusobilosti',
    'vysetreni'
  ];

  FileManager._internal()
      : isTesting = false,
        _mode = FileManagerMode.production {
    _updateSubFoldersForMode();
  }

  /// Updates subFolders based on current mode - centralized logic
  void _updateSubFoldersForMode() {
    switch (_mode) {
      case FileManagerMode.inMemory:
        subFolders = [];
        break;
      case FileManagerMode.persist:
      case FileManagerMode.production:
        subFolders = List.from(_standardSubFolders);
        break;
    }
  }

  factory FileManager(
      {Directory? homeDir, bool? isTesting, String? testOutputPath}) {
    // Handle backward compatibility for isTesting parameter
    if (isTesting != null) {
      _instance.isTesting = isTesting;
      _instance._mode =
          isTesting ? FileManagerMode.inMemory : FileManagerMode.production;
      _instance._updateSubFoldersForMode();
    }

    // Handle testOutputPath parameter for persistent testing
    if (testOutputPath != null) {
      _instance._testOutputPath = testOutputPath;
      _instance._mode = FileManagerMode.persist;
      _instance.isTesting =
          false; // persist mode is not the old "isTesting" concept
      _instance._updateSubFoldersForMode();
    }

    if (homeDir != null) {
      _instance.homeDir = homeDir;
    }
    return _instance;
  }

  /// Enable or disable IO sanity checks in changeEvent()
  void setIoCheckOnChange(bool enabled) {
    _ioCheckOnChange = enabled;
  }

  Future<Directory?> getHomeDir() async {
    switch (_mode) {
      case FileManagerMode.inMemory:
        return null; // Backward compatible with isTesting behavior
      case FileManagerMode.persist:
        // For persistent testing, use test output path if available
        if (_testOutputPath != null) {
          final testDir = Directory(_testOutputPath!);
          if (!testDir.existsSync()) {
            await testDir.create(recursive: true);
          }
          return testDir;
        }
        // Fallback to default test outputs (under test/)
        const testOutputDir = 'test/test_outputs';
        final testDir = Directory(testOutputDir);
        if (!testDir.existsSync()) {
          await testDir.create(recursive: true);
        }
        return testDir;
      case FileManagerMode.production:
        // Original production behavior
        return homeDir ?? await createHomeDataDir();
    }
  }

  /// creates home directory for entire app
  ///
  /// or changes the directory if [inputPath] is provided
  Future<Directory?> createHomeDataDir([String? inputPath]) async {
    if (_mode == FileManagerMode.inMemory) return null; // Backward compatible

    if (homeDir != null && (inputPath == null || inputPath == homeDir?.path)) {
      return homeDir;
    }
    if (inputPath != null && inputPath.isNotEmpty) {
      homeDir = Directory(inputPath);
      return homeDir;
    }
    final directory = await getApplicationDocumentsDirectory();
    final thisDir = Directory(path.join(directory.path, homeFolderName));
    try {
      await thisDir.create(recursive: true);
    } catch (e) {
      logger.e('Error creating home directory: $e');
      return null;
    }
    homeDir = thisDir;
    return thisDir;
  }

  /// Creates directory for each event
  ///
  /// [eventFolderName] - name of the eventDirectory
  /// Returns [Directory] that doesn't collide with possible existing directories
  Future<Directory?> createNewEventDataDir(String eventFolderName) async {
    if (_mode == FileManagerMode.inMemory) return null; // Backward compatible

    Directory? currentDir = await getHomeDir();
    if (currentDir == null) return null;

    // CRITICAL SECURITY: Sanitize the folder name to prevent path traversal!
    String sanitizedName = path.basename(eventFolderName).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    if (sanitizedName.isEmpty || sanitizedName == '.' || sanitizedName == '..') {
      sanitizedName = 'unnamed_event';
    }

    String? newName = await nameCollisionSolver(currentDir, sanitizedName);
    if (newName == null) {
      logger.e('Error creating event directory: $eventFolderName');
      return null;
    }
    Directory eventDirCandidate = Directory(path.join(currentDir.path, newName));
    try {
      await eventDirCandidate.create(recursive: true);
    } catch (e) {
      logger.e('Error creating event directory: $eventDirCandidate $e');
      return null;
    }
    // Ensure subfolders exist
    final created = await createSubfolders(eventDirCandidate);
    if (created == null) {
      return null;
    }
    // Run quick IO sanity check on creation
    final ok = await verifyWritableReadable(created);
    if (!ok) {
      logger
          .e('IO sanity check failed for new event directory: ${created.path}');
      return null;
    }
    eventDir = created;
    return created;
  }

  Future<Directory?> createSubfolders(Directory baseDir) async {
    if (_mode == FileManagerMode.inMemory) return null; // Backward compatible

    for (var subFolder in subFolders) {
      Directory subDir = Directory(path.join(baseDir.path, subFolder));
      try {
        await subDir.create(recursive: true);
      } catch (e) {
        logger.e('Error creating subfolder: $subFolder $e');
        return null;
      }
    }
    return baseDir;
  }

  Future<String?> nameCollisionSolver(Directory base, String inName) async {
    if (_mode == FileManagerMode.inMemory) return null; // Backward compatible

    if (!await base.exists()) {
      logger.e('Base directory does not exist: ${base.path}');
      return null;
    }
    final entityPath = path.join(base.path, inName);
    final entityType = await FileSystemEntity.type(entityPath);
    if (entityType == FileSystemEntityType.notFound) {
      logger.i('No collision: $inName');
      return inName;
    } else {
      String newName;
      int counter = 1;
      final extension = path.extension(inName);
      final baseName = path.basenameWithoutExtension(inName);
      do {
        newName = '${baseName}_${counter.toString().padLeft(3, '0')}$extension';
        FileSystemEntityType newType =
          await FileSystemEntity.type(path.join(base.path, newName));
        if (newType == FileSystemEntityType.notFound) {
          logger.i('New name is available: $newName');
          return newName;
        }
        counter++;
      } while (true);
    }
  }

  Future<String?> getDbFilePath() async {
    switch (_mode) {
      case FileManagerMode.inMemory:
        return null; // Triggers in-memory database - backward compatible

      case FileManagerMode.persist:
        // Use TestOutputManager for persistent testing paths
        try {
          // For persistent testing, we need a way to get the test database path
          // This is a simplified approach - in a full implementation you'd integrate with TestOutputManager
          if (_testOutputPath != null) {
            final testDir = Directory(_testOutputPath!);
            if (!testDir.existsSync()) {
              await testDir.create(recursive: true);
            }
            return _testOutputPath;
          }
          // Fallback to a default test path if testOutputPath not provided
          const testOutputDir = 'test/test_outputs/databases';
          final testDir = Directory(testOutputDir);
          if (!testDir.existsSync()) {
            await testDir.create(recursive: true);
          }
          return testOutputDir;
        } catch (e) {
          logger.e('Error setting up persistent testing path: $e');
          return null; // Fallback to in-memory
        }

      case FileManagerMode.production:
        // Original production behavior
        final homeDir = await getHomeDir();
        return homeDir?.path;
    }
  }

  // Enhanced FileManager methods following DatabaseWrapper pattern

  /// Get current FileManager mode
  FileManagerMode get currentMode => _mode;

  /// Check if running in memory mode (no disk operations)
  bool get isInMemoryMode => _mode == FileManagerMode.inMemory;

  /// Check if running in persistent testing mode
  bool get isPersistMode => _mode == FileManagerMode.persist;

  /// Check if running in production mode
  bool get isProductionMode => _mode == FileManagerMode.production;

  /// Set FileManager to testing mode (in-memory, no disk operations)
  /// Maintains backward compatibility with existing test patterns
  void setTestMode() {
    _mode = FileManagerMode.inMemory;
    isTesting = true;
    _updateSubFoldersForMode();
  }


  /// Set FileManager mode with optional test output path
  ///
  /// Usage:
  ///   FileManager().setMode(FileManagerMode.inMemory);
  ///   FileManager().setMode(FileManagerMode.persist, testOutputPath: 'test/outputs');
  ///   FileManager().setMode(FileManagerMode.production);
  void setMode(FileManagerMode mode, {String? testOutputPath}) {
    _mode = mode;
    _testOutputPath = testOutputPath;
    isTesting = (mode == FileManagerMode.inMemory);
    _updateSubFoldersForMode();
  }

  /// Set FileManager to persistent testing mode with specified output path
  void setPersistentTestMode(String testOutputPath) {
    _mode = FileManagerMode.persist;
    _testOutputPath = testOutputPath;
    isTesting = false; // persist mode is different from legacy isTesting
    _updateSubFoldersForMode();
  }

  /// Reset FileManager to production mode
  void setProductionMode() {
    _mode = FileManagerMode.production;
    _testOutputPath = null;
    isTesting = false;
    _updateSubFoldersForMode();
  }

  /// Get FileManager configuration summary for debugging
  Map<String, dynamic> getConfigSummary() {
    return {
      'mode': _mode.value,
      'isTesting': isTesting,
      'testOutputPath': _testOutputPath,
      'homeDir': homeDir?.path,
      'eventDir': eventDir?.path,
      'subFolders': subFolders,
    };
  }

  /// Reflects changes in current event, then tests [eventDir] correct structure
  ///
  /// Should be explicitly called from UI to better handle possible errors
  Future<void> changeEvent([String? eventDirectoryPath]) async {
    logger.i('Changing event');
    String? resolvedPath = eventDirectoryPath;
    if (resolvedPath == null) {
      // Fallback database lookup for backward compatibility with legacy tests
      try {
        final db = DatabaseWrapper.getDatabase();
        final event = await db.getCurrentAction();
        resolvedPath = event?.domovskyAdresarPath;
      } catch (e) {
        logger.w('Failed to lookup active event from database in changeEvent fallback: $e');
      }
    }

    if (resolvedPath == null) {
      eventDir = null;
      logger.w('No event directory path provided or found in database');
      return;
    }

    // prevent unnecessary actions
    if (resolvedPath == eventDir?.path) {
      logger.i('Event directory is already set');
      return;
    }
    
    logger.i('Event directory path changed: $resolvedPath');
    Directory? candidate = Directory(resolvedPath);
    try {
      await _checkEventDirectoryExists(candidate);
      await _validateSubfolders(candidate);
      if (_ioCheckOnChange) {
        final ok = await verifyWritableReadable(candidate);
        if (!ok) {
          logger.w(
              'IO sanity check failed for existing event directory: ${candidate.path}');
        }
      }
      eventDir = candidate;
    } catch (e) {
      // Log error and handle gracefully for production and general desync recovery
      logger.e('Failed to change event directory gracefully: $e');
      eventDir = null;
    }
  }

  /// Simple backup of the database to event directory
  /// Throws FileOperationException on any failure (missing directory, file, or copy failure).
  Future<void> backupDB() async {
    if (eventDir == null) {
      if (_mode != FileManagerMode.inMemory) {
        logger.e('Event directory is null');
        throw FileOperationException('Event directory is null; cannot backup database');
      }
      return;
    }

    try {
      final backupDir = Directory(path.join(eventDir!.path, 'backup'));
      await backupDir.create(recursive: true);
      await preflightWrite(backupDir);
      
      final newName = await nameCollisionSolver(backupDir, 'db_backup.sqlite');
      if (newName == null) {
        logger.e('Error resolving name collision for backup file');
        throw FileOperationException('Could not resolve unique name for backup file');
      }
      final backupFile = File(path.join(backupDir.path, newName));
      
      try {
        final db = DatabaseWrapper.getDatabase();
        await db.backupDatabase(backupFile.path);
        logger.i('Backup created successfully via SQLite VACUUM INTO: ${backupFile.path}');
      } catch (e) {
        logger.e('Error creating database backup: $e');
        throw FileOperationException('Backup failed', e);
      }
    } on FileOperationException {
      rethrow;
    } catch (e) {
      logger.e('Error creating backup: $e');
      throw FileOperationException('Backup operation failed', e);
    }
  }

  /// Generic method to copy a file to a specific subfolder inside the active event
  Future<String> copyToEventFolder(File source, String subfolderName) async {
    AppLogger.l.d('[FileManager] copyToEventFolder START source=${source.path} subfolder=$subfolderName mode=${_mode.value}');

    // 1. Path Traversal Shield
    assert(!subfolderName.contains('..') && !subfolderName.contains('/') && !subfolderName.contains('\\'),
        'Path traversal detected in subfolderName: $subfolderName');

    if (_mode == FileManagerMode.inMemory) {
      logger.d('Copy to event folder skipped (memory mode) - returning path');
      return source.path;
    }
    if (eventDir == null) {
      logger.e('Event directory is null');
      throw FileOperationException('Event directory is null; cannot save file');
    }

    // 2. Naming & Safety rules
    const int maxFileNameLength = 200;
    final originalName = path.basename(source.path);
    if (originalName.length > maxFileNameLength) {
      logger.w('Filename too long: $originalName');
      throw FileOperationException('Filename too long');
    }

    try {
      final size = await source.length();
      final int maxUploadFileSize = ZzaAppConfig.zpusobilostMaxUploadBytes;
      if (size > maxUploadFileSize) {
        logger.w('File too large: ${source.path} ($size bytes)');
        throw FileTooLargeException(actualBytes: size, maxBytes: maxUploadFileSize);
      }
    } on FileTooLargeException {
      rethrow;
    } catch (e) {
      logger.e('Error inspecting source file: $e');
      throw FileOperationException('Failed to inspect source file', e);
    }

    try {
      final targetDir = Directory(path.join(eventDir!.path, subfolderName));
      await targetDir.create(recursive: true);
      await preflightWrite(targetDir, requiredBytes: await source.length());

      // 3. Czech characters are safe! Sanitization strips only illegal filesystem chars
      final sanitizedName = originalName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final newName = await nameCollisionSolver(targetDir, sanitizedName);
      if (newName == null) {
        logger.e('Error resolving name collision for copied file');
        throw FileOperationException('Could not resolve unique name for copied file');
      }

      final destinationFile = File(path.join(targetDir.path, newName));
      try {
        await copyAtomic(source, destinationFile);
        logger.i('File copied to: ${destinationFile.path}');
        return newName;
      } catch (e) {
        logger.e('Error copying file atomically: $e');
        throw FileOperationException('Failed to copy file', e);
      }
    } on FileOperationException {
      rethrow;
    } catch (e) {
      logger.e('Error during copy operation: $e');
      throw FileOperationException('Failed to copy file', e);
    }
  }

  /// Copies picker-provided bytes into a subfolder of the active event.
  ///
  /// Android document pickers can return readable bytes without a stable local
  /// filesystem path. This method is the platform-neutral upload boundary: the
  /// source is normalized into the app-owned event directory before its name is
  /// persisted or displayed by the file viewer.
  Future<String> copyBytesToEventFolder(
    Uint8List bytes,
    String originalName,
    String subfolderName,
  ) async {
    AppLogger.l.d(
      '[FileManager] copyBytesToEventFolder START name=$originalName '
      'subfolder=$subfolderName mode=${_mode.value} size=${bytes.length}',
    );

    assert(
      !subfolderName.contains('..') &&
          !subfolderName.contains('/') &&
          !subfolderName.contains('\\'),
      'Path traversal detected in subfolderName: $subfolderName',
    );


    final maxUploadFileSize = ZzaAppConfig.zpusobilostMaxUploadBytes;
    if (bytes.length > maxUploadFileSize) {
      throw FileTooLargeException(
        actualBytes: bytes.length,
        maxBytes: maxUploadFileSize,
      );
    }

    final sanitizedName = path
        .basename(originalName)
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    if (sanitizedName.isEmpty || sanitizedName.length > 200) {
      throw FileOperationException('Invalid filename');
    }

    if (_mode == FileManagerMode.inMemory) {
      return 'memory://$subfolderName/$sanitizedName';
    }
    if (eventDir == null) {
      throw FileOperationException(
        'Event directory is null; cannot save file',
      );
    }

    try {
      final targetDir = Directory(path.join(eventDir!.path, subfolderName));
      await targetDir.create(recursive: true);
      await preflightWrite(targetDir, requiredBytes: bytes.length);
      final newName = await nameCollisionSolver(targetDir, sanitizedName);
      if (newName == null) {
        throw FileOperationException(
          'Could not resolve unique name for copied file',
        );
      }
      final destinationFile = File(path.join(targetDir.path, newName));
      await writeBytesAtomic(destinationFile, bytes);
      logger.i('File bytes copied to: ${destinationFile.path}');
      return newName;
    } on FileOperationException {
      rethrow;
    } catch (e) {
      logger.e('Error during byte upload: $e');
      throw FileOperationException('Failed to copy file bytes', e);
    }
  }

  void _validateSubfolderName(String subfolderName) {
    if (subfolderName.contains('..') ||
        subfolderName.contains('/') ||
        subfolderName.contains('\\')) {
      throw ArgumentError.value(
        subfolderName,
        'subfolderName',
        'Path traversal detected in subfolderName',
      );
    }
  }

  /// Verifies if a file exists in the specified event subfolder
  Future<bool> verifyEventFileExists(String subfolderName, String fileName) async {
    // 1. Path Traversal Shield
    _validateSubfolderName(subfolderName);

    if (_mode == FileManagerMode.inMemory) {
      return true; // Simple mock behavior
    }

    if (eventDir == null) {
      logger.e('Event directory is null');
      return false;
    }

    final filePath = resolveEventFilePath(subfolderName, fileName);
    if (filePath == null) return false;

    final expectedFile = File(filePath);
    if (await expectedFile.exists()) {
      try {
        await expectedFile.openRead(0, 1).isEmpty;
        return true;
      } catch (e) {
        logger.e('File is not readable: ${expectedFile.path}');
      }
    } else {
      logger.e('File not found: ${expectedFile.path}');
    }
    return false;
  }

  /// Resolves the absolute path for event files, protecting internal directory structures
  String? resolveEventFilePath(String subfolderName, String filename) {
    _validateSubfolderName(subfolderName);

    if (_mode == FileManagerMode.inMemory) {
      return 'memory://$subfolderName/$filename';
    }
    if (eventDir == null) return null;
    
    return path.isAbsolute(filename)
        ? filename
        : path.join(eventDir!.path, subfolderName, filename);
  }

  /// Returns directory where zpusobilosti are stored for current event
  ///
  /// Use in cooperation when getting zpusobilost files from [MemoryOsoba] instances
  /// If [eventDir] is null in non-inMemory modes, throws an exception
  Future<Directory> getZpusobilostFolder() async {
    // In inMemory mode, return synthetic directory (matches writeTempCsvBytes pattern)
    if (_mode == FileManagerMode.inMemory) {
      logger.d('Zpusobilost folder in memory mode: memory://zpusobilosti');
      AppLogger.l.d('[FileManager] getZpusobilostFolder -> memory mode');
      return Directory('memory://zpusobilosti');
    }

    // In persistent modes, require eventDir to be set
    if (eventDir == null) {
      logger.e('Event directory is null', stackTrace: StackTrace.current);
      logger.i('FileManager mode: ${_mode.value}');
      throw FileOperationException('Event directory is null; cannot resolve zpusobilost folder');
    }
    return Directory(path.join(eventDir!.path, 'zpusobilosti'));
  }

  /// Uploads a zpusobilost (qualification document) file to the event directory.
  /// Returns the filename on success. Throws FileOperationException on any failure.
  @Deprecated('Use copyToEventFolder instead')
  Future<String> putZpusobilost(File pickedFile) async {
    return copyToEventFolder(pickedFile, 'zpusobilosti');
  }

  /// Tests if [MemoryOsoba.zpusobilostPath] is valid (and readable)
  ///
  /// [osoba] - the person object containing the zpusobilost file path
  /// If file is not found, it will set the path to null and return false
  @Deprecated('Use verifyEventFileExists instead')
  Future<bool> validateZpusobilost(MemoryOsoba osoba) async {
    if (osoba.potvrzeniPath == null) {
      return true; // Not an error - file is optional
    }
    final exists = await verifyEventFileExists('zpusobilosti', osoba.potvrzeniPath!);
    if (!exists) {
      osoba.potvrzeniPath = null;
    }
    return exists;
  }

  Future<void> _checkEventDirectoryExists(Directory candidate) async {
    if (!await candidate.exists()) {
      logger.e('Event directory not found: ${candidate.path}');
      throw FileSystemException('Event directory not found: ${candidate.path}');
    }
  }

  Future<void> _validateSubfolders(Directory candidate) async {
    for (var subFolder in subFolders) {
      Directory subDir = Directory(path.join(candidate.path, subFolder));
      if (!await subDir.exists()) {
        logger.e('Subfolder not found: $subFolder');
        throw FileSystemException(
            'Subfolder not found: $subFolder in ${candidate.path}');
      }
    }
  }

  /// Quick IO sanity check: create/write/read/delete a tiny probe file in [dir].
  Future<bool> verifyWritableReadable(Directory dir) async {
    final probe = File(path.join(dir.path, '.io_probe'));
    try {
      logger.d('FILEMANAGER TRACE: probe write start ${probe.path} at ${DateTime.now()}');
      await probe.writeAsString('probe');
      logger.d('FILEMANAGER TRACE: probe write done ${probe.path} at ${DateTime.now()}');
      final content = await probe.readAsString();
      logger.d('FILEMANAGER TRACE: probe read done len=${content.length} at ${DateTime.now()}');
      await probe.delete();
      return content == 'probe';
    } catch (e, st) {
      logger.e('IO probe failed in ${dir.path}', error: e, stackTrace: st);
      try {
        if (await probe.exists()) {
          await probe.delete();
        }
      } catch (_) {}
      return false;
    }
  }

  /// Preflight checks before attempting a write-heavy operation.
  ///
  /// Ensures `dir` is an existing directory and writable. If `requiredBytes`
  /// is provided, it logs a warning because cross-platform free-space checks
  /// are not implemented here. Throws `PermissionDeniedException` or
  /// `FileOperationException` on failures.
  Future<void> preflightWrite(Directory dir, {int requiredBytes = 0}) async {
    // Ensure it's an existing directory
    final type = await FileSystemEntity.type(dir.path);
    if (type != FileSystemEntityType.directory) {
      logger.e('Preflight target is not a directory: ${dir.path}');
      throw FileOperationException('Preflight target is not a directory: ${dir.path}');
    }

    // Quick writable/readable probe
    final ok = await verifyWritableReadable(dir);
    if (!ok) {
      logger.e('Preflight IO probe failed for ${dir.path}');
      throw PermissionDeniedException('No write/read access to: ${dir.path}');
    }

    if (requiredBytes > 0) {
      // Cross-platform disk free-space check not implemented; log as note
      logger.i('PreflightNote: requested requiredBytes=$requiredBytes, ' 
          'but no reliable free-space check available on this platform');
    }
  }

  // ========== Temporary CSV File Operations ==========

  /// Writes CSV bytes to a temporary file and returns the absolute path.
  ///
  /// Behavior varies by mode:
  /// - inMemory: Returns synthetic path, no disk write
  /// - persist: Writes to test/test_outputs/temp/ for debugging
  /// - production: Uses path_provider temporary directory
  ///
  /// [bytes] - The CSV data to write
  /// [suggestedName] - Suggested filename (will be sanitized)
  ///
  /// Returns the absolute path to the created temp file.
  Future<String> writeTempCsvBytes(
    Uint8List bytes, {
    required String suggestedName,
  }) async {
    final String sanitized = _sanitizeFileName(suggestedName);
    final String resolvedName = sanitized.isEmpty ? 'import.csv' : sanitized;

    switch (_mode) {
      case FileManagerMode.inMemory:
        // Return synthetic path, don't write to disk
        logger.d('Temp CSV in memory mode: memory://temp/$resolvedName');
        AppLogger.l.d('[FileManager] writeTempCsvBytes SKIP memory mode -> memory://temp/$resolvedName size=${bytes.length}');
        return 'memory://temp/$resolvedName';

      case FileManagerMode.persist:
        // Write to test outputs for debugging
        final String basePath = _testOutputPath ?? 'test/test_outputs';
        final Directory tempDir = Directory(path.join(basePath, 'temp'));
        await tempDir.create(recursive: true);
        final filename = uniqueTempName(resolvedName);
        final File target = File(path.join(tempDir.path, filename));
        try {
          await writeBytesAtomic(target, bytes);
          logger.d('Temp CSV written (persist): ${target.path}');
          AppLogger.l.d('[FileManager] writeTempCsvBytes FINISH persist -> ${target.path} size=${bytes.length}');
          return target.path;
        } catch (e) {
          logger.e('Failed to write temp CSV (persist): $e');
          throw TempFileException('Failed to write temp CSV', e);
        }

      case FileManagerMode.production:
        // Use path_provider
        final Directory tempDir = await getTemporaryDirectory();
        final filename = uniqueTempName(resolvedName);
        final File target = File(path.join(tempDir.path, filename));
        try {
          await writeBytesAtomic(target, bytes);
          logger.d('Temp CSV written (production): ${target.path}');
          AppLogger.l.d('[FileManager] writeTempCsvBytes FINISH production -> ${target.path} size=${bytes.length}');
          return target.path;
        } catch (e) {
          logger.e('Failed to write temp CSV (production): $e');
          throw TempFileException('Failed to write temp CSV', e);
        }
    }
  }

  /// Deletes a temporary file created by [writeTempCsvBytes].
  ///
  /// In inMemory mode, this is a no-op. Errors are logged but swallowed
  /// since temp file cleanup is non-critical.
  ///
  /// [filePath] - The absolute path returned by writeTempCsvBytes
  Future<void> deleteTempFile(String filePath) async {
    AppLogger.l.d('[FileManager] deleteTempFile START path=$filePath mode=${_mode.value}');
    if (_mode == FileManagerMode.inMemory) {
      logger.d('Temp file deletion skipped (memory mode): $filePath');
      AppLogger.l.d('[FileManager] deleteTempFile SKIP memory mode -> $filePath');
      return; // No-op in memory mode
    }

    final File file = File(filePath);
    if (await file.exists()) {
      try {
        await file.delete();
        logger.d('Temp file deleted: $filePath');
        AppLogger.l.d('[FileManager] deleteTempFile FINISH deleted=$filePath');
      } catch (error) {
        // Make temp deletion failures visible to caller for P0
        logger.w('Failed to delete temp file: $filePath', error: error);
        throw TempFileException('Failed to delete temp file: $filePath', error);
      }
    } else {
      logger.d('Temp file does not exist (already cleaned?): $filePath');
      AppLogger.l.d('[FileManager] deleteTempFile NOOP not-exists -> $filePath');
    }
  }

  /// Sanitizes a filename by removing invalid characters and ensuring .csv extension.
  String _sanitizeFileName(String input) {
    final String trimmed = input.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    // Remove filesystem separators and invalid characters
    final String withoutSeparators =
        trimmed.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    // Ensure .csv extension
    return withoutSeparators.endsWith('.csv')
        ? withoutSeparators
        : '$withoutSeparators.csv';
  }
}
