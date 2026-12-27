import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../data/fixtures_bundle.g.dart';

/// Resolves a bundled test fixture to a real, readable file path on the
/// current device.
///
/// - Desktop / CI: reads the fixture straight from the workspace (test CWD is
///   the repository root).
/// - Android / iOS: extracts the fixture from the bundled asset into the app
///   sandbox, which the app process can read. (Tests inject a fake file picker,
///   so the OS document picker is never involved.)
///
/// Throws [FileSystemException] when the fixture cannot be materialised. A
/// silent fallback would surface much later as a confusing upload failure.
Future<String> resolveFixturePath(String filename) async {
  // 1. Direct workspace location (desktop / CI).
  final localPath =
      path.join('integration_test', 'infrastructure', 'data', 'fixtures', filename);
  if (await File(localPath).exists()) {
    return path.canonicalize(localPath);
  }

  // 2. Already extracted into the app sandbox by a previous run.
  final appDocs = await getApplicationDocumentsDirectory();
  final sandboxPath = path.join(appDocs.path, 'fixtures', filename);
  if (await File(sandboxPath).exists()) {
    return sandboxPath;
  }

  // 3. Extract the bundled asset into the sandbox.
  final assetKey = 'integration_test/infrastructure/data/fixtures/$filename';
  try {
    final byteData = await rootBundle.load(assetKey);
    final sandboxFile = File(sandboxPath);
    await sandboxFile.parent.create(recursive: true);
    await sandboxFile.writeAsBytes(
      byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
    );
    return sandboxPath;
  } catch (error) {
    // 4. Fallback: extract from test-only generated bundle (Android/iOS without asset bloat).
    final bundled = bundledTestFixturesGzipBase64[filename];
    if (bundled != null) {
      final sandboxFile = File(sandboxPath);
      await sandboxFile.parent.create(recursive: true);
      await sandboxFile.writeAsBytes(gzip.decode(base64Decode(bundled)));
      return sandboxPath;
    }

    throw FileSystemException(
      'Fixture "$filename" is neither in the workspace nor bundleable as '
      '\'$assetKey\' (rootBundle.load failed: $error)',
      localPath,
    );
  }
}
