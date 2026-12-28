import 'dart:io';
import 'package:image/image.dart' as img;

/// Writes the web icon set from the per-size renders: favicon.png (32),
/// favicon.ico (16/32/48), favicon.svg, apple-touch-icon.png (180) and the
/// maskable manifest icons (192/512, artwork at the maskable scale).
/// Must run after flutter_launcher_icons, which overwrites these files.
void main() {
  const smallDir = 'assets/icon_creation/export/sizes-small';
  const exportDir = 'assets/icon_creation/export';

  img.Image load(String path) {
    final image = img.decodePng(File(path).readAsBytesSync());
    if (image == null) {
      stderr.writeln('[ERROR] Could not decode $path');
      exit(1);
    }
    return image;
  }

  img.Image small(int px) => load('$smallDir/icon_small_$px.png');

  File('web/favicon.png').writeAsBytesSync(img.encodePng(small(32)));
  File('web/favicon.ico').writeAsBytesSync(
    img.IcoEncoder().encodeImages([small(16), small(32), small(48)]),
  );
  File('web/favicon.svg').writeAsBytesSync(File('$exportDir/icon_full.svg').readAsBytesSync());
  File('web/apple-touch-icon.png').writeAsBytesSync(
    File('$exportDir/icon_apple_180.png').readAsBytesSync(),
  );

  final maskable = load('$exportDir/icon_maskable_1024.png');
  for (final size in [192, 512]) {
    final resized = img.copyResize(
      maskable,
      width: size,
      height: size,
      interpolation: img.Interpolation.average,
    );
    File('web/icons/Icon-maskable-$size.png').writeAsBytesSync(img.encodePng(resized));
  }
  stdout.writeln('[SUCCESS] web icons written (favicon, apple-touch, maskable)');
}
