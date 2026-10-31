import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/widgets/file_viewer_screen_widget.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';

class NewRecordPageDialogs {
  static Future<void> showPoznamkaBottomSheet({
    required BuildContext context,
    required TextEditingController poznamkaController,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.yellowBackground,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.xl),
        ),
      ),
      builder: (context) => _PoznamkaBottomSheetContent(
        poznamkaController: poznamkaController,
      ),
    );
  }

  static void showBirthdateInfo({
    required BuildContext context,
    required DateTime birthDate,
  }) {
    final formatted = DateFormat('d. MMMM yyyy', 'cs_CZ').format(birthDate);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Datum narození'),
        content: Text(
          formatted,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
        actions: [
          TextButton(
            key: const Key('NewRecordPage_birthdate_dialog_close'),
            onPressed: () => Navigator.pop(context),
            child: const Text('Zavřít'),
          ),
        ],
      ),
    );
  }

  static void showZpusobilostDocument({
    required BuildContext context,
    required String? filePath,
  }) {
    if (filePath == null || filePath.isEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Chybí dokument'),
          content: const Text(
              'Pro tohoto účastníka není k dispozici dokument způsobilosti.'),
          actions: [
            TextButton(
              key: const Key('NewRecordPage_zpusobilost_missing_close'),
              onPressed: () => Navigator.pop(context),
              child: const Text('Zavřít'),
            ),
          ],
        ),
      );
      return;
    }

    final resolvedPath = (File(filePath).existsSync())
        ? filePath
        : FileManager().resolveEventFilePath('zpusobilosti', filePath) ?? filePath;

    Navigator.push(
      context,
      NamedPageRoute(
        routeName: 'FileViewerScreen',
        builder: (context) => Scaffold(
          appBar: AppBar(
            key: const Key('FileViewerScreen_appBar'),
            title: const Text(
              'Dokument způsobilosti',
              key: Key('FileViewerScreen_title'),
            ),
          ),
          body: FileViewerScreen(
            initialFilePath: resolvedPath,
          ),
        ),
      ),
    );
  }

  static Future<bool?> confirmParticipantChange(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Změnit účastníka?'),
          content: const Text(
              'Změnou účastníka se ztratí neuložené změny v formuláři. '
              'Chcete pokračovat?'),
          actions: [
            TextButton(
              key: const Key('dialog_cancel_button'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Zrušit'),
            ),
            FilledButton(
              key: const Key('dialog_confirm_button'),
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orangeBackground,
              ),
              child: const Text('Změnit účastníka'),
            ),
          ],
        );
      },
    );
  }

  /// 3-option dialog when switching from [oldPerson] to [newPerson] with unsaved changes.
  static Future<ParticipantSwitchAction?> showParticipantSwitchOptions({
    required BuildContext context,
    required String oldPersonName,
    required String newPersonName,
  }) {
    return showDialog<ParticipantSwitchAction>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Změna účastníka: $oldPersonName ➔ $newPersonName'),
          content: const Text(
            'Ve formuláři máte rozepsané ošetření. Jak chcete pokračovat?',
          ),
          actionsOverflowDirection: VerticalDirection.up,
          actions: [
            TextButton(
              key: const Key('switch_dialog_cancel_button'),
              onPressed: () =>
                  Navigator.of(context).pop(ParticipantSwitchAction.cancel),
              child: const Text('Zrušit'),
            ),
            OutlinedButton.icon(
              key: const Key('switch_dialog_discard_button'),
              onPressed: () => Navigator.of(context)
                  .pop(ParticipantSwitchAction.discardAndStartNew),
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Zahodit změny a začít pro nového načisto'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
              ),
            ),
            FilledButton.icon(
              key: const Key('switch_dialog_transfer_button'),
              onPressed: () =>
                  Navigator.of(context).pop(ParticipantSwitchAction.transfer),
              icon: const Icon(Icons.sync_alt, size: 16),
              label: const Text('Přenést ošetření na nového účastníka (oprava překliku)'),
            ),
          ],
        );
      },
    );
  }
}

/// Actions available when switching a participant with unsaved clinical notes.
enum ParticipantSwitchAction {
  transfer,
  discardAndStartNew,
  cancel,
}

class _PoznamkaBottomSheetContent extends StatefulWidget {
  final TextEditingController poznamkaController;

  const _PoznamkaBottomSheetContent({
    required this.poznamkaController,
  });

  @override
  State<_PoznamkaBottomSheetContent> createState() =>
      _PoznamkaBottomSheetContentState();
}

class _PoznamkaBottomSheetContentState
    extends State<_PoznamkaBottomSheetContent> {
  late final TextEditingController _tempController;

  @override
  void initState() {
    super.initState();
    _tempController =
        TextEditingController(text: widget.poznamkaController.text);
  }

  @override
  void dispose() {
    _tempController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.l,
                  AppSpacing.m,
                  AppSpacing.l,
                  AppSpacing.l,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: AppSpacing.m),
                        decoration: BoxDecoration(
                          color: AppColors.yellowBorder,
                          borderRadius: BorderRadius.circular(AppRadii.small),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Icon(Icons.sticky_note_2,
                            size: 20, color: AppColors.yellowText),
                        const SizedBox(width: AppSpacing.s),
                        Text(
                          'Poznámka',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.yellowTextDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Interní poznámka - netiskne se na výstup',
                      style: TextStyle(
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                        color: AppColors.yellowText,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextField(
                      key: const Key('NewRecordPage_poznamka_bottomsheet_input'),
                      controller: _tempController,
                      autofocus: true,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Alergie, léky, interní poznámky...',
                        hintStyle: TextStyle(
                          color: AppColors.yellowText,
                          fontStyle: FontStyle.italic,
                        ),
                        filled: true,
                        fillColor: AppColors.lightColorScheme.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadii.large),
                          borderSide: BorderSide(color: AppColors.yellowBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadii.large),
                          borderSide:
                              BorderSide(color: AppColors.yellowText, width: 2),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Zrušit',
                            style: TextStyle(color: AppColors.yellowText),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s),
                        FilledButton(
                          key: const Key(
                              'NewRecordPage_poznamka_bottomsheet_save'),
                          onPressed: () {
                            widget.poznamkaController.text =
                                _tempController.text;
                            Navigator.pop(context);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.yellowText,
                          ),
                          child: const Text('Uložit'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
