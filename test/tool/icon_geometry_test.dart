import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import '../../tool/icon_geometry.dart';

img.Image _blank() => img.Image(width: 100, height: 100, numChannels: 4);

void main() {
  test('artRadiusRatio is 0 for a fully transparent image', () {
    expect(artRadiusRatio(_blank()), 0);
  });

  test('artRadiusRatio measures the farthest opaque pixel from the centre', () {
    final image = _blank()..setPixelRgba(99, 50, 255, 255, 255, 255);
    // Pixel centre is (99.5, 50.5); centre is (50, 50).
    expect(artRadiusRatio(image), closeTo(math.sqrt(49.5 * 49.5 + 0.25) / 50, 1e-9));
  });

  test('artRadiusRatio ignores pixels with alpha 8 or less', () {
    final faint = _blank()..setPixelRgba(99, 50, 255, 255, 255, 8);
    expect(artRadiusRatio(faint), 0);
    final visible = _blank()..setPixelRgba(99, 50, 255, 255, 255, 9);
    expect(artRadiusRatio(visible), greaterThan(0.98));
  });

  test('androidSafeRatio is the 33 dp safe radius over the 36.72 dp inset half-width', () {
    expect(androidSafeRatio(), closeTo(33 / 36.72, 1e-9));
  });
}
