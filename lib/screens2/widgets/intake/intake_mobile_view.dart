import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'intake_file_status_bar.dart';
import 'intake_page_indicator.dart';

/// Wraps a child so [PageView] keeps it alive when scrolled off-screen.
/// Without this, the form page gets disposed on navigation → field data lost.
class _KeepAlivePage extends StatefulWidget {
  final Widget child;
  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Enables mouse and trackpad dragging for PageView on desktop or simulator.
class MouseDragScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    ...super.dragDevices,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };
}

/// Mobile layout for the Intake screen.
///
/// Uses a horizontal [PageView] to give both the participant registration form
/// and the medical file viewer 100% of the screen height, eliminating pinch-zoom
/// and scroll conflicts.
class IntakeMobileView extends StatelessWidget {
  final PageController pageController;
  final Widget personRow;
  final Widget formWidget;
  final Widget fileViewerWidget;
  final bool hasUploadedFile;

  const IntakeMobileView({
    super.key,
    required this.pageController,
    required this.personRow,
    required this.formWidget,
    required this.fileViewerWidget,
    required this.hasUploadedFile,
  });

  void _goToPreviousPage() {
    pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _goToNextPage() {
    pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IntakeFileStatusBar(hasUploadedFile: hasUploadedFile),
        Expanded(
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(
                  child: ScrollConfiguration(
                    behavior: MouseDragScrollBehavior(),
                    child: PageView(
                      controller: pageController,
                      scrollDirection: Axis.horizontal,
                      children: [
                        // Page 1: Form (vertically scrollable) — keep alive so
                        // field data survives navigation to the document page.
                        _KeepAlivePage(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.s,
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
                        // Page 2: File Viewer (full height)
                        _KeepAlivePage(
                          child: Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.s,
                                  ),
                                  child: fileViewerWidget,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.s,
                                ),
                                child: Text(
                                  'Přejeďte zpět pro uložení',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.greyText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IntakeArrowNavButton(
                        key: const Key('Intake_prev_page'),
                        icon: Icons.chevron_left,
                        onPressed: _goToPreviousPage,
                        tooltip: 'Předchozí stránka',
                      ),
                      IntakePageIndicator(pageController: pageController),
                      IntakeArrowNavButton(
                        key: const Key('Intake_next_page'),
                        icon: Icons.chevron_right,
                        onPressed: _goToNextPage,
                        tooltip: 'Další stránka',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
