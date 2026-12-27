import 'dart:io';

/// Renders every icon file from the master SVG with Inkscape. Each size is
/// drawn at its own pixel count instead of downscaled from one PNG.
///
/// Variants change only the background visibility, the artwork scale, or the
/// canvas padding. The artwork itself is never edited.
void main() {
  const masterPath = 'assets/icon_creation/form_bandage_icon_proper_size_full.svg';
  const outDir = 'assets/icon_creation/export';
  const androidArtScale = 1.45;
  const sizes = [16, 22, 24, 32, 48, 64, 96, 128, 180, 256, 512];

  final master = File(masterPath).readAsStringSync();
  final full = _showBackground(master);
  final inkscape = _findInkscape();
  if (inkscape == null) {
    final requiredOutputs = [
      '$outDir/icon_full_1024.png',
      '$outDir/icon_foreground_432.png',
      '$outDir/icon_foreground_1024.png',
      '$outDir/icon_macos_1024.png',
      '$outDir/icon_store_512.png',
      for (final n in sizes) '$outDir/sizes/icon_full_$n.png',
    ];
    if (requiredOutputs.every((p) => File(p).existsSync())) {
      stdout.writeln(
          '[SKIP] Inkscape nebyl nalezen; pouzivam existujici vygenerovane ikony.');
      return;
    }
    stderr.writeln(
        '[ERROR] Inkscape nebyl nalezen na PATH ani ve standardnich slozkach a ikony chybi.');
    exit(1);
  }
  final tmp = Directory.systemTemp.createTempSync('icon_export_');
  try {
    String write(String name, String content) =>
        (File('${tmp.path}/$name')..writeAsStringSync(content)).path;

    final fullSvg = write('full.svg', full);
    final androidSvg = write('android.svg', _scaleArtwork(master, androidArtScale));
    final macosSvg = write('macos.svg', _macosCanvas(full));

    Directory('$outDir/sizes').createSync(recursive: true);
    final jobs = <(String, String, int)>[
      (fullSvg, '$outDir/icon_full_1024.png', 1024),
      (androidSvg, '$outDir/icon_foreground_432.png', 432),
      (masterPath, '$outDir/icon_foreground_1024.png', 1024),
      (macosSvg, '$outDir/icon_macos_1024.png', 1024),
      for (final n in sizes) (fullSvg, '$outDir/sizes/icon_full_$n.png', n),
    ];
    for (final (svg, out, width) in jobs) {
      _export(inkscape, svg, out, width);
    }

    File('$outDir/icon_store_512.png').writeAsBytesSync(
      File('$outDir/sizes/icon_full_512.png').readAsBytesSync(),
    );
    File('$outDir/icon_full.svg').writeAsStringSync(full);

    Directory('$outDir/layers').createSync(recursive: true);
    File('$outDir/layers/icon_layer_background.svg')
        .writeAsStringSync(_hideArtwork(full));
    File('$outDir/layers/icon_layer_foreground.svg').writeAsStringSync(master);
  } finally {
    tmp.deleteSync(recursive: true);
  }
}

String _showBackground(String svg) {
  final hidden = RegExp(r'(inkscape:label="pozadi"\s+style="display:)none');
  if (!hidden.hasMatch(svg)) {
    stderr.writeln('[ERROR] "pozadi" layer not found');
    exit(1);
  }
  return svg.replaceFirstMapped(hidden, (m) => '${m[1]}inline');
}

String _hideArtwork(String svg) =>
    svg.replaceFirst('id="layer1"', 'id="layer1" style="display:none"');

/// Scales the artwork group about the canvas centre (114.3 / 2).
String _scaleArtwork(String svg, double scale) {
  const centre = 114.3 / 2;
  final matrix = RegExp(r'id="layer1"\s+transform="matrix\(([^)]*)\)"');
  final match = matrix.firstMatch(svg);
  if (match == null) {
    stderr.writeln('[ERROR] "Vrstva 1" transform not found');
    exit(1);
  }
  final v = match.group(1)!.split(',').map(double.parse).toList();
  final a = v[0] * scale;
  final e = centre * (1 - scale) + scale * v[4];
  final f = centre * (1 - scale) + scale * v[5];
  return svg.replaceFirst(
    matrix,
    'id="layer1" transform="matrix($a,0,0,$a,$e,$f)"',
  );
}

/// Apple macOS grid: an 824 px rounded square with a 100 px transparent margin
/// on a 1024 px canvas.
String _macosCanvas(String full) {
  const canvas = 114.3;
  const shape = 824.0;
  const total = 1024.0;
  final framed = canvas * total / shape;
  final margin = (framed - canvas) / 2;
  final radius = 185 / shape * canvas;
  final framedSvg = full.replaceFirst(
    'viewBox="0 0 114.3 114.3"',
    'viewBox="${-margin} ${-margin} $framed $framed"',
  );
  return framedSvg.replaceFirstMapped(
    RegExp(r'<rect(\s+style="display:inline;fill:#1e88e5)'),
    (m) => '<rect rx="$radius" ry="$radius"${m[1]}',
  );
}

String? _findInkscape() {
  final cmd = Platform.isWindows ? 'inkscape.com' : 'inkscape';
  try {
    final check = Process.runSync(
      Platform.isWindows ? 'where' : 'which',
      [cmd],
    );
    if (check.exitCode == 0) {
      final first = (check.stdout as String)
          .split(RegExp(r'[\r\n]+'))
          .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
      if (first.isNotEmpty) return first.trim();
    }
  } catch (_) {}

  if (Platform.isWindows) {
    final candidates = [
      r'D:\Program Files\Inkscape\bin\inkscape.com',
      r'C:\Program Files\Inkscape\bin\inkscape.com',
      if (Platform.environment['ProgramFiles'] != null)
        '${Platform.environment['ProgramFiles']}\\Inkscape\\bin\\inkscape.com',
      if (Platform.environment['LOCALAPPDATA'] != null)
        '${Platform.environment['LOCALAPPDATA']}\\Programs\\Inkscape\\bin\\inkscape.com',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
  }
  return null;
}

void _export(String inkscape, String svg, String out, int width) {
  final result = Process.runSync(inkscape, [
    '--export-type=png',
    '--export-filename=$out',
    '--export-width=$width',
    '--export-background-opacity=0',
    svg,
  ]);
  if (result.exitCode != 0 || !File(out).existsSync()) {
    stderr.writeln('[ERROR] Inkscape export failed for $out: ${result.stderr}');
    exit(1);
  }
  stdout.writeln('Exported $out (${width}px)');
}
