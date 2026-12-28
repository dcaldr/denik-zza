import 'dart:io';
import 'package:image/image.dart' as img;
import 'icon_geometry.dart';

/// Fails if the artwork leaves its mask. Radii are fractions of the image
/// half-width.
///
/// Android uses the enlarged foreground (16% inset, 33 dp safe radius).
/// Web maskable uses the unscaled artwork, since the full icon is unchanged.
void main() {
  final checks = <String, (String, double)>{
    'Android adaptive safe circle': ('assets/icon_creation/export/icon_foreground_432.png', androidSafeRatio()),
    'web maskable 80% circle': ('assets/icon_creation/export/icon_maskable_art_1024.png', 0.8),
  };

  var failed = false;
  for (final entry in checks.entries) {
    final (path, limit) = entry.value;
    final image = img.decodePng(File(path).readAsBytesSync());
    if (image == null) {
      stderr.writeln('[ERROR] Could not decode $path');
      exit(1);
    }
    final art = artRadiusRatio(image);
    final ok = art <= limit;
    if (!ok) failed = true;
    stdout.writeln(
      '${ok ? '[OK]  ' : '[FAIL]'} ${entry.key}: artwork '
      '${(art * 100).toStringAsFixed(1)}% <= ${(limit * 100).toStringAsFixed(1)}%',
    );
  }
  if (failed) exit(1);
}
