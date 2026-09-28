import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'theme/zza_theme.dart';
import 'tokens/app_breakpoints.dart';
import '../shared/navigation/app_route_observer.dart';

/// Centralized configuration for the Zza App.
///
/// This class holds configuration that is SHARED between:
/// 1. The real app (`main.dart`)
/// 2. Widget tests (`BaseTestWidget`)
/// 3. Integration tests
///
/// It does NOT contain backend initialization (DB, Files) to keep tests modular.
class ZzaAppConfig {
  ZzaAppConfig._();

  static const String appTitle = 'Deník ZZA';

  /// Default theme (desktop compact)
  static ThemeData get theme => ZzaTheme.desktopTheme;

  /// Touch-friendly theme (mobile/narrow screens)
  static ThemeData get touchTheme => ZzaTheme.touchTheme;

  static const List<Locale> supportedLocales = [
    Locale('cs', 'CZ'),
  ];

  static const List<LocalizationsDelegate<dynamic>> delegates = [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  /// MaterialApp builder for responsive theme switching.
  ///
  /// Use in MaterialApp:
  /// ```dart
  /// MaterialApp(
  ///   theme: ZzaAppConfig.theme,
  ///   builder: ZzaAppConfig.responsiveBuilder,
  ///   ...
  /// )
  /// ```
  static Widget Function(BuildContext, Widget?) get responsiveBuilder {
    return (context, child) {
      if (AppBreakpoints.useTouchMode(context)) {
        return Theme(
          data: touchTheme,
          child: child!,
        );
      }
      return child!;
    };
  }

  static bool _dateFormattingInitialized = false;

  /// Initialize low-level formatting libraries (intl).
  /// Safe to call multiple times (idempotent).
  /// Call this in `main()` and `setUpAll()`.
  static Future<void> initialize() async {
    if (_dateFormattingInitialized) return;
    await initializeDateFormatting('cs_CZ', null);
    _dateFormattingInitialized = true;
  }

  /// Optional test-provided navigator observer. Integration tests can set this
  /// to inject a `TestRouteObserver` before the app starts. When set,
  /// `navigatorObservers` will return this observer instead of the default
  /// `appRouteObserver`.
  static NavigatorObserver? testNavigatorObserver;

  /// Returns the navigator observers to use for the app.
  /// In production/normal runs, returns `[appRouteObserver]`.
  /// In integration tests, returns both the production route observer and the
  /// injected test observer so route-aware widgets still receive callbacks.
  static List<NavigatorObserver> get navigatorObservers {
    if (testNavigatorObserver != null) {
      return [appRouteObserver, testNavigatorObserver!];
    }
    return [appRouteObserver];
  }

  // Zpusobilost upload size limit (bytes). Centralized here to avoid magic numbers.
  // Default: 5 MB. Tests can override via `testMaxUploadBytesForTests`.
  static const int _defaultZpusobilostMaxUploadBytes = 5 * 1024 * 1024;
  static int? _testZpusobilostMaxUploadBytes;

  /// Max upload size for zpusobilost files (in bytes).
  /// Use `testMaxUploadBytesForTests` in tests to override.
  static int get zpusobilostMaxUploadBytes =>
      _testZpusobilostMaxUploadBytes ?? _defaultZpusobilostMaxUploadBytes;

  /// Overrides the `zpusobilostMaxUploadBytes` for tests. Set to `null` to
  /// restore the production default.
  static set testMaxUploadBytesForTests(int? value) {
    _testZpusobilostMaxUploadBytes = value;
  }
}
