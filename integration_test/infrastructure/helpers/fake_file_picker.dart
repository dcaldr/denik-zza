import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';

import 'package:denik_zza/services/system/system_interface.dart';

/// Mock file picker for integration tests.
///
/// Configure mock result in setUp:
/// ```dart
/// final fakeFilePicker = FakeFilePicker();
/// FilePicker.platform = fakeFilePicker;
/// fakeFilePicker.setMockResult(FilePickerResult([
///   PlatformFile(path: 'path/to/file.pdf', name: 'file.pdf', size: 1024),
/// ]));
/// ```
///
/// Then when your app calls `FilePicker.platform.pickFiles(...)`,
/// it will return the mock result instead of opening a native dialog.
class FakeFilePicker implements SystemInterface {
  FilePickerResult? _mockResult;
  Object? _mockError;

  /// Set the result that pickFiles() will return.
  void setMockResult(FilePickerResult? result) {
    _mockResult = result;
    _mockError = null;
  }

  /// Set an error that pickFiles() will throw.
  void setMockError(Object error) {
    _mockError = error;
    _mockResult = null;
  }

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic onFileLoading,
    bool allowCompression = true,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    if (_mockError != null) {
      throw _mockError!;
    }
    return _mockResult;
  }

  @override
  Future<void> printPdf({
    required String name,
    required Future<Uint8List> Function(PdfPageFormat format) onLayout,
    PdfPageFormat format = PdfPageFormat.standard,
    bool usePrinterSettings = false,
    bool dynamicLayout = true,
  }) async {
    await onLayout(format);
  }
}
