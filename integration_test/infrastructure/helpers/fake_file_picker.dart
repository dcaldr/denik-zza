import 'package:file_picker/file_picker.dart';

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
class FakeFilePicker {
  FilePickerResult? _mockResult;

  /// Set the result that pickFiles() will return.
  void setMockResult(FilePickerResult? result) {
    _mockResult = result;
  }

  /// Called by file_picker when the user taps the file picker button.
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    return _mockResult;
  }
}
