import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:path/path.dart' as path;

void main() {
  group('Security: Path Traversal Vulnerability in FileManager', () {
    final fileManager = FileManager();
    late Directory tempDir;

    setUp(() async {
      // Create a unique temporary directory for this test run to prevent any collision or pollution
      tempDir = await Directory.systemTemp.createTemp('gap_02_path_traversal_sandbox');
      fileManager.setMode(
        FileManagerMode.persist,
        testOutputPath: tempDir.path,
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
      fileManager.setProductionMode();
    });

    test('Scenario G2a (RED): createNewEventDataDir with path traversal payload escapes sandbox', () async {
      final homeDir = await fileManager.getHomeDir();
      expect(homeDir, isNotNull);

      // Traversal payload escaping the sandbox home folder
      const traversalPayload = '../escaped_event_directory';
      
      final createdDir = await fileManager.createNewEventDataDir(traversalPayload);
      expect(createdDir, isNotNull);
      
      // Clean up the escaped directory if created
      addTearDown(() async {
        if (await createdDir!.exists()) {
          await createdDir.delete(recursive: true);
        }
      });

      // CORE ASSERTION: In the failing state, the created directory escapes 
      // the home directory sandbox boundaries because the path contains '../' or resolves outside.
      final isInsideHome = path.isWithin(homeDir!.path, createdDir!.path);
      expect(
        isInsideHome, 
        true, 
        reason: 'Event directory escaped the home directory sandbox boundaries: ${createdDir.path}',
      );
    });
  });
}
