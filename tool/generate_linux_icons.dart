import 'dart:io';

/// Writes the Linux hicolor icon theme under linux/packaging/icons/hicolor,
/// installed to share/icons by linux/CMakeLists.txt.
void main() {
  const appId = 'com.github.dcaldr.denik_zza';
  const sizesDir = 'assets/icon_creation/export/sizes';
  const root = 'linux/packaging/icons/hicolor';

  for (final size in [16, 22, 24, 32, 48, 64, 96, 128, 256, 512]) {
    final source = File(size <= 64
        ? 'assets/icon_creation/export/sizes-small/icon_small_$size.png'
        : '$sizesDir/icon_full_$size.png');
    final dir = Directory('$root/${size}x$size/apps')..createSync(recursive: true);
    source.copySync('${dir.path}/$appId.png');
  }

  final scalable = Directory('$root/scalable/apps')..createSync(recursive: true);
  File('assets/icon_creation/export/icon_full.svg').copySync('${scalable.path}/$appId.svg');
  stdout.writeln('[SUCCESS] Linux hicolor icons written to $root');
}
