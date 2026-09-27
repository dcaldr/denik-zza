import 'package:denik_zza/csv/csv_definitions.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Modal dialog showing CSV format requirements, expected headers,
/// sample row, and actions to copy to clipboard or download template.
class CsvFormatInfoDialog extends StatelessWidget {
  const CsvFormatInfoDialog({
    super.key,
    this.onDownloadTemplate,
  });

  final VoidCallback? onDownloadTemplate;

  /// Shows the dialog.
  static Future<void> show(
    BuildContext context, {
    VoidCallback? onDownloadTemplate,
  }) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => CsvFormatInfoDialog(
        onDownloadTemplate: onDownloadTemplate,
      ),
    );
  }

  void _copyToClipboard(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(Icons.info_outline, color: theme.colorScheme.primary),
          AppSpacing.smallGap,
          const Expanded(child: Text('Formát souboru CSV')),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Základní požadavky',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              AppSpacing.smallGap,
              Text(
                '• Oddělovače sloupců: středník ( ; ) nebo čárka ( , ). Pro český Excel doporučujeme středník.\n'
                '• Kódování: UTF-8.\n'
                '• První řádek souboru musí obsahovat záhlaví se sloupci.',
                style: theme.textTheme.bodyMedium,
              ),
              AppSpacing.mediumGap,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Požadované záhlaví (12 sloupců)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('CsvFormatInfoDialog_copy_header_button'),
                    onPressed: () => _copyToClipboard(
                      context,
                      CsvColumnDefinitions.headerRow,
                      'Záhlaví zkopírováno do schránky.',
                    ),
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Kopírovat'),
                  ),
                ],
              ),
              _buildMonoBox(
                context,
                text: CsvColumnDefinitions.headerRow,
                key: const Key('CsvFormatInfoDialog_header_box'),
              ),
              AppSpacing.mediumGap,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Příklad řádku s daty',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const Key('CsvFormatInfoDialog_copy_example_button'),
                    onPressed: () => _copyToClipboard(
                      context,
                      CsvColumnDefinitions.exampleRow,
                      'Ukázkový řádek zkopírován do schránky.',
                    ),
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Kopírovat'),
                  ),
                ],
              ),
              _buildMonoBox(
                context,
                text: CsvColumnDefinitions.exampleRow,
                key: const Key('CsvFormatInfoDialog_example_box'),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        if (onDownloadTemplate != null)
          FilledButton.icon(
            key: const Key('CsvFormatInfoDialog_download_button'),
            onPressed: () {
              Navigator.of(context).pop();
              onDownloadTemplate!();
            },
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Stáhnout šablonu'),
          ),
        OutlinedButton(
          key: const Key('CsvFormatInfoDialog_close_button'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Zavřít'),
        ),
      ],
    );
  }

  Widget _buildMonoBox(
    BuildContext context, {
    required String text,
    required Key key,
  }) {
    final ThemeData theme = Theme.of(context);
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadii.containerRadius,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: SelectableText(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          fontFamily: 'monospace',
          color: theme.colorScheme.onSurface,
          fontSize: 12,
        ),
      ),
    );
  }
}
