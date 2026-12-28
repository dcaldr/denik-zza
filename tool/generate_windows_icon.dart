import 'dart:io';
import 'package:image/image.dart' as img;

/// Writes the multi-resolution Windows .ico (16, 24, 32, 48, 64, 128, 256 px).
/// Each frame is a separate render from the master SVG, so no frame is a
/// downscale of another.
void main(List<String> args) {
  const sizesDir = 'assets/icon_creation/export/sizes';
  const standardSizes = [16, 24, 32, 48, 64, 128, 256];
  final outputPath = args.isNotEmpty ? args[0] : 'windows/runner/resources/app_icon.ico';

  final layers = <img.Image>[];
  for (final size in standardSizes) {
    final path = size <= 64
        ? 'assets/icon_creation/export/sizes-small/icon_small_$size.png'
        : '$sizesDir/icon_full_$size.png';
    final image = img.decodePng(File(path).readAsBytesSync());
    if (image == null) {
      stderr.writeln('[ERROR] Could not decode $path');
      exit(1);
    }
    layers.add(image);
  }

  final icoBytes = img.IcoEncoder().encodeImages(layers);
  final outputFile = File(outputPath);
  outputFile.parent.createSync(recursive: true);
  outputFile.writeAsBytesSync(icoBytes);

  if (!outputFile.existsSync() || outputFile.lengthSync() == 0) {
    stderr.writeln('[ERROR] Output file was not created or is empty: $outputPath');
    exit(1);
  }

  stdout.writeln('[SUCCESS] Multi-resolution Windows ICO created: $outputPath (${outputFile.lengthSync()} bytes)');
}
