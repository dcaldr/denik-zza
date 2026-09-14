import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/services/pdf_page_slicer.dart';

/// Input field for selecting specific pages or page ranges in Full Print mode.
class PageSelectionInput extends StatefulWidget {
  final PrintCenterController controller;
  final int totalPages;

  const PageSelectionInput({
    super.key,
    required this.controller,
    required this.totalPages,
  });

  @override
  State<PageSelectionInput> createState() => _PageSelectionInputState();
}

class _PageSelectionInputState extends State<PageSelectionInput> {
  late final TextEditingController _textCtrl;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    try {
      final indices = PdfPageSlicer.parsePageSelection(
        value,
        totalPages: widget.totalPages,
      );
      widget.controller.setCustomPageIndices(indices);
      if (_errorText != null) {
        setState(() => _errorText = null);
      }
    } on FormatException catch (e) {
      setState(() => _errorText = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('PersonMode_pageRangeInput'),
          controller: _textCtrl,
          onChanged: _onChanged,
          decoration: InputDecoration(
            labelText: 'Rozsah stránek (volitelné)',
            hintText: 'např. 1-2, 4 (prázdné = vše)',
            isDense: true,
            border: const OutlineInputBorder(),
            errorText: _errorText != null ? '' : null,
            errorStyle: const TextStyle(height: 0),
          ),
        ),
        if (_errorText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            _errorText!,
            key: const Key('PersonMode_pageRangeError'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}
