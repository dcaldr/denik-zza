import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('windows/runner/resources/app_icon.ico contains standard multi-resolution layers', () {
    final iconFile = File('windows/runner/resources/app_icon.ico');
    expect(iconFile.existsSync(), isTrue, reason: 'app_icon.ico must exist');

    final bytes = iconFile.readAsBytesSync();
    expect(bytes.length, greaterThan(1000), reason: 'app_icon.ico must not be empty or single tiny frame');

    final decoder = img.IcoDecoder();
    final info = decoder.startDecode(bytes);
    expect(info, isNotNull);

    // In package:image, numFrames() is a method returning total frames
    final frameCount = decoder.numFrames();
    expect(frameCount, equals(7), reason: 'Must contain 7 layers: 16, 24, 32, 48, 64, 128, 256');

    final expectedSizes = [16, 24, 32, 48, 64, 128, 256];
    final actualSizes = <int>[];

    for (var i = 0; i < frameCount; i++) {
      final frame = decoder.decodeFrame(i);
      if (frame != null) {
        actualSizes.add(frame.width);
      }
    }

    expect(actualSizes..sort(), equals(expectedSizes));
  });
}
