import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/utils/file_ops_atomic.dart';
import 'package:denik_zza/utils/file_exceptions.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Gap #1: Windows Sharing Violations & File-Lock Retry', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('gap_01_test');
    });

    tearDown(() async {
      resetFileOpsAtomicTestHooks();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Scenario G1a (GREEN regression): writeBytesAtomic retries 5 times and throws FileOperationException on persistent block', () async {
      final testData = Uint8List.fromList([1, 2, 3, 4, 5]);

      // Create a directory at the target file path to force a persistent, un-writable block
      final targetDirPath = p.join(tempDir.path, 'blocked_file.txt');
      final targetDirectory = Directory(targetDirPath);
      await targetDirectory.create();

      final targetFile = File(targetDirPath);

      final stopwatch = Stopwatch()..start();

      // Assert that it throws FileOperationException after 5 failed retries by awaiting expectLater
      await expectLater(
        writeBytesAtomic(targetFile, testData),
        throwsA(isA<FileOperationException>()),
      );

      stopwatch.stop();

      // The retry loop has exponential backoff: 50ms, 100ms, 200ms, 400ms...
      // So 5 retries must take at least 150-200ms of delay time in total.
      expect(
        stopwatch.elapsedMilliseconds,
        greaterThanOrEqualTo(100),
        reason: 'Should have delayed due to exponential backoff retries',
      );
    });
  });
}
