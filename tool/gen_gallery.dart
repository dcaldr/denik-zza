import 'dart:io';
import '../integration_test/infrastructure/helpers/screen_tracker.dart';

void main() async {
  await ScreenTracker.instance.generateHtmlGallery();
  stdout.writeln('Gallery generated successfully.');
}
