import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:flutter/material.dart';

/// Instruction header for the CSV import screen including template download trigger.
class CsvImportInstructionsHeader extends StatelessWidget {
  const CsvImportInstructionsHeader({
    super.key,
    required this.onDownloadTemplate,
  });

  final VoidCallback onDownloadTemplate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'Vyberte soubor CSV pro import účastníků.',
          key: const Key('CsvImportScreen_instruction_label'),
          style: theme.textTheme.titleMedium,
        ),
        AppSpacing.smallGap,
        Text(
          'Nahrajte soubor CSV se seznamem účastníků. '
          'Pokud ještě nemáte soubor připravený, můžete si stáhnout vzorovou šablonu.',
          style: theme.textTheme.bodyMedium,
        ),
        AppSpacing.smallGap,
        OutlinedButton.icon(
          key: const Key('CsvImportScreen_download_template_button'),
          onPressed: onDownloadTemplate,
          icon: const Icon(Icons.download, size: 18),
          label: const Text('Stáhnout šablonu CSV'),
        ),
      ],
    );
  }
}

/// Card showing the currently selected CSV file or an empty prompt.
/// Tapping it triggers the file picker if not already picking.
class CsvFileSelectionCard extends StatelessWidget {
  const CsvFileSelectionCard({
    super.key,
    required this.hasSelection,
    required this.selectedFileName,
    required this.isPicking,
    required this.onTap,
  });

  final bool hasSelection;
  final String? selectedFileName;
  final bool isPicking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color borderColor = hasSelection
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant;
    final Color textColor = hasSelection
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onSurfaceVariant;

    return InkWell(
      key: const Key('CsvImportScreen_file_box'),
      onTap: isPicking ? null : onTap,
      borderRadius: AppRadii.containerRadius,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          borderRadius: AppRadii.containerRadius,
          border: Border.all(color: borderColor),
        ),
        child: hasSelection
            ? Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Vybraný soubor: ',
                    key: const Key('CsvImportScreen_file_label_prefix'),
                    style: theme.textTheme.bodyLarge?.copyWith(color: textColor),
                  ),
                  SelectableText(
                    selectedFileName ?? '(bez názvu)',
                    key: const Key('CsvImportScreen_file_name'),
                    style: theme.textTheme.bodyLarge?.copyWith(color: textColor),
                  ),
                ],
              )
            : Text(
                'Zatím nebyl vybrán žádný soubor.',
                key: const Key('CsvImportScreen_file_label_empty'),
                style: theme.textTheme.bodyLarge?.copyWith(color: textColor),
              ),
      ),
    );
  }
}

/// Action button row on the CSV import screen offering file pick and continue actions.
class CsvImportActionRow extends StatelessWidget {
  const CsvImportActionRow({
    super.key,
    required this.isPicking,
    required this.canContinue,
    required this.onPickPressed,
    required this.onContinuePressed,
  });

  final bool isPicking;
  final bool canContinue;
  final VoidCallback onPickPressed;
  final VoidCallback onContinuePressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        OutlinedButton(
          key: const Key('CsvImportScreen_pick_button'),
          onPressed: isPicking ? null : onPickPressed,
          child: isPicking
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Vybrat soubor'),
        ),
        AppSpacing.buttonGap,
        FilledButton(
          key: const Key('CsvImportScreen_continue_button'),
          onPressed: canContinue ? onContinuePressed : null,
          child: const Text('Pokračovat'),
        ),
      ],
    );
  }
}
