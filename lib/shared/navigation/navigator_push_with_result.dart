import 'package:flutter/material.dart';
import 'named_page_route.dart';

/// Extension for cleaner return-value navigation using [NamedPageRoute].
///
/// Replaces verbose patterns like:
/// ```dart
/// final result = await Navigator.of(context).push<bool>(MaterialPageRoute(...));
/// ```
///
/// With concise:
/// ```dart
/// final result = await context.pushNamed<bool>(
///   'ParticipantEditScreen',
///   ParticipantEditPage(...),
/// );
/// ```
///
/// **Usage**:
/// For screens that return values (e.g., form dialogs, editors):
/// ```dart
/// // In action method:
/// final edited = await context.pushNamed<bool>(
///   'ParticipantEditorScreen',
///   ParticipantEditorScreen(participantId: id),
/// );
/// if (edited == true) {
///   // Refresh participant data
/// }
/// ```
///
/// **Benefits**:
/// - DRY: Eliminates duplicate `Navigator.of(context).push` boilerplate
/// - Consistent: All navigations use [NamedPageRoute] for route tracking
/// - Type-safe: Generic `<T>` ensures result type consistency
extension NavigatorPushWithResult on BuildContext {
  /// Push a named route and await its result.
  ///
  /// Returns `null` if the route is dismissed without a value,
  /// or the value returned via `Navigator.pop(context, value)`.
  ///
  /// Example:
  /// ```dart
  /// final result = await context.pushNamed<CsvFinalizeResult?>(
  ///   'CsvReviewScreen',
  ///   CsvReviewTableScreen(records: records),
  /// );
  /// ```
  Future<T?> pushNamed<T>(String routeName, Widget destination) {
    return Navigator.push<T?>(
      this,
      NamedPageRoute(
        routeName: routeName,
        builder: (_) => destination,
      ),
    );
  }

  /// Push a named replacement route and await its result.
  ///
  /// Replaces the current route instead of stacking on top of it.
  /// Useful for workflows like: Form → Confirmation → List
  ///
  /// Example:
  /// ```dart
  /// final result = await context.pushReplacementNamed<EventData?>(
  ///   'EventListScreen',
  ///   EventList(),
  /// );
  /// ```
  Future<T?> pushReplacementNamed<T>(String routeName, Widget destination) {
    return Navigator.pushReplacement<T?, T?>(
      this,
      NamedPageRoute(
        routeName: routeName,
        builder: (_) => destination,
      ),
    );
  }
}
