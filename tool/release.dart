import 'dart:convert';
import 'dart:io';

/// Deník ZZA - Consolidated Release Tool
/// Single file for version validation, packaging, E2E canary metrics, and manifest generation.
Future<void> main(List<String> args) async {
  final command = args.isNotEmpty ? args[0] : 'help';
  final pubspec = File('pubspec.yaml');
  final version = _AppVersion.fromPubspec(pubspec);

  final subArg = args.length > 1 ? args[1] : null;

  switch (command) {
    case 'version-check':
      stdout.writeln('Version validated: ${version.raw} (SemVer: ${version.semver}, Quad: ${version.quadPart})');
      break;

    case 'bench-e2e':
      await _runE2eBenchmark(version, target: subArg);
      break;

    case 'package-inno':
      await _packageInno(version);
      break;

    case 'package-msix':
      await _packageMsix(version);
      break;

    case 'package-zip':
      await _packageZip(version);
      break;

    case 'package-apk':
      await _packageApk(version);
      break;

    case 'package-aab':
      await _packageAab(version);
      break;

    case 'package-web':
      await _packageWeb(version);
      break;

    case 'package-linux-native':
      await _packageLinuxNative(version);
      break;

    case 'package-linux-wsl':
      await _packageLinuxWsl(version);
      break;

    case 'check-available':
      await _checkAvailable(version);
      break;

    case 'check-keys':
      final verified = await _verifySigningKeys();
      if (verified == null) exit(1);
      break;

    case 'release':
      await _runRelease();
      break;

    case 'manifest':
      await _generateManifest(version);
      break;

    case 'sync-fixtures':
      _syncTestFixtures();
      break;

    case 'clear-fixtures':
      _clearTestFixtures();
      break;

    default:
      stdout.writeln('Použití: dart run tool/release.dart <command> [arg]');
      stdout.writeln('Příkazy: check-available, check-keys, release, version-check, bench-e2e [windows|android|linux], sync-fixtures, clear-fixtures, package-inno, package-msix, package-zip, package-apk, package-aab, package-web, package-linux-wsl, manifest');
      exit(1);
  }
}

// =============================================================================
// 1. VERSION VALIDATION (Strict Fail-Fast)
// =============================================================================

class _AppVersion {
  final int major, minor, patch, build;
  final String raw;

  _AppVersion({required this.major, required this.minor, required this.patch, required this.build, required this.raw});

  String get semver => '$major.$minor.$patch';
  String get quadPart => '$major.$minor.$patch.$build';

  static _AppVersion fromPubspec(File file) {
    if (!file.existsSync()) throw FileSystemException('pubspec.yaml nebyl nalezen.');
    final match = RegExp(r'^version:\s*([^\r\n]+)', multiLine: true).firstMatch(file.readAsStringSync());
    if (match == null) throw const FormatException('V pubspec.yaml chybí řádek version:');

    final raw = match.group(1)!.trim();
    final parts = RegExp(r'^(\d+)\.(\d+)\.(\d+)\+(\d+)$').firstMatch(raw);
    if (parts == null) {
      throw FormatException(
        'Neplatný formát verze: "$raw". Vyžadován je formát "X.Y.Z+B" (např. 0.99.0+1).',
      );
    }

    final buildNum = int.parse(parts.group(4)!);
    if (buildNum < 1 || buildNum > 65535) {
      throw FormatException('Build number "$buildNum" musí být v rozsahu 1-65535 (limit MSIX).');
    }

    return _AppVersion(
      major: int.parse(parts.group(1)!),
      minor: int.parse(parts.group(2)!),
      patch: int.parse(parts.group(3)!),
      build: buildNum,
      raw: raw,
    );
  }
}

// =============================================================================
// 2. E2E CANARY BENCHMARK (Jurský Park macro-loop indicator)
// =============================================================================

Future<void> _runE2eBenchmark(_AppVersion version, {String? target}) async {
  const testPath = 'integration_test/tests/protected/jursky_park_e2e_test.dart';
  final flutterCmd = Platform.isWindows ? 'flutter.bat' : 'flutter';
  final chosen = (target ?? (Platform.isWindows ? 'windows' : 'linux')).toLowerCase();

  final metricsDir = Directory('dist/metrics');
  if (!metricsDir.existsSync()) metricsDir.createSync(recursive: true);

  if (chosen == 'android') {
    // 1. Android Device Detection & Metadata Inspection
    final devices = await _getConnectedFlutterDevices();
    final androidDevice = devices.firstWhere(
      (d) => (d['targetPlatform'] as String? ?? '').toLowerCase().contains('android'),
      orElse: () => {},
    );

    if (androidDevice.isEmpty) {
      stderr.writeln('\n============================================================');
      stderr.writeln('[WARNING] Android E2E Performance Canary byl PŘESKOČEN!');
      stderr.writeln('          Důvod: Žádné připojené Android zařízení ani spuštěný emulátor.');
      stderr.writeln('          Pro doplnění spusťte emulátor (např. "flutter emulators --launch <id>")');
      stderr.writeln('          a následně spusťte:');
      stderr.writeln('          make bench-e2e-android');
      stderr.writeln('============================================================\n');
      return;
    }

    final isEmulator = androidDevice['emulator'] == true;
    final deviceName = androidDevice['name'] ?? 'Android Device';
    final deviceSdk = androidDevice['sdk'] ?? 'unknown';
    final deviceArch = androidDevice['targetPlatform'] ?? 'android';
    final deviceId = androidDevice['id'] as String;

    stdout.writeln('-> Spouštím E2E Canary Benchmark (Jurský Park) na Androidu...');
    stdout.writeln('   Zařízení: $deviceName ($deviceId) | Typ: ${isEmulator ? "EMULÁTOR / SIMULÁTOR" : "FYZICKÉ ZAŘÍZENÍ"}');
    stdout.writeln('   Systém: $deviceSdk | Arch: $deviceArch | Verifikace: Všechny DB & UI assertions aktivní');

    _syncTestFixtures();
    final sw = Stopwatch()..start();
    late final int exitCode;
    try {
      final proc = await Process.start(
        flutterCmd,
        ['test', '-d', deviceId, testPath],
        mode: ProcessStartMode.inheritStdio,
        runInShell: true,
      );
      exitCode = await proc.exitCode;
    } finally {
      _clearTestFixtures();
    }
    sw.stop();

    if (exitCode != 0) {
      stderr.writeln('\n[CHYBA] Android E2E Canary test selhal s kódem $exitCode (porušena integrita dat / assertion).');
      exit(exitCode);
    }

    final duration = sw.elapsedMilliseconds / 1000.0;
    final gitCommit = await _getGitCommit();
    final metricFile = File('${metricsDir.path}/jursky_park_workflow_android.json');

    metricFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'suite': 'jursky_park_workflow',
        'target_device': 'android',
        'device_type': isEmulator ? 'emulator' : 'physical_device',
        'device_name': deviceName,
        'device_os': deviceSdk,
        'device_arch': deviceArch,
        'app_version': version.raw,
        'git_commit': gitCommit,
        'duration_seconds': duration,
        'exit_code': exitCode,
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    stdout.writeln('-> [OK] Android E2E Canary ověřeno (100% testů a assertions prošlo za ${duration.toStringAsFixed(1)} s).');
    stdout.writeln('   Metrika uložena do: ${metricFile.path}');
    return;
  }

  if (chosen == 'linux') {
    stdout.writeln('-> Spouštím E2E Canary Benchmark (Jurský Park) na Linuxu...');
    stdout.writeln('   Verifikace: Všechny DB & UI assertions aktivní (Fail-Fast)');

    final sw = Stopwatch()..start();
    Process proc;
    if (Platform.isWindows) {
      final wslDir = _toWslPath(Directory.current.path);
      proc = await Process.start(
        'wsl',
        ['bash', '-c', "cd '$wslDir' && flutter test -d linux $testPath"],
        mode: ProcessStartMode.inheritStdio,
        runInShell: true,
      );
    } else {
      proc = await Process.start(
        flutterCmd,
        ['test', '-d', 'linux', testPath],
        mode: ProcessStartMode.inheritStdio,
        runInShell: true,
      );
    }

    final exitCode = await proc.exitCode;
    sw.stop();

    if (exitCode != 0) {
      stderr.writeln('\n[CHYBA] Linux E2E Canary test selhal s kódem $exitCode.');
      exit(exitCode);
    }

    final duration = sw.elapsedMilliseconds / 1000.0;
    final gitCommit = await _getGitCommit();
    final metricFile = File('${metricsDir.path}/jursky_park_workflow_linux.json');

    metricFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'suite': 'jursky_park_workflow',
        'target_device': 'linux',
        'app_version': version.raw,
        'git_commit': gitCommit,
        'duration_seconds': duration,
        'exit_code': exitCode,
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    stdout.writeln('-> [OK] Linux E2E Canary ověřeno (100% testů a assertions prošlo za ${duration.toStringAsFixed(1)} s).');
    stdout.writeln('   Metrika uložena do: ${metricFile.path}');
    return;
  }

  // Windows Default Desktop
  stdout.writeln('-> Spouštím E2E Canary Benchmark (Jurský Park) na Windows...');
  stdout.writeln('   Zařízení: windows | Verifikace: Všechny DB & UI assertions aktivní (Fail-Fast)');

  final sw = Stopwatch()..start();
  final proc = await Process.start(
    flutterCmd,
    ['test', '-d', 'windows', testPath],
    mode: ProcessStartMode.inheritStdio,
    runInShell: true,
  );

  final exitCode = await proc.exitCode;
  sw.stop();

  if (exitCode != 0) {
    stderr.writeln('\n[CHYBA] Windows E2E Canary test selhal s kódem $exitCode (porušena integrita dat / assertion).');
    exit(exitCode);
  }

  final duration = sw.elapsedMilliseconds / 1000.0;
  final gitCommit = await _getGitCommit();
  final metricFile = File('${metricsDir.path}/jursky_park_workflow_windows.json');

  metricFile.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'suite': 'jursky_park_workflow',
      'target_device': 'windows',
      'device_type': 'desktop',
      'app_version': version.raw,
      'git_commit': gitCommit,
      'duration_seconds': duration,
      'exit_code': exitCode,
      'recorded_at': DateTime.now().toUtc().toIso8601String(),
    }),
  );
  stdout.writeln('-> [OK] Windows E2E Canary ověřeno (100% testů a assertions prošlo za ${duration.toStringAsFixed(1)} s).');
  stdout.writeln('   Metrika uložena do: ${metricFile.path}');
}

// =============================================================================
// 3. PACKAGING (Inno, MSIX, Portable ZIP, APK, Web, Linux WSL)
// =============================================================================

Future<void> _packageInno(_AppVersion version) async {
  stdout.writeln('-> Balení Inno Setup...');
  final issFile = File('windows/installer/inno_setup.iss');
  final iscc = _findIscc();
  if (iscc == null) {
    stderr.writeln('[CHYBA] Inno Setup kompilátor (ISCC.exe) nebyl nalezen.');
    exit(1);
  }

  final res = await Process.run(iscc, ['/DMyAppVersion=${version.semver}', issFile.path], runInShell: true);
  if (res.exitCode != 0) {
    stderr.write(res.stderr);
    exit(res.exitCode);
  }

  final src = File('build/installer/DenikZZA_Setup_v${version.semver}.exe');
  final dst = File('dist/DenikZZA_Setup_v${version.semver}.exe');
  src.copySync(dst.path);
  stdout.writeln('[OK] Inno Setup: ${dst.path}');
}

Future<void> _packageMsix(_AppVersion version) async {
  stdout.writeln('-> Balení MSIX...');
  Directory('dist').createSync(recursive: true);

  final certPath = _resolveMsixCertificatePath();
  var certPassword = Platform.environment['MSIX_CERT_PASSWORD']?.trim();
  final allowTestCert = Platform.environment['MSIX_ALLOW_TEST_CERT'] == '1';

  if (certPath != null && (certPassword == null || certPassword.isEmpty) && !allowTestCert) {
    certPassword = _promptMsixPassword(certPath);
  }

  final args = <String>['run', 'msix:create', '--version', version.quadPart];
  if (certPath != null && certPassword != null && certPassword.isNotEmpty) {
    args.addAll(['--certificate-path', certPath, '--certificate-password', certPassword]);
    stdout.writeln('   [OK] Používám vlastní MSIX certifikát: $certPath');
  } else if (allowTestCert) {
    stdout.writeln('   [VAROVÁNÍ] MSIX_ALLOW_TEST_CERT=1 -> používám testovací certifikát (NEVHODNÉ PRO RELEASE).');
  } else {
    stderr.writeln('********************************************************************');
    stderr.writeln('[CHYBA PODPISU MSIX] Release MSIX vyžaduje váš .pfx certifikát!');
    stderr.writeln('  1. Umístěte certifikát jako windows/msix_cert.pfx (nebo nastavte \$env:MSIX_CERT_PATH)');
    stderr.writeln('  2. Zadejte heslo v promptu nebo nastavte \$env:MSIX_CERT_PASSWORD');
    stderr.writeln('  (Pro čistě testovací build nastavte \$env:MSIX_ALLOW_TEST_CERT = "1")');
    stderr.writeln('********************************************************************');
    exit(1);
  }

  final res = await Process.run('dart.bat', args, runInShell: true);
  if (res.exitCode != 0) {
    stderr.write(res.stderr);
    exit(res.exitCode);
  }

  final src = File('build/windows/x64/runner/Release/denik_zza.msix');
  final outName = allowTestCert
      ? 'TEST_ONLY_DenikZZA_v${version.semver}.msix'
      : 'DenikZZA_v${version.semver}.msix';
  final dst = File('dist/$outName');
  src.copySync(dst.path);
  stdout.writeln('[OK] MSIX: ${dst.path}');
}

Future<void> _packageZip(_AppVersion version) async {
  stdout.writeln('-> Balení Portable ZIP...');
  final releaseDir = Directory('build/windows/x64/runner/Release');
  final dst = File('dist/DenikZZA_v${version.semver}_portable.zip');

  if (Platform.isWindows) {
    final absSource = releaseDir.absolute.path;
    final absDest = dst.absolute.path;
    final psCommand = "Compress-Archive -Path '$absSource\\*' -DestinationPath '$absDest' -Force";
    final res = await Process.run('powershell', ['-NoProfile', '-Command', psCommand]);
    if (res.exitCode != 0) {
      stderr.write(res.stderr);
      exit(res.exitCode);
    }
  } else {

    final res = await Process.run('zip', ['-r', '-q', dst.path, '.'], workingDirectory: releaseDir.path);
    if (res.exitCode != 0) {
      stderr.write(res.stderr);
      exit(res.exitCode);
    }
  }
  stdout.writeln('[OK] Portable ZIP: ${dst.path}');
}

Future<void> _packageApk(_AppVersion version) async {
  stdout.writeln('-> Kopírování Android APK (všech architektur)...');
  final allowDebugSigning = Platform.environment['ALLOW_DEBUG_SIGNING'] == '1';
  final isDebugSigned = allowDebugSigning || !_hasAndroidKeystore();
  if (isDebugSigned) {
    stdout.writeln('   ******************************************************************');
    stdout.writeln('   [VAROVÁNÍ] ${allowDebugSigning ? "ALLOW_DEBUG_SIGNING=1" : "Chybí android/upload-keystore.jks"}!');
    stdout.writeln('   APK balíčky jsou podepsány pouze DEBUG klíčem Androidu (TEST_ONLY).');
    stdout.writeln('   ******************************************************************');
  }
  final prefix = isDebugSigned ? 'TEST_ONLY_' : '';
  final apkDir = Directory('build/app/outputs/flutter-apk');
  if (!apkDir.existsSync()) {
    stderr.writeln('[CHYBA] Složka ${apkDir.path} nebyla nalezena.');
    exit(1);
  }

  // 1. Universal APK
  final uniSrc = File('${apkDir.path}/app-release.apk');
  if (uniSrc.existsSync()) {
    final dst = File('dist/${prefix}denik-zza-v${version.semver}.apk');
    uniSrc.copySync(dst.path);
    stdout.writeln('   [OK] Univerzální APK: ${dst.path}');
  }

  // 2. Split per ABI APKs
  final splits = [
    ('app-arm64-v8a-release.apk', 'dist/${prefix}denik-zza-v${version.semver}-arm64-v8a.apk'),
    ('app-armeabi-v7a-release.apk', 'dist/${prefix}denik-zza-v${version.semver}-armeabi-v7a.apk'),
    ('app-x86_64-release.apk', 'dist/${prefix}denik-zza-v${version.semver}-x86_64.apk'),
  ];

  for (final (srcName, dstPath) in splits) {
    final s = File('${apkDir.path}/$srcName');
    if (s.existsSync()) {
      s.copySync(dstPath);
      stdout.writeln('   [OK] Architektura APK: $dstPath');
    }
  }
}

Future<void> _packageAab(_AppVersion version) async {
  stdout.writeln('-> Kopírování Google Play App Bundle (AAB)...');
  final src = File('build/app/outputs/bundle/release/app-release.aab');
  if (!src.existsSync()) {
    stderr.writeln('[CHYBA] Nebyl nalezen soubor: ${src.path}');
    exit(1);
  }
  final allowDebugSigning = Platform.environment['ALLOW_DEBUG_SIGNING'] == '1';
  final isDebugSigned = allowDebugSigning || !_hasAndroidKeystore();
  if (isDebugSigned) {
    stdout.writeln('   ******************************************************************');
    stdout.writeln('   [POZOR / VAROVÁNÍ] ${allowDebugSigning ? "ALLOW_DEBUG_SIGNING=1" : "Chybí android/upload-keystore.jks"}!');
    stdout.writeln('   Tento AAB balíček je podepsán pouze DEBUG klíčem (TEST_ONLY)!');
    stdout.writeln('   GOOGLE PLAY TENTO BALÍČEK NEPŘIJME (není určen pro distribuci)!');
    stdout.writeln('   ******************************************************************');
  }
  final prefix = isDebugSigned ? 'TEST_ONLY_' : '';
  final dst = File('dist/${prefix}denik-zza-v${version.semver}.aab');
  src.copySync(dst.path);
  stdout.writeln('[OK] Android App Bundle: ${dst.path}');
}

Future<void> _packageWeb(_AppVersion version) async {
  stdout.writeln('-> Balení Web SPA...');
  final webDir = Directory('build/web');
  final dst = File('dist/denik-zza-v${version.semver}_web.zip');

  if (Platform.isWindows) {
    final script = 'Compress-Archive -Path "${webDir.path}\\*" -DestinationPath "${dst.path}" -Force';
    final res = await Process.run('powershell', ['-NoProfile', '-NonInteractive', '-Command', script], runInShell: true);
    if (res.exitCode != 0) {
      stderr.write(res.stderr);
      exit(res.exitCode);
    }
  } else {
    final res = await Process.run('zip', ['-r', '-q', dst.path, '.'], workingDirectory: webDir.path);
    if (res.exitCode != 0) {
      stderr.write(res.stderr);
      exit(res.exitCode);
    }
  }
  stdout.writeln('[OK] Web SPA: ${dst.path}');
}

Future<void> _packageLinuxNative(_AppVersion version) async {
  stdout.writeln('-> Balení nativního Linux Bundle...');
  final dst = File('dist/denik-zza-v${version.semver}_linux_x64.tar.gz');
  final res = await Process.run('tar', ['-czf', dst.path, '-C', 'build/linux/x64/release/bundle', '.']);
  if (res.exitCode != 0) {
    stderr.write(res.stderr);
    exit(res.exitCode);
  }
  stdout.writeln('[OK] Linux Tarball: ${dst.path}');
}

Future<void> _packageLinuxWsl(_AppVersion version) async {
  stdout.writeln('-> Balení Linux Bundle přes WSL...');
  Directory('dist').createSync(recursive: true);
  final wslDir = _toWslPath(Directory.current.path);
  final dst = File('dist/denik-zza-v${version.semver}_linux_x64.tar.gz');
  final res = await Process.run(
    'wsl',
    ['bash', '-c', "cd '$wslDir' && tar -czf dist/denik-zza-v${version.semver}_linux_x64.tar.gz -C build/linux/x64/release/bundle ."],
    runInShell: true,
  );
  if (res.exitCode != 0) {
    stderr.write(res.stderr);
    exit(res.exitCode);
  }
  stdout.writeln('[OK] Linux Tarball (WSL): ${dst.path}');
}

// =============================================================================
// 4. MANIFEST & HASHES
// =============================================================================

Future<void> _generateManifest(_AppVersion version) async {
  final dist = Directory('dist');
  final artifacts = <Map<String, dynamic>>[];
  final shaLines = <String>[];

  final hasKeystore = _hasAndroidKeystore();
  final allowDebugSigning = Platform.environment['ALLOW_DEBUG_SIGNING'] == '1';
  final allowTestCert = Platform.environment['MSIX_ALLOW_TEST_CERT'] == '1';
  final isTestBuild = allowDebugSigning || allowTestCert;

  final exts = ['.exe', '.msix', '.zip', '.apk', '.aab', '.tar.gz'];
  final versionToken = 'v${version.semver}';
  final files = dist
      .listSync()
      .whereType<File>()
      .where((f) {
        final name = f.uri.pathSegments.last;
        final lower = name.toLowerCase();
        if (!exts.any(lower.endsWith)) return false;
        if (!name.contains(versionToken)) return false;
        if (!isTestBuild && name.startsWith('TEST_ONLY_')) return false;
        return true;
      })
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final f in files) {
    final name = f.uri.pathSegments.last;
    final hash = await _sha256(f);
    final len = f.lengthSync();
    artifacts.add({'name': name, 'size_bytes': len, 'sha256': hash});
    shaLines.add('$hash  $name');
  }

  File('dist/SHA256SUMS.txt').writeAsStringSync('${shaLines.join('\n')}\n');

  final metrics = <String, String>{};
  final e2eMetrics = <String, dynamic>{};
  final metricsDir = Directory('dist/metrics');
  if (metricsDir.existsSync()) {
    for (final mf in metricsDir.listSync(recursive: true).whereType<File>()) {
      final name = mf.uri.pathSegments.last;
      metrics[name] = mf.path.replaceAll(r'\', '/');
      if (name.startsWith('jursky_park_workflow_') && name.endsWith('.json')) {
        try {
          e2eMetrics[name] = jsonDecode(mf.readAsStringSync());
        } catch (_) {}
      }
    }
  }

  final manifest = {
    'version': version.raw,
    'semver': version.semver,
    'git_commit': await _getGitCommit(),
    'built_at': DateTime.now().toUtc().toIso8601String(),
    'build_type': isTestBuild ? 'TEST_ONLY_DO_NOT_DISTRIBUTE' : 'release',
    'android_signing': (hasKeystore && !allowDebugSigning) ? 'release_upload_key' : 'DEBUG_FALLBACK_NOT_FOR_STORE',
    'artifacts': artifacts,
    'metrics': metrics,
    'e2e_metrics': e2eMetrics,
  };

  File('dist/RELEASE_MANIFEST.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(manifest),
  );
  stdout.writeln('[SUCCESS] Manifest hotov: ${artifacts.length} artefaktů, ${metrics.length} metrik.');
}

// =============================================================================
// HELPERS
// =============================================================================

const String _fixturesBundlePath =
    'integration_test/infrastructure/data/fixtures_bundle.g.dart';

void _syncTestFixtures() {
  final fixturesDir = Directory('integration_test/infrastructure/data/fixtures');
  if (!fixturesDir.existsSync()) return;

  final files = fixturesDir.listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final buf = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT EDIT BY HAND.')
    ..writeln('// Generated from integration_test/infrastructure/data/fixtures/')
    ..writeln('const Map<String, String> bundledTestFixturesGzipBase64 = {');

  for (final file in files) {
    final name = file.uri.pathSegments.last;
    final encoded = base64Encode(gzip.encode(file.readAsBytesSync()));
    final escapedName = name.replaceAll("'", r"\'");
    buf.writeln("  '$escapedName': '$encoded',");
  }
  buf.writeln('};');

  File(_fixturesBundlePath).writeAsStringSync(buf.toString());
  stdout.writeln('   [OK] Připraveno ${files.length} testovacích fixtur pro Android E2E.');
}

void _clearTestFixtures() {
  File(_fixturesBundlePath).writeAsStringSync(
    '// GENERATED CODE - DO NOT EDIT BY HAND.\n'
    '// Populated dynamically by `dart run tool/release.dart sync-fixtures` for mobile E2E runs.\n'
    '// Remains empty by default so release builds and desktop tests incur zero overhead.\n'
    'const Map<String, String> bundledTestFixturesGzipBase64 = {};\n',
  );
}

String _toWslPath(String windowsPath) {
  final normalized = windowsPath.replaceAll(r'\', '/');
  final match = RegExp(r'^([A-Za-z]):/(.*)$').firstMatch(normalized);
  if (match != null) {
    return '/mnt/${match.group(1)!.toLowerCase()}/${match.group(2)}';
  }
  return normalized;
}

Future<void> _runRelease() async {
  final keyEnv = await _verifySigningKeys();
  if (keyEnv == null) {
    exit(1);
  }
  final sw = Stopwatch()..start();
  final process = await Process.start(
    'make',
    ['release-available'],
    mode: ProcessStartMode.inheritStdio,
    environment: {
      ...Platform.environment,
      ...keyEnv,
    },
  );
  final code = await process.exitCode;
  sw.stop();
  final elapsed = sw.elapsed;
  final formatted =
      '${elapsed.inHours.toString().padLeft(2, '0')}:'
      '${(elapsed.inMinutes % 60).toString().padLeft(2, '0')}:'
      '${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
  stdout.writeln(
    code == 0
        ? '[OK] Celkový čas release: $formatted'
        : '[CHYBA] Release skončil s kódem $code po čase: $formatted',
  );
  exit(code);
}

/// Verifies available signing keys & passwords without leaking them.
/// Returns a map of verified password env vars, or `null` if any check failed.
Future<Map<String, String>?> _verifySigningKeys() async {
  stdout.writeln('=== Kontrola podpisových klíčů a hesel ===');
  var hasError = false;
  final verifiedEnv = <String, String>{};

  // 1. Windows MSIX (.pfx)
  final msixCert = _resolveMsixCertificatePath();
  if (msixCert == null) {
    stdout.writeln('[CHYBÍ] Windows MSIX certifikát (windows/msix_cert.pfx nebo \$env:MSIX_CERT_PATH).');
  } else {
    stdout.writeln('-> Kontroluji Windows MSIX: $msixCert');
    var msixPass = Platform.environment['MSIX_CERT_PASSWORD']?.trim();
    if (msixPass == null || msixPass.isEmpty) {
      msixPass = _promptMaskedPassword('   Zadejte heslo pro MSIX PFX (skrytý vstup)');
    }
    if (msixPass == null || msixPass.isEmpty) {
      stderr.writeln('[CHYBA] MSIX heslo nebylo zadáno.');
      hasError = true;
    } else if (Platform.isWindows) {
      final res = Process.runSync(
        'powershell',
        [
          '-NoProfile',
          '-Command',
          r'$c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($env:__PFX_PATH, $env:__PFX_PASS); '
              r'Write-Output ("OK|" + $c.NotAfter.ToString("yyyy-MM-dd")); $c.Dispose()',
        ],
        environment: {
          ...Platform.environment,
          '__PFX_PATH': msixCert,
          '__PFX_PASS': msixPass,
        },
      );
      if (res.exitCode == 0) {
        final out = (res.stdout as String).trim();
        final expiry = out.startsWith('OK|') ? out.substring(3) : 'neznámá';
        stdout.writeln('[OK] MSIX certifikát a heslo jsou platné: $msixCert (platný do: $expiry)');
        verifiedEnv['MSIX_CERT_PASSWORD'] = msixPass;
      } else {
        stderr.writeln('[CHYBA] Neplatné heslo nebo poškozený MSIX certifikát: $msixCert');
        hasError = true;
      }
    } else {
      stdout.writeln('[SKIP] Ověření hesla pro MSIX .pfx je podporováno na Windows ($msixCert nalezen).');
    }
  }

  // 2. Android Keystore (.jks)
  final keystore = _resolveAndroidKeystoreFile();
  if (keystore == null) {
    stdout.writeln('[CHYBÍ] Android keystore (android/upload-keystore.jks).');
  } else {
    stdout.writeln('-> Kontroluji Android keystore: ${keystore.path}');
    var storePass = Platform.environment['KEYSTORE_PASSWORD']?.trim();
    if (storePass == null || storePass.isEmpty) {
      storePass = Platform.environment['ANDROID_KEYSTORE_PASSWORD']?.trim();
    }
    if (storePass == null || storePass.isEmpty) {
      storePass = _readKeyProperty('storePassword');
    }
    if (storePass == null || storePass.isEmpty) {
      storePass = _promptMaskedPassword('   Zadejte heslo pro Android keystore (skrytý vstup)');
    }
    if (storePass == null || storePass.isEmpty) {
      stderr.writeln('[CHYBA] Heslo pro Android keystore nebylo zadáno.');
      hasError = true;
    } else {
      final res = Process.runSync(
        'keytool',
        ['-list', '-keystore', keystore.path, '-storepass:env', '__KT_PASS'],
        environment: {
          ...Platform.environment,
          '__KT_PASS': storePass,
        },
        runInShell: Platform.isWindows,
      );
      if (res.exitCode == 0) {
        stdout.writeln('[OK] Android keystore a heslo jsou platné: ${keystore.path}');
        verifiedEnv['KEYSTORE_PASSWORD'] = storePass;
      } else {
        stderr.writeln('[CHYBA] Neplatné heslo nebo nedostupný keytool pro Android keystore: ${keystore.path}');
        hasError = true;
      }
    }
  }

  if (hasError) {
    return null;
  }
  stdout.writeln('[OK] Všechny dostupné podpisové klíče prošly kontrolou.');
  return verifiedEnv;
}

File? _resolveAndroidKeystoreFile() {
  for (final p in ['android/upload-keystore.jks', 'android/app/upload-keystore.jks']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  return null;
}

String? _readKeyProperty(String key) {
  final f = File('android/key.properties');
  if (!f.existsSync()) return null;
  for (final line in f.readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final idx = trimmed.indexOf('=');
    if (idx <= 0) continue;
    if (trimmed.substring(0, idx).trim() == key) {
      final value = trimmed.substring(idx + 1).trim();
      return value.isEmpty ? null : value;
    }
  }
  return null;
}

String? _promptMaskedPassword(String prompt) {
  if (!stdin.hasTerminal) return null;
  stdout.write('$prompt: ');
  try {
    stdin.echoMode = false;
    final value = stdin.readLineSync()?.trim();
    return (value == null || value.isEmpty) ? null : value;
  } catch (_) {
    return null;
  } finally {
    try {
      stdin.echoMode = true;
    } catch (_) {}
    stdout.writeln();
  }
}

String? _promptMsixPassword(String certPath) =>
    _promptMaskedPassword('Zadejte heslo pro MSIX PFX ($certPath)');

String? _resolveMsixCertificatePath() {
  final envPath = Platform.environment['MSIX_CERT_PATH']?.trim();
  if (envPath != null && envPath.isNotEmpty && File(envPath).existsSync()) {
    return envPath;
  }
  final defaultCert = File('windows/msix_cert.pfx');
  if (defaultCert.existsSync()) return defaultCert.path;
  return null;
}

bool _hasAndroidKeystore() {
  return File('android/upload-keystore.jks').existsSync() ||
      File('android/app/upload-keystore.jks').existsSync();
}

Future<String> _sha256(File file) async {
  if (Platform.isWindows) {
    final res = await Process.run('certutil', ['-hashfile', file.path, 'SHA256']);
    if (res.exitCode == 0) {
      final lines = (res.stdout as String).split(RegExp(r'[\r\n]+')).map((l) => l.trim().replaceAll(' ', '')).where((l) => l.length == 64).toList();
      if (lines.isNotEmpty) return lines.first.toLowerCase();
    }
  } else {
    final res = await Process.run('sha256sum', [file.path]);
    if (res.exitCode == 0) {
      return (res.stdout as String).split(RegExp(r'\s+')).first.toLowerCase();
    }
  }
  throw StateError('Výpočet SHA-256 selhal pro: ${file.path}');
}


Future<String> _getGitCommit() async {
  try {
    final res = await Process.run('git', ['rev-parse', '--short', 'HEAD']);
    if (res.exitCode == 0) return (res.stdout as String).trim();
  } catch (_) {}
  return 'unknown';
}

String? _findIscc() {
  try {
    final res = Process.runSync('where', ['iscc']);
    if (res.exitCode == 0) {
      final line = (res.stdout as String).split(RegExp(r'[\r\n]+')).firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
      if (line.isNotEmpty) return line.trim();
    }
  } catch (_) {}
  final paths = [
    '${Platform.environment['LOCALAPPDATA']}\\Programs\\Inno Setup 6\\ISCC.exe',
    '${Platform.environment['ProgramFiles(x86)']}\\Inno Setup 6\\ISCC.exe',
    '${Platform.environment['ProgramFiles']}\\Inno Setup 6\\ISCC.exe',
  ];
  for (final p in paths) {
    if (File(p).existsSync()) return p;
  }
  return null;
}

Future<void> _checkAvailable(_AppVersion version) async {
  stdout.writeln('============================================================');
  stdout.writeln('  Deník ZZA - Přehled dostupných formátů a toolchainů');
  stdout.writeln('============================================================');

  // 1. Host Flutter Version
  String hostFlutter = 'Neznámá';
  try {
    final res = await Process.run(Platform.isWindows ? 'flutter.bat' : 'flutter', ['--version']);
    if (res.exitCode == 0) {
      final firstLine = (res.stdout as String).split(RegExp(r'[\r\n]+')).firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
      hostFlutter = firstLine.trim();
    }
  } catch (_) {}
  stdout.writeln('Hostitelský systém: ${Platform.operatingSystem} (${Platform.operatingSystemVersion})');
  stdout.writeln('Hostitelský Flutter: $hostFlutter');
  stdout.writeln('Cílová verze appky:  ${version.raw} (SemVer: ${version.semver})');
  stdout.writeln('------------------------------------------------------------');

  // 2. Windows
  stdout.writeln('[Windows]');
  stdout.writeln('  - Portable ZIP:         [DOSTUPNÉ]');
  final msixCert = _resolveMsixCertificatePath();
  if (msixCert != null) {
    stdout.writeln('  - MSIX balíček:         [PŘIPRAVENO] (certifikát: $msixCert)');
  } else {
    stdout.writeln('  - MSIX balíček:         [CHYBÍ CERTIFIKÁT] (release vyžaduje windows/msix_cert.pfx nebo \$env:MSIX_CERT_PATH)');
  }
  final iscc = _findIscc();
  if (iscc != null) {
    stdout.writeln('  - Inno Setup instalátor: [DOSTUPNÉ] ($iscc)');
  } else {
    stdout.writeln('  - Inno Setup instalátor: [NEDOSTUPNÉ] (chybí ISCC.exe: winget install JRSoftware.InnoSetup)');
  }

  // 3. Android
  stdout.writeln('\n[Android]');
  stdout.writeln('  - Sideload APK:         [DOSTUPNÉ]');
  if (_hasAndroidKeystore()) {
    stdout.writeln('  - Google Play AAB:      [PŘIPRAVENO] (nalezen android/upload-keystore.jks)');
  } else {
    stdout.writeln('  - Google Play AAB:      [VAROVÁNÍ - CHYBÍ KLÍČ] (chybí android/upload-keystore.jks, release bude podepsán pouze DEBUG klíčem)');
  }

  // 4. Web
  stdout.writeln('\n[Web]');
  stdout.writeln('  - Offline SPA ZIP:      [POZASTAVENO] (odloženo pro pozdější krok)');

  // 5. Linux / WSL
  stdout.writeln('\n[Linux]');
  if (Platform.isLinux) {
    stdout.writeln('  - Linux Tarball:        [DOSTUPNÉ] (nativní Linux hostitel)');
  } else if (Platform.isWindows) {
    String? wslFlutterVersion;
    bool hasWsl = false;
    try {
      final wslCheck = await Process.run('where', ['wsl']);
      hasWsl = wslCheck.exitCode == 0;
    } catch (_) {}

    if (hasWsl) {
      try {
        final res = await Process.run('wsl', ['bash', '-i', '-c', 'which flutter >/dev/null 2>&1 && flutter --version 2>/dev/null || true']);
        final out = (res.stdout as String).trim();
        if (out.isNotEmpty && out.contains('Flutter')) {
          wslFlutterVersion = out.split(RegExp(r'[\r\n]+')).firstWhere((l) => l.trim().startsWith('Flutter'), orElse: () => '');
        }
      } catch (_) {}

      if (wslFlutterVersion != null) {
        if (hostFlutter.isNotEmpty && wslFlutterVersion.contains(hostFlutter.split('•').first.trim())) {
          stdout.writeln('  - Linux Tarball (WSL):  [DOSTUPNÉ] (verze Flutteru ve WSL sedí: $wslFlutterVersion)');
        } else {
          stdout.writeln('  - Linux Tarball (WSL):  [VAROVÁNÍ - NESHODA VERZÍ]');
          stdout.writeln('      Windows: $hostFlutter');
          stdout.writeln('      WSL:     $wslFlutterVersion');
        }
      } else {
        stdout.writeln('  - Linux Tarball (WSL):  [NEDOSTUPNÉ] (WSL nemá vlastní Linux Flutter SDK; sdílené Windows SDK selhává na CRLF)');
      }
    } else {
      stdout.writeln('  - Linux Tarball:        [NEDOSTUPNÉ] (vyžaduje Linux hostitele nebo WSL)');
    }
  }

  // 6. Apple
  stdout.writeln('\n[Apple]');
  stdout.writeln('  - macOS / iOS:          [NEDOSTUPNÉ] (vyžaduje macOS a Xcode)');
  stdout.writeln('============================================================');
}

Future<List<Map<String, dynamic>>> _getConnectedFlutterDevices() async {
  try {
    final flutterCmd = Platform.isWindows ? 'flutter.bat' : 'flutter';
    final res = await Process.run(flutterCmd, ['devices', '--machine']);
    if (res.exitCode == 0) {
      final jsonList = jsonDecode(res.stdout as String) as List<dynamic>;
      return jsonList.cast<Map<String, dynamic>>();
    }
  } catch (_) {}
  return [];
}

