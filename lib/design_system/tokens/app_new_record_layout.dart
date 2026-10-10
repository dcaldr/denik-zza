import 'package:flutter/animation.dart';

class NewRecordLayoutConfig {
  static const double spacingCompact = 12.0;
  static const double spacingRegular = 24.0;

  static const bool enableLayoutDiagnostics = false;

  /// Viewport alignment when auto-centering an expanded history item (0.5 = exact center).
  static const double historyCenterAlignment = 0.5;

  /// Duration for smooth scroll centering animation when expanding a record.
  static const Duration historyExpandDuration = Duration(milliseconds: 250);

  /// Curve for smooth scroll centering animation.
  static const Curve historyExpandCurve = Curves.easeInOutCubic;
}
