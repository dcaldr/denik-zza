import 'package:flutter/widgets.dart';

/// Simple test-only route observer that records route names and timestamps.
/// Place under `integration_test/` — not included in production builds.
class TestRouteObserver extends NavigatorObserver {
  final List<String> _history = [];

  void clearHistory() => _history.clear();

  List<String> getHistory({int? limit}) {
    if (limit == null || limit >= _history.length) return List.from(_history);
    return _history.sublist(_history.length - limit);
  }

  String? get topRoute => _history.isNotEmpty ? _history.last : null;

  void _record(Route<dynamic>? route) {
    if (route == null) return;
    final name = route.settings.name ?? route.runtimeType.toString();
    _history.add(name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _record(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _record(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    // On pop, the previousRoute becomes the top
    _record(previousRoute);
  }
}
