import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:integration_test/integration_test.dart';
import 'package:denik_zza/utils/mode_coordinator.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/drift_database_connector.dart';
// import 'package:flutter/foundation.dart';

/// Lightweight diagnostics capture used by tests when a failure occurs.
/// Captures:
/// - IntegrationTest screenshot (using binding.takeScreenshot)
/// - widget tree dump (debugDumpApp captured into a text file)
/// - mode summary + DB cache currentActionID
/// Artifacts are placed into ModeCoordinator.currentTestDirectory/diagnostics.

Future<void> captureFailureArtifacts(
  String label,
  WidgetTester tester, {
  Map<String, Object?> extraData = const {},
}) async {
  final maybeBinding = WidgetsBinding.instance;
  final IntegrationTestWidgetsFlutterBinding? integrationBinding =
      maybeBinding is IntegrationTestWidgetsFlutterBinding
          ? maybeBinding as IntegrationTestWidgetsFlutterBinding
          : null;
  final dir = ModeCoordinator.currentTestDirectory;
  final baseDir = dir?.path ?? Directory.current.path;
  final outDir = Directory('$baseDir/diagnostics');
  if (!await outDir.exists()) {
    await outDir.create(recursive: true);
  }

  final ts = DateTime.now().toIso8601String().replaceAll(':', '-');
  final safeLabel = label.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
  final nameBase = 'failure_${safeLabel}_$ts';

  // 1) Screenshot (integration binding)
  try {
    if (integrationBinding != null) {
      await integrationBinding.takeScreenshot(nameBase);
      AppLogger.l.i('[Diagnostics] Screenshot taken: $nameBase');
    } else {
      AppLogger.l.i('[Diagnostics] Integration binding not available; skipping screenshot');
    }
  } catch (e, _) {
    AppLogger.l.w('[Diagnostics] takeScreenshot failed: $e');
  }

  // 2) Widget tree dump
  try {
    final widgetTree = _captureWidgetTree();
    final widgetFile = File('${outDir.path}/${nameBase}_widget_tree.txt');
    await widgetFile.writeAsString(widgetTree);
    AppLogger.l.i('[Diagnostics] Widget tree saved: ${widgetFile.path}');
  } catch (e, _) {
    AppLogger.l.w('[Diagnostics] Widget tree capture failed: $e');
  }

  // 3) Mode summary & DB cache
  try {
    final modeSummary = ModeCoordinator.getModeSummary();
    final dbInfo = await _captureDbInfo();
    final summary = {
      'timestamp': DateTime.now().toIso8601String(),
      'label': label,
      'modeSummary': modeSummary,
      'dbInfo': dbInfo,
      if (extraData.isNotEmpty) 'extraData': extraData,
    };
    final jsonFile = File('${outDir.path}/${nameBase}_summary.json');
    await jsonFile.writeAsString(JsonEncoder.withIndent('  ').convert(summary));
    AppLogger.l.i('[Diagnostics] Summary saved: ${jsonFile.path}');
  } catch (e, _) {
    AppLogger.l.w('[Diagnostics] Summary capture failed: $e');
  }
}

String _captureWidgetTree() {
  final buffer = StringBuffer();
  final oldPrinter = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message != null) buffer.writeln(message);
  };
  try {
    debugDumpApp();
  } finally {
    debugPrint = oldPrinter;
  }
  return buffer.toString();
}

Future<Map<String, dynamic>> _captureDbInfo() async {
  try {
    final dbWrapper = DatabaseWrapper.getDatabase();
    if (dbWrapper is DriftDatabaseConnector) {
      final appDb = dbWrapper.appDatabase;
      final currentAction = await appDb.getCurrentActionID();
      final pinned = await appDb.getPinnedActionID();
      final participants = <dynamic>[];
      if (currentAction != null) {
        final list = await appDb.getParticipantsByAction(currentAction);
        participants.addAll(list.map((p) => {'id': p.id, 'name': '${p.firstName} ${p.lastName}'}));
      }
      return {
        'currentActionID': currentAction,
        'pinnedActionID': pinned,
        'participantsCountForCurrentAction': participants.length,
        'participantsSample': participants.take(10).toList(),
      };
    }
    return {'note': 'Database wrapper is not a DriftDatabaseConnector'};
  } catch (e, _) {
    return {'error': e.toString()};
  }
}
