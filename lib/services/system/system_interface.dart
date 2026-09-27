import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Segregated interface for File Picker interactions
abstract interface class FilePickerInterface {
  /// Opens file explorer and returns selected files, or empty list if canceled.
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  });

  /// Opens file explorer and returns a single selected file, or null if canceled.
  Future<PlatformFile?> pickSingleFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  });

  /// Selects a directory and returns its absolute path, or null if canceled.
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
  });

  /// Opens save file dialog and writes [bytes] to the chosen location.
  /// Returns the selected path or URI string, or null if canceled.
  Future<String?> saveFile({
    String? dialogTitle,
    required String fileName,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    required Uint8List bytes,
  });
}

/// Segregated interface for Printing interactions
abstract interface class PrintingInterface {
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  });
}

/// Facade for System interactions (File Picker, Printing)
/// This allows us to mock these "Native UI" blocking calls during Integration Tests.
abstract class SystemInterface implements FilePickerInterface, PrintingInterface {
  static SystemInterface _instance = RealSystemInterface();
  static SystemInterface get instance => _instance;

  /// Injection method for tests
  static void registerWith(SystemInterface implementation) {
    _instance = implementation;
  }

  /// Resets instance to default production implementation
  static void reset() {
    _instance = RealSystemInterface();
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async => <PlatformFile>[];

  @override
  Future<PlatformFile?> pickSingleFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    final files = await pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
    );
    return files.isNotEmpty ? files.first : null;
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
  }) async => null;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    required String fileName,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    required Uint8List bytes,
  }) async => null;

  @override
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async => true;
}

/// The Production implementation that calls the real Native plugins.
class RealSystemInterface extends SystemInterface {
  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) {
    return FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
    );
  }

  @override
  Future<PlatformFile?> pickSingleFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) {
    return FilePicker.pickFile(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
    );
  }

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
  }) {
    return FilePicker.getDirectoryPath(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
    );
  }

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    required String fileName,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    required Uint8List bytes,
  }) async {
    final Uri? uri = await FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      type: type,
      allowedExtensions: allowedExtensions,
      bytes: bytes,
    );
    if (uri == null) {
      return null;
    }
    return uri.isScheme('file') ? uri.toFilePath() : uri.toString();
  }

  @override
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) {
    return Printing.layoutPdf(
      onLayout: onLayout,
      name: name,
      format: format,
      usePrinterSettings: usePrinterSettings,
      dynamicLayout: dynamicLayout,
    );
  }
}

/// A Configurable Stub implementation that does nothing (No UI) for tests.
class TestSystemInterface extends SystemInterface {
  PlatformFile? mockSingleFile;
  List<PlatformFile>? mockFiles;
  Object? mockPickError;
  final List<PlatformFile?> pickSingleQueue = <PlatformFile?>[];
  final List<List<PlatformFile>> pickQueue = <List<PlatformFile>>[];
  Object? mockPrintError;
  bool mockPrintResult = true;
  String? mockSaveResult;
  Uint8List? lastSavedBytes;
  String? lastSavedFileName;

  void enqueuePickResult(PlatformFile? file) => pickSingleQueue.add(file);
  void enqueuePickFilesResult(List<PlatformFile> files) => pickQueue.add(files);

  void setMockResult(PlatformFile? file) {
    mockSingleFile = file;
    mockFiles = file != null ? [file] : <PlatformFile>[];
    mockPickError = null;
  }

  void setMockFilesResult(List<PlatformFile> files) {
    mockFiles = files;
    mockSingleFile = files.isNotEmpty ? files.first : null;
    mockPickError = null;
  }

  void setMockError(Object error) {
    mockPickError = error;
    mockSingleFile = null;
    mockFiles = null;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    if (mockPickError != null) {
      throw mockPickError!;
    }
    if (pickQueue.isNotEmpty) {
      return pickQueue.removeAt(0);
    }
    return mockFiles ?? (mockSingleFile != null ? [mockSingleFile!] : <PlatformFile>[]);
  }

  @override
  Future<PlatformFile?> pickSingleFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    if (mockPickError != null) {
      throw mockPickError!;
    }
    if (pickSingleQueue.isNotEmpty) {
      return pickSingleQueue.removeAt(0);
    }
    return mockSingleFile ?? (mockFiles != null && mockFiles!.isNotEmpty ? mockFiles!.first : null);
  }

  @override
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async {
    if (mockPrintError != null) {
      throw mockPrintError!;
    }
    await onLayout(format);
    return mockPrintResult;
  }

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    required String fileName,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    required Uint8List bytes,
  }) async {
    if (mockPickError != null) {
      throw mockPickError!;
    }
    lastSavedFileName = fileName;
    lastSavedBytes = bytes;
    return mockSaveResult ?? fileName;
  }
}
