import 'package:flutter/material.dart';

/// Simple helper that wraps [MaterialPageRoute] and ensures a route name
/// is set on [RouteSettings]. Use this for integration-test-friendly
/// navigation so observers can record meaningful route names.
class NamedPageRoute<T> extends MaterialPageRoute<T> {
  NamedPageRoute({
    required String routeName,
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) : super(
          builder: builder,
          settings: settings ?? RouteSettings(name: routeName),
        );
}
