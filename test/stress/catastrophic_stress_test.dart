import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/utils/file_ops_atomic.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Catastrophic Filesystem Stress Tests', () {
    tearDown(() {
      // Clean up atomic file operation hooks after tests run
      setFileOpsAtomicTestHooks(writeHook: null, copyHook: null);
      for (final name in ['test_disk_full.tmp', 'source.tmp', 'dest.tmp']) {
        final f = File(name);
        if (f.existsSync()) {
          try {
            f.deleteSync();
          } catch (_) {}
        }
      }
    });

    test('Simulated Disk Full (OSError 28) on write throws FileSystemException', () async {
      // 1. Inject disk full hooks
      setFileOpsAtomicTestHooks(
        writeHook: (target, bytes) async {
          throw FileSystemException(
            'No space left on device',
            target.path,
            const OSError('No space left on device', 28),
          );
        },
      );

      // 2. Assert exception is thrown when attempting to write
      final testFile = File('test_disk_full.tmp');
      expect(
        () => writeBytesAtomic(testFile, Uint8List.fromList([1, 2, 3])),
        throwsA(isA<FileSystemException>().having(
          (e) => e.osError?.errorCode,
          'errorCode',
          equals(28),
        )),
      );
    });

    test('Simulated Permission Denied (OSError 13) on copy throws FileSystemException', () async {
      // 1. Inject permission denied hooks
      setFileOpsAtomicTestHooks(
        copyHook: (source, destination) async {
          throw FileSystemException(
            'Access denied',
            destination.path,
            const OSError('Access denied', 13),
          );
        },
      );

      // 2. Assert exception is thrown when attempting to copy
      final sourceFile = File('source.tmp');
      final destFile = File('dest.tmp');
      expect(
        () => copyAtomic(sourceFile, destFile),
        throwsA(isA<FileSystemException>().having(
          (e) => e.osError?.errorCode,
          'errorCode',
          equals(13),
        )),
      );
    });
  });
}
