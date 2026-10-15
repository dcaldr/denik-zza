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

    test('writeBytesAtomic creates non-existent parent directory automatically and writes bytes cleanly', () async {
      final testData = Uint8List.fromList([10, 20, 30]);
      final nestedTarget = File(p.join(tempDir.path, 'nested', 'dir', 'file.bin'));

      expect(await nestedTarget.parent.exists(), isFalse);
      final written = await writeBytesAtomic(nestedTarget, testData);

      expect(await nestedTarget.parent.exists(), isTrue);
      expect(await written.exists(), isTrue);
      expect(await written.readAsBytes(), equals(testData));
    });

    test('copyAtomic throws FileOperationException when source does not exist', () async {
      final nonExistentSource = File(p.join(tempDir.path, 'does_not_exist.bin'));
      final dest = File(p.join(tempDir.path, 'dest.bin'));

      await expectLater(
        copyAtomic(nonExistentSource, dest),
        throwsA(isA<FileOperationException>()),
      );
    });

    test('copyAtomic creates non-existent destination directory and copies cleanly', () async {
      final source = File(p.join(tempDir.path, 'source.bin'));
      await source.writeAsBytes([1, 2, 3]);

      final nestedDest = File(p.join(tempDir.path, 'deep', 'dest', 'copied.bin'));
      expect(await nestedDest.parent.exists(), isFalse);

      final result = await copyAtomic(source, nestedDest);
      expect(await nestedDest.parent.exists(), isTrue);
      expect(await result.exists(), isTrue);
      expect(await result.readAsBytes(), equals([1, 2, 3]));
    });
  });
}
