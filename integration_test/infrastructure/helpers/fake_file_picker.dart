import 'dart:typed_data';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';

import 'package:denik_zza/services/system/system_interface.dart';

/// Mock file picker for integration tests.
///
/// Configure mock result in setUp:
/// ```dart
/// final fakeFilePicker = FakeFilePicker();
/// SystemInterface.registerWith(fakeFilePicker);
/// fakeFilePicker.setMockResult(PlatformFile(
///   path: 'path/to/file.pdf',
///   name: 'file.pdf',
///   size: 1024,
/// ));
/// ```
class FakeFilePicker extends SystemInterface {
  PlatformFile? _mockResult;
  List<PlatformFile>? _mockFilesResult;
  Object? _mockError;

  /// Set the single-file result that pickSingleFile() or pickFiles() will return.
  void setMockResult(PlatformFile? result) {
    _mockResult = result;
    _mockFilesResult = result != null ? [result] : <PlatformFile>[];
    _mockError = null;
  }

  /// Set multiple files result that pickFiles() will return.
  void setMockFilesResult(List<PlatformFile> results) {
    _mockFilesResult = results;
    _mockResult = results.isNotEmpty ? results.first : null;
    _mockError = null;
  }

  /// Set an error that pick operations will throw.
  void setMockError(Object error) {
    _mockError = error;
    _mockResult = null;
    _mockFilesResult = null;
  }

  @override
  Future<PlatformFile?> pickSingleFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    if (_mockError != null) {
      throw _mockError!;
    }
    return _mockResult;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
  }) async {
    if (_mockError != null) {
      throw _mockError!;
    }
    return _mockFilesResult ?? (_mockResult != null ? [_mockResult!] : <PlatformFile>[]);
  }

  @override
  Future<bool> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async {
    await onLayout(format);
    return true;
  }

  String? mockSaveResult;
  Uint8List? lastSavedBytes;
  String? lastSavedFileName;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    required String fileName,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    required Uint8List bytes,
  }) async {
    if (_mockError != null) {
      throw _mockError!;
    }
    lastSavedFileName = fileName;
    lastSavedBytes = bytes;
    return mockSaveResult ?? fileName;
  }
}

/// A concrete test implementation of [PlatformFile] for mocks and fakes.
final class FakePlatformFile extends PlatformFile {
  @override
  final String name;

  @override
  final Uri uri;

  final String? _rawPath;
  final Uint8List? _bytes;
  final int? _size;

  FakePlatformFile({
    required this.name,
    String? path,
    Uint8List? bytes,
    int? size,
  })  : _rawPath = path,
        uri = path != null
            ? (path.startsWith('memory:') ? Uri.parse(path) : Uri.file(path))
            : Uri.parse('memory://$name'),
        _bytes = bytes,
        _size = size;

  @override
  String? get path => _rawPath ?? (uri.scheme == 'file' ? uri.toFilePath() : uri.toString());

  @override
  XFile get xFile =>
      _bytes != null ? XFile.fromData(_bytes, name: name) : XFile(path ?? name);

  @override
  int? lengthSync() {
    if (_size != null) return _size;
    if (_bytes != null) return _bytes.length;
    if (_rawPath != null && !_rawPath.contains('://')) {
      return File(_rawPath).lengthSync();
    }
    return null;
  }

  @override
  Future<int> length() async {
    if (_size != null) return _size;
    if (_bytes != null) return _bytes.length;
    if (_rawPath != null && !_rawPath.contains('://')) {
      return File(_rawPath).length();
    }
    return 0;
  }

  @override
  Future<Uint8List> readAsBytes() async {
    if (_bytes != null) return _bytes;
    if (_rawPath != null && !_rawPath.contains('://')) {
      final file = File(_rawPath);
      if (await file.exists()) {
        return file.readAsBytes();
      }
    }
    if (_size != null && _size > 0) {
      return Uint8List(_size);
    }
    return Uint8List(0);
  }

  @override
  Stream<Uint8List> readAsByteStream() => Stream.fromFuture(readAsBytes());
}
