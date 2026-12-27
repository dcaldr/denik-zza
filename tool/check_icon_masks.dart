import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;

/// Fails if the artwork leaves its mask. Radii are fractions of the image
/// half-width.
///
/// Android uses the enlarged foreground (16% inset, 33 dp safe radius).
/// Web maskable uses the unscaled artwork, since the full icon is unchanged.
void main() {
  const androidInset = 0.16;
  final androidLimit = 33 / (54 * (1 - 2 * androidInset));
  final checks = <String, (String, double)>{
    'Android adaptive safe circle': ('assets/icon_creation/export/icon_foreground_432.png', androidLimit),
    'web maskable 80% circle': ('assets/icon_creation/export/icon_foreground_1024.png', 0.8),
  };

  var failed = false;
  for (final entry in checks.entries) {
    final (path, limit) = entry.value;
    final image = img.decodePng(File(path).readAsBytesSync());
    if (image == null) {
      stderr.writeln('[ERROR] Could not decode $path');
      exit(1);
    }
    final art = _artRadiusRatio(image);
    final ok = art <= limit;
    if (!ok) failed = true;
    stdout.writeln(
      '${ok ? '[OK]  ' : '[FAIL]'} ${entry.key}: artwork '
      '${(art * 100).toStringAsFixed(1)}% <= ${(limit * 100).toStringAsFixed(1)}%',
    );
  }
  if (failed) exit(1);
}

double _artRadiusRatio(img.Image image) {
  final cx = image.width / 2;
  final cy = image.height / 2;
  var maxRadius = 0.0;
  for (final p in image) {
    if (p.a > 8) {
      final dx = p.x + 0.5 - cx;
      final dy = p.y + 0.5 - cy;
      maxRadius = math.max(maxRadius, math.sqrt(dx * dx + dy * dy));
    }
  }
  return maxRadius / cx;
}
