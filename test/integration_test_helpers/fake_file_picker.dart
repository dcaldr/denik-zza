import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';

import 'package:denik_zza/services/system/system_interface.dart';

/// Minimal FakeFilePicker for widget tests (mirrors integration helper)
class FakeFilePicker implements SystemInterface {
  FilePickerResult? _mockResult;
  Object? _mockError;

  void setMockResult(FilePickerResult? result) {
    _mockResult = result;
    _mockError = null;
  }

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
