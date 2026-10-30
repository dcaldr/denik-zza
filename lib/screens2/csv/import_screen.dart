import 'dart:async';

import 'package:denik_zza/csv/csv_definitions.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/screens2/csv/table_overview_screen.dart';
import 'package:denik_zza/screens2/csv/widgets/csv_format_info_dialog.dart';
import 'package:denik_zza/screens2/csv/widgets/csv_import_components.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/services/csv_import_service.dart';
import 'package:denik_zza/services/models/csv_import_payload.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

/// Entry screen for the CSV review flow allowing the operator to pick a file
/// and launch the table overview review experience.
class CsvImportScreen extends StatefulWidget {
  const CsvImportScreen({super.key});

  /// Opens the import flow and returns the finalize result, if any, when the
  /// flow finishes.
  static Future<CsvFinalizeResult?> open(BuildContext context) {
    return Navigator.of(context).push<CsvFinalizeResult?>(
      MaterialPageRoute<CsvFinalizeResult?>(
        builder: (BuildContext context) => const CsvImportScreen(),
      ),
    );
  }

  @override
  State<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends State<CsvImportScreen> {
  final Logger _logger = AppLogger.l;

  CsvImportPayload? _selectedPayload;
  String? _selectedFileName;
  String? _errorMessage;
  bool _isPicking = false;
  bool _isNavigating = false;

  bool get _canContinue => _selectedPayload != null && !_isNavigating;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import CSV'),
        actions: <Widget>[
          IconButton(
            key: const Key('CsvImportScreen_info_button'),
            icon: const Icon(Icons.info_outline),
            tooltip: 'Informace o formátu CSV',
            onPressed: _handleInfoPressed,
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: AppSpacing.screenPaddingGenerous,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CsvImportInstructionsHeader(
                  onDownloadTemplate: _handleDownloadTemplate,
                ),
                AppSpacing.largeGap,
                CsvFileSelectionCard(
                  hasSelection: _selectedPayload != null,
                  selectedFileName: _selectedFileName,
                  isPicking: _isPicking,
                  onTap: _handlePickPressed,
                ),
                if (_errorMessage != null) ...<Widget>[
                  AppSpacing.smallGap,
                  Text(
                    _errorMessage!,
                    key: const Key('CsvImportScreen_error_label'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                AppSpacing.largeGap,
                CsvImportActionRow(
                  isPicking: _isPicking,
                  canContinue: _canContinue,
                  onPickPressed: _handlePickPressed,
                  onContinuePressed: _handleContinuePressed,
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _handleInfoPressed() {
    CsvFormatInfoDialog.show(
      context,
      onDownloadTemplate: _handleDownloadTemplate,
    );
  }

  Future<void> _handleDownloadTemplate() async {
    try {
      final String? path = await SystemInterface.instance.saveFile(
        dialogTitle: 'Uložit šablonu CSV',
        fileName: 'sablona_ucastnici.csv',
        allowedExtensions: const <String>['csv'],
        bytes: CsvColumnDefinitions.templateCsvBytes,
      );
      if (path == null) return;
      _showSnackBar('Šablona byla uložena.');
    } catch (error, stackTrace) {
      _logger.e(
        '$csvImportFlowLogTag: Failed to save CSV template.',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        _showSnackBar('Šablonu se nepodařilo uložit. Zkuste to prosím znovu.');
      }
    }
  }

  Future<void> _handlePickPressed() async {
    if (_isPicking) return;
    setState(() {
      _isPicking = true;
      _errorMessage = null;
    });

    try {
      final PlatformFile? file = await SystemInterface.instance.pickSingleFile(
        type: FileType.custom,
        allowedExtensions: const <String>['csv'],
      );
      if (!mounted) return;
      if (file == null) {
        setState(() => _isPicking = false);
        return;
      }

      if (!CsvImportPayload.hasCsvExtension(file)) {
        setState(() {
          _selectedPayload = null;
          _selectedFileName = file.name;
          _errorMessage = 'Vybraný soubor musí mít příponu CSV.';
          _isPicking = false;
        });
        return;
      }

      CsvImportPayload? payload;
      try {
        payload = await CsvImportPayload.fromPlatformFile(file);
      } catch (error, stackTrace) {
        _logger.e(
          '$csvImportFlowLogTag: Failed to prepare CSV payload.',
          error: error,
          stackTrace: stackTrace,
        );
        if (mounted) {
          _showSnackBar('Soubor se nepodařilo připravit. Zkuste to prosím znovu.');
        }
      }
      if (!mounted) return;

      setState(() {
        _selectedPayload = payload;
        _selectedFileName =
            file.name.trim().isEmpty ? 'import.csv' : file.name.trim();
        _errorMessage =
            payload == null ? 'Soubor se nepodařilo připravit.' : null;
        _isPicking = false;
      });
    } catch (error, stackTrace) {
      _logger.e(
        '$csvImportFlowLogTag: Failed to pick CSV file.',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _selectedPayload = null;
        _errorMessage = 'Soubor se nepodařilo načíst.';
        _isPicking = false;
      });
      _showSnackBar('Soubor se nepodařilo načíst. Zkuste to prosím znovu.');
    }
  }

  Future<void> _handleContinuePressed() async {
    final CsvImportPayload? payload = _selectedPayload;
    if (payload == null || _isNavigating) return;

    setState(() => _isNavigating = true);
    _logger.i('$csvImportFlowLogTag: Navigating to table overview for ${payload.displayName}.');

    final CsvFinalizeResult? result =
        await Navigator.of(context).push<CsvFinalizeResult?>(
      MaterialPageRoute<CsvFinalizeResult?>(
        builder: (BuildContext context) => CsvReviewTableOverviewScreen(
          payload: payload,
        ),
      ),
    );

    if (!mounted) return;
    setState(() => _isNavigating = false);

    if (result != null && mounted) {
      _logger.i(
        '$csvImportFlowLogTag: Flow returned from review with finalize result (saved=${result.savedCount}, failed=${result.failedCount}).',
      );
      Navigator.of(context).pop(result);
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
