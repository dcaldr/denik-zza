import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

/// Desktop / Tablet side-by-side layout for the Intake screen.
///
/// Left column: Participant search row pinned above [formWidget], which uses
/// [AdaptiveFitOrScroll] internally to fit without scrolling or smoothly scroll
/// on tight heights / high text scales.
/// Right column: Medical confirmation document viewer (flex: 2, ~40%).
class IntakeDesktopView extends StatelessWidget {
  final Widget personRow;
  final Widget formWidget;
  final Widget fileViewerWidget;
  final BoxConstraints constraints;

  const IntakeDesktopView({
    super.key,
    required this.personRow,
    required this.formWidget,
    required this.fileViewerWidget,
    required this.constraints,
  });

  @override
  Widget build(BuildContext context) {
    final Widget leftColumnContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        personRow,
        Expanded(child: formWidget),
      ],
    );

    return Align(
      alignment: Alignment.topCenter,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: leftColumnContent,
          ),
          const SizedBox(width: AppSpacing.xxl),
          Expanded(
            flex: 2,
            child: fileViewerWidget,
          ),
        ],
      ),
    );
  }
}
