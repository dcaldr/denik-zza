import 'package:denik_zza/utils/app_logger.dart';

class ScreenTracker {
  static final ScreenTracker instance = ScreenTracker._();
  ScreenTracker._();

  // The 9 primary screens that must be verified and screenshotted
  static const Set<String> targetScreens = {
    'EventListScreen',
    'EventEditorScreen',
    'EventDetailScreen',
    'ParticipantEditorScreen',
    'ParticipantDetailScreen',
    'FirstPrintScreen',
    'NewIntakeFormImprovedScreen',
    'NewRecordPageScreen',
    'PrintCenterScreen',
  };

  final Set<String> _visitedScreens = {};
  final Set<String> _screenshottedScreens = {};
  final Map<String, List<String>> _screenshotsByScreen = {};

  /// Records a screen visit verified by a robot contract
  void recordVisit(String screenName) {
    if (targetScreens.contains(screenName)) {
      _visitedScreens.add(screenName);
    }
  }

  /// Records a successfully written screenshot file
  void recordScreenshot(String screenName, String filename) {
    if (targetScreens.contains(screenName)) {
      _screenshottedScreens.add(screenName);
      _screenshotsByScreen.putIfAbsent(screenName, () => []).add(filename);
    }
  }

  /// Prints a consolidated checklist report to the console
  void printReport() {
    final buffer = StringBuffer();
    buffer.writeln('\n📊 ================================================');
    buffer.writeln('📋 SCREEN VISITS & SCREENSHOT COVERAGE REPORT');
    buffer.writeln('====================================================');
    
    buffer.writeln('\n🚶 Screen Visit Checklist:');
    for (final screen in targetScreens) {
      final visited = _visitedScreens.contains(screen);
      buffer.writeln('  [${visited ? "x" : " "}] $screen');
    }

    buffer.writeln('\n📸 Screenshot Capture Checklist:');
    for (final screen in targetScreens) {
      final captured = _screenshottedScreens.contains(screen);
      final files = _screenshotsByScreen[screen] ?? [];
      final fileList = files.isNotEmpty ? ' (${files.join(", ")})' : '';
      buffer.writeln('  [${captured ? "x" : " "}] $screen$fileList');
    }

    // Identify gaps
    final unvisited = targetScreens.difference(_visitedScreens);
    final unscreenshotted = targetScreens.difference(_screenshottedScreens);

    if (unvisited.isNotEmpty || unscreenshotted.isNotEmpty) {
      buffer.writeln('\n⚠️ COVERAGE GAPS DETECTED:');
      if (unvisited.isNotEmpty) {
        buffer.writeln('  • Unvisited Screens: ${unvisited.join(", ")}');
      }
      if (unscreenshotted.isNotEmpty) {
        buffer.writeln('  • Unscreenshotted Screens: ${unscreenshotted.join(", ")}');
      }
    } else {
      buffer.writeln('\n🎉 EXCELLENT! 100% Coverage Achieved (All screens visited and screenshotted).');
    }
    buffer.writeln('====================================================\n');

    AppLogger.l.i(buffer.toString());
  }

  /// Clear tracking state
  void reset() {
    _visitedScreens.clear();
    _screenshottedScreens.clear();
    _screenshotsByScreen.clear();
  }
}
