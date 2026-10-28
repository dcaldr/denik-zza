import 'dart:io';
import 'package:image/image.dart' as img;

/// Generates a multi-resolution Windows .ico container containing standard mipmaps:
/// 16x16, 24x24, 32x32, 48x48, 64x64, 128x128, and 256x256 px.
///
/// Ensures crisp icon rendering across high-DPI scaling, Windows Explorer views,
/// taskbar, and Alt+Tab switcher without relying on flutter_launcher_icons' flat 48px output.
void main(List<String> args) {
  final inputPath = args.isNotEmpty
      ? args[0]
      : 'assets/icon_creation/form_bandage_icon_full_big.png';
  final outputPath = args.length > 1
      ? args[1]
      : 'windows/runner/resources/app_icon.ico';

  final inputFile = File(inputPath);
  if (!inputFile.existsSync()) {
    stderr.writeln('[ERROR] Source image does not exist: $inputPath');
    exit(1);
  }

  stdout.writeln('Reading source image: $inputPath');
  final rawBytes = inputFile.readAsBytesSync();
  final sourceImage = img.decodeImage(rawBytes);

  if (sourceImage == null) {
    stderr.writeln('[ERROR] Could not decode source image: $inputPath');
    exit(1);
  }

  stdout.writeln('Source image size: ${sourceImage.width}x${sourceImage.height}');

  const standardSizes = [16, 24, 32, 48, 64, 128, 256];
  final layers = <img.Image>[];

  for (final size in standardSizes) {
    stdout.writeln('  - Rendering layer: ${size}x$size');
    final resized = img.copyResize(
      sourceImage,
      width: size,
      height: size,
      interpolation: img.Interpolation.linear,
    );
    layers.add(resized);
  }

  stdout.writeln('Encoding multi-resolution ICO (${standardSizes.join(", ")})...');
  final encoder = img.IcoEncoder();
  final icoBytes = encoder.encodeImages(layers);

  final outputFile = File(outputPath);
  outputFile.parent.createSync(recursive: true);
  outputFile.writeAsBytesSync(icoBytes);

  if (!outputFile.existsSync() || outputFile.lengthSync() == 0) {
    stderr.writeln('[ERROR] Output file was not created or is empty: $outputPath');
    exit(1);
  }

  stdout.writeln('[SUCCESS] Multi-resolution Windows ICO created: $outputPath (${outputFile.lengthSync()} bytes)');
}
