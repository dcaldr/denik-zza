import 'dart:io';
import 'package:image/image.dart' as img;

/// Writes the web icon set from the per-size renders: favicon.png (32),
/// favicon.ico (16/32/48), favicon.svg and apple-touch-icon.png (180).
/// Must run after flutter_launcher_icons, which overwrites favicon.png at 16 px.
void main() {
  const sizesDir = 'assets/icon_creation/export/sizes';
  const svgPath = 'assets/icon_creation/export/icon_full.svg';

  img.Image size(int px) {
    final bytes = File('$sizesDir/icon_full_$px.png').readAsBytesSync();
    final image = img.decodePng(bytes);
    if (image == null) {
      stderr.writeln('[ERROR] Could not decode $sizesDir/icon_full_$px.png');
      exit(1);
    }
    return image;
  }

  File('web/favicon.png').writeAsBytesSync(img.encodePng(size(32)));
  File('web/favicon.ico').writeAsBytesSync(
    img.IcoEncoder().encodeImages([size(16), size(32), size(48)]),
  );
  File('web/favicon.svg').writeAsBytesSync(File(svgPath).readAsBytesSync());
  File('web/apple-touch-icon.png').writeAsBytesSync(img.encodePng(size(180)));
  stdout.writeln('[SUCCESS] web icons written (favicon.png/ico/svg, apple-touch-icon.png)');
}
