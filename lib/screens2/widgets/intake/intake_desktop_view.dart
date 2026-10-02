import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/screens2/widgets/zza_scrollable.dart';

/// Desktop / Tablet side-by-side layout for the Intake screen.
///
/// Left column: Participant registration form (flex: 3, ~60%).
/// Right column: Medical confirmation document viewer (flex: 2, ~40%).
///
/// Responsive scroll behavior:
/// - Screens with vertical height < 800px (or narrow 1-column forms) wrap the form
///   in a [SingleChildScrollView] with [ZzaScrollable] to prevent overflow.
/// - Tall screens (≥ 800px) use a fixed layout where restrictions expand internally.
class IntakeDesktopView extends StatelessWidget {
  final Widget personRow;
  final Widget formWidget;
  final Widget fileViewerWidget;
  final BoxConstraints constraints;
  final ScrollController formScrollController;

  const IntakeDesktopView({
    super.key,
    required this.personRow,
    required this.formWidget,
    required this.fileViewerWidget,
    required this.constraints,
    required this.formScrollController,
  });

  @override
  Widget build(BuildContext context) {
    final double formWidth = constraints.maxWidth * 0.6;
    final bool useScrollableLayout =
        AppBreakpoints.isCompactHeight(MediaQuery.sizeOf(context).height) ||
        AppBreakpoints.getColumnCount(formWidth) == 1;

    final Widget leftColumnContent = useScrollableLayout
        ? ZzaScrollable(
            controller: formScrollController,
            child: SingleChildScrollView(
              controller: formScrollController,
              child: Padding(
                padding: const EdgeInsets.only(
                  right: AppSpacing.s,
                  bottom: AppSpacing.s,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    personRow,
                    formWidget,
                  ],
                ),
              ),
            ),
          )
        : Column(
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
