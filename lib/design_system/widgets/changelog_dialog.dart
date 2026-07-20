import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:collection/collection.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

/// Shows the changelog dialog with relevant versions from CHANGELOG.md.
///
/// If [lastVersion] is not null, only versions newer than it are shown
/// (i.e., versions that the user hasn't seen yet).
/// If [lastVersion] is null (first run ever), the entire changelog is shown.
///
/// Returns when the user dismisses the dialog.
Future<void> showChangelogDialog({
  required BuildContext context,
  required String changelogMarkdown,
  String? lastVersion,
}) {
  final filteredMarkdown = _filterChangelog(changelogMarkdown, lastVersion);
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    routeSettings: const RouteSettings(name: 'ChangelogDialog'),
    builder: (c) => _ChangelogDialog(
      key: const Key('ChangelogDialog'),
      changelogMarkdown: filteredMarkdown,
    ),
  );
}

/// Filters [rawChangelog] to keep only versions newer than [lastVersion].
///
/// If [lastVersion] is null, the whole changelog is returned.
/// The filtering is based on the version ordering (not date).
String _filterChangelog(String rawChangelog, String? lastVersion) {
  if (lastVersion == null || lastVersion.isEmpty) return rawChangelog;

  // Split into version sections by h2 headings (## vX.Y.Z or ## X.Y.Z)
  final parts = rawChangelog.split(RegExp(r'(?=## )'));
  if (parts.isEmpty) return rawChangelog;

  // parts[0] is the heading/first line before the first ## — keep it
  final header = parts[0];
  final versionSections = parts.length > 1 ? parts.sublist(1) : [];

  // Determine whether to show each section based on version ordering
  List<String> newSections = [];
  for (final section in versionSections) {
    final versionString = _extractVersion(section);
    if (versionString == null || _isNewer(versionString, lastVersion)) {
      newSections.add(section);
    }
  }

  if (newSections.isEmpty) {
    // No new versions to show; return full changelog as fallback
    return rawChangelog;
  }
  return header + newSections.join();
}

String? _extractVersion(String section) {
  // Matches vX.Y.Z or X.Y.Z-pre or X.Y.Z+1 at start
  final match = RegExp(r'v?(\d+\.\d+\.\d+(?:[-+]\w+)?)').firstMatch(section);
  if (match == null) return null;
  return match.group(1);
}

/// Returns true if [newVersion] is strictly newer than [oldVersion].
bool _isNewer(String newVersion, String oldVersion) {
  final newParts = newVersion.split(RegExp(r'[.+]'));
  final oldParts = oldVersion.split(RegExp(r'[.+]'));
  final maxLen = newParts.length > oldParts.length ? newParts.length : oldParts.length;
  for (int i = 0; i < maxLen; i++) {
    final a = i < newParts.length ? int.tryParse(newParts[i]) ?? 0 : 0;
    final b = i < oldParts.length ? int.tryParse(oldParts[i]) ?? 0 : 0;
    if (a > b) return true;
    if (a < b) return false;
  }
  return false;
}

class _ChangelogDialog extends StatelessWidget {
  final String changelogMarkdown;

  const _ChangelogDialog({required this.changelogMarkdown, super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.s,
      ),
      title: const Text('Co je nového'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: MarkdownBody(
            data: changelogMarkdown,
            styleSheet: MarkdownStyleSheet(
              h2: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.blueDark,
                height: 2.0,
              ),
              h3: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.greyText,
                height: 1.8,
              ),
              listBullet: TextStyle(
                color: AppColors.primary,
              ),
              p: TextStyle(
                fontSize: 14,
                color: AppColors.greyText,
              ),
            ),
          ),
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('ChangelogDialog_continue'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Pokračovat'),
        ),
      ],
    );
  }
}
