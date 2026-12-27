import 'dart:math' as math;
import 'package:image/image.dart' as img;

/// Android adaptive safe-zone radius as a fraction of the foreground half-width.
/// 108 dp layer with a 16% inset per side; the safe circle is 33 dp in radius.
double androidSafeRatio({double inset = 0.16}) => 33 / (54 * (1 - 2 * inset));

/// Largest distance from the image centre to a pixel with alpha > 8, as a
/// fraction of the half-width. Pixels at or below alpha 8 are ignored.
double artRadiusRatio(img.Image image) {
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
