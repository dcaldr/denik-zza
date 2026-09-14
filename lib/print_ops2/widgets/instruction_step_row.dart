import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

/// A single instruction step row (bullet point icon + text).
///
/// Used in [AppendInstructionDialog] and [FirstPrint] wizard.
class InstructionStepRow extends StatelessWidget {
  final String text;
  final bool isStrong;
  final String? tooltip;

  const InstructionStepRow({
    super.key,
    required this.text,
    this.isStrong = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Icon(
              Icons.circle,
              size: AppSpacing.s,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    text,
                    style: isStrong
                        ? const TextStyle(fontWeight: FontWeight.bold)
                        : null,
                  ),
                ),
                if (tooltip != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Tooltip(
                    message: tooltip!,
                    preferBelow: false,
                    child: Icon(
                      Icons.help_outline,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
