import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

/// Navigation indicators and controls for the mobile PageView layout.
class IntakePageIndicator extends StatelessWidget {
  final PageController pageController;

  const IntakePageIndicator({
    super.key,
    required this.pageController,
  });

  void _goToPage(int page) {
    pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: pageController,
      builder: (context, child) {
        final page = pageController.hasClients
            ? (pageController.page?.round() ?? 0)
            : 0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ClickableDot(
              active: page == 0,
              onTap: () => _goToPage(0),
            ),
            const SizedBox(width: AppSpacing.m),
            _ClickableDot(
              active: page == 1,
              onTap: () => _goToPage(1),
            ),
          ],
        );
      },
    );
  }
}

class _ClickableDot extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;

  const _ClickableDot({
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        child: Container(
          width: active ? 10 : 8,
          height: active ? 10 : 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? AppColors.blueText : AppColors.greyTextLight,
          ),
        ),
      ),
    );
  }
}

/// Circular overlay chevron button for PageView left/right stepping.
class IntakeArrowNavButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;

  const IntakeArrowNavButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 28, color: AppColors.greyText),
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.7),
        shape: const CircleBorder(),
      ),
    );
  }
}
