import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/design_system/widgets/changelog_dialog.dart';
import 'package:denik_zza/utils/app_logger.dart';

import 'package:denik_zza/database/database_wrapper.dart';

/// Coordinates checking and presenting the changelog dialog when app version changes.
class ChangelogCoordinator {
  final DatabaseInterface _database;
  final Future<String> Function() _versionProvider;
  final Future<String> Function(String assetKey) _assetLoader;

  ChangelogCoordinator({
    DatabaseInterface? database,
    Future<String> Function()? versionProvider,
    Future<String> Function(String assetKey)? assetLoader,
  })  : _database = database ?? DatabaseWrapper.getDatabase(),
        _versionProvider = versionProvider ?? _defaultVersionProvider,
        _assetLoader = assetLoader ?? rootBundle.loadString;

  static Future<String> _defaultVersionProvider() async {
    final packageInfo = await PackageInfo.fromPlatform();
    return packageInfo.version;
  }

  /// Checks if changelog should be shown and displays the dialog if needed.
  Future<void> checkAndShowChangelog(BuildContext context) async {
    try {
      if (await _database.getSkipChangelog()) return;
      final currentVersion = await _versionProvider();
      final lastVersion = await _database.getLastVersion();

      if (!context.mounted) return;

      if (lastVersion == null) {
        // First run on fresh install: record baseline version silently
        await _database.recordVersionRun(currentVersion);
        return;
      }

      if (lastVersion != currentVersion) {
        await _database.recordVersionRun(currentVersion);
        final changelogContent = await _assetLoader('CHANGELOG.md');
        if (!context.mounted) return;
        await showChangelogDialog(
          context: context,
          changelogMarkdown: changelogContent,
          lastVersion: lastVersion,
        );
      }
    } catch (e, st) {
      AppLogger.l.e('[ChangelogCoordinator] Changelog check failed', error: e, stackTrace: st);
    }
  }
}
