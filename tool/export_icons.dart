import 'dart:io';

/// Renders every icon file from the master SVG with Inkscape. Each size is
/// drawn at its own pixel count instead of downscaled from one PNG.
///
/// Each platform gets the artwork scale its own safe area allows. The artwork
/// itself is never edited; only its scale, outline and canvas change.
void main() {
  const masterPath = 'assets/icon_creation/form_bandage_icon_proper_size_full.svg';
  const outDir = 'assets/icon_creation/export';

  // Scales are limited by each safe area (see tool/check_icon_masks.dart).
  const androidScale = 1.6; // adaptive foreground, safe circle 0.899
  const androidSquash = 0.88; // document 12% shorter, keeps the bottom-left corner inside the circle
  const maskableScale = 1.3; // web maskable, safe circle 0.8
  const fullScale = 1.36; // iOS, macOS, Play, web, legacy Android (no mask limit)
  const tileScale = 1.7; // Windows, Linux, favicon: no mask, art fills the tile
  const smallStroke = 1.2; // outline added for sizes 64 px and below
  const smallSizes = [16, 22, 24, 32, 48, 64];
  const largeSizes = [96, 128, 256, 512];

  final master = File(masterPath).readAsStringSync();
  final full = _variant(master, fullScale, background: true);
  final inkscape = _findInkscape();
  if (inkscape == null) {
    final requiredOutputs = [
      '$outDir/icon_full_1024.png',
      '$outDir/icon_foreground_432.png',
      '$outDir/icon_foreground_1024.png',
      '$outDir/icon_macos_1024.png',
      '$outDir/icon_maskable_1024.png',
      '$outDir/icon_maskable_art_1024.png',
      '$outDir/icon_apple_180.png',
      '$outDir/icon_store_512.png',
      for (final n in largeSizes) '$outDir/sizes/icon_full_$n.png',
      for (final n in smallSizes) '$outDir/sizes-small/icon_small_$n.png',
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
    final macosSvg = write('macos.svg', _macosCanvas(full));
    final androidSvg = write('android.svg', _scaleArtwork(master, androidScale, squash: androidSquash));
    final maskableSvg = write('maskable.svg', _variant(master, maskableScale, background: true));
    final maskableArtSvg = write('maskable_art.svg', _variant(master, maskableScale));
    final iosDarkSvg = write('ios_dark.svg', _variant(master, fullScale));
    final tileSvg = write('tile.svg', _variant(master, tileScale, background: true));
    final smallSvg = write(
      'small.svg',
      _variant(master, tileScale, background: true, stroke: smallStroke),
    );

    Directory('$outDir/sizes').createSync(recursive: true);
    Directory('$outDir/sizes-small').createSync(recursive: true);
    final jobs = <(String, String, int)>[
      (fullSvg, '$outDir/icon_full_1024.png', 1024),
      (androidSvg, '$outDir/icon_foreground_432.png', 432),
      (iosDarkSvg, '$outDir/icon_foreground_1024.png', 1024),
      (macosSvg, '$outDir/icon_macos_1024.png', 1024),
      (maskableSvg, '$outDir/icon_maskable_1024.png', 1024),
      (maskableArtSvg, '$outDir/icon_maskable_art_1024.png', 1024),
      (fullSvg, '$outDir/icon_apple_180.png', 180),
      (fullSvg, '$outDir/icon_store_512.png', 512),
      for (final n in largeSizes) (tileSvg, '$outDir/sizes/icon_full_$n.png', n),
      for (final n in smallSizes) (smallSvg, '$outDir/sizes-small/icon_small_$n.png', n),
    ];
    for (final (svg, out, width) in jobs) {
      _export(inkscape, svg, out, width);
    }

    File('$outDir/icon_full.svg').writeAsStringSync(_variant(master, tileScale, background: true));

    Directory('$outDir/layers').createSync(recursive: true);
    File('$outDir/layers/icon_layer_background.svg')
        .writeAsStringSync(_hideArtwork(full));
    File('$outDir/layers/icon_layer_foreground.svg').writeAsStringSync(master);
  } finally {
    tmp.deleteSync(recursive: true);
  }
}

/// Artwork at [scale], optionally on the blue background and with an outline.
String _variant(
  String master,
  double scale, {
  bool background = false,
  double stroke = 0,
}) {
  var svg = stroke > 0 ? _thicken(master, stroke) : master;
  svg = _scaleArtwork(svg, scale);
  return background ? _showBackground(svg) : svg;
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

/// Scales the artwork group about the canvas centre (114.3 / 2). [squash]
/// scales the height on top of [scale].
String _scaleArtwork(String svg, double scale, {double squash = 1}) {
  const centre = 114.3 / 2;
  final matrix = RegExp(r'id="layer1"\s+transform="matrix\(([^)]*)\)"');
  final match = matrix.firstMatch(svg);
  if (match == null) {
    stderr.writeln('[ERROR] "Vrstva 1" transform not found');
    exit(1);
  }
  final v = match.group(1)!.split(',').map(double.parse).toList();
  final a = v[0] * scale;
  final d = a * squash;
  final e = centre * (1 - scale) + scale * v[4];
  final f = centre * (1 - scale * squash) + scale * squash * v[5];
  return svg.replaceFirst(
    matrix,
    'id="layer1" transform="matrix($a,0,0,$d,$e,$f)"',
  );
}

/// Adds an outline of the artwork colour, so strokes thicken and the bandage
/// dots close up at small sizes.
String _thicken(String svg, double width) {
  final stroke = 'stroke:#f9f9f9;stroke-width:$width;stroke-linejoin:round';
  return svg
      .replaceFirst('stroke-width:0.420009', stroke)
      .replaceFirst('stroke-width:0.181324', stroke);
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
