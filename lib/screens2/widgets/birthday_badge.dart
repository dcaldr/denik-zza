import 'package:flutter/material.dart';
import '../../design_system/tokens/app_colors.dart';
import '../../design_system/tokens/app_radii.dart';
import '../../design_system/tokens/app_spacing.dart';

/// Non-blocking birthday indicator badge with an icon and tap/hover tooltip.
class BirthdayBadge extends StatelessWidget {
  const BirthdayBadge({
    super.key,
    this.message = 'Dnes má narozeniny! 🎂',
    this.tooltipKey = const Key('BirthdayBadge_tooltip'),
    this.buttonKey = const Key('BirthdayBadge_iconButton'),
  });

  final String message;
  final Key tooltipKey;
  final Key buttonKey;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      key: tooltipKey,
      message: message,
      triggerMode: TooltipTriggerMode.tap,
      preferBelow: false,
      child: Semantics(
        label: message,
        button: true,
        child: Container(
          key: buttonKey,
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            color: AppColors.yellowBackground,
            borderRadius: AppRadii.pillRadius,
            border: Border.all(color: AppColors.yellowBorder, width: 1),
          ),
          child: Icon(
            Icons.cake_outlined,
            size: 14,
            color: AppColors.yellowTextDark,
          ),
        ),
      ),
    );
  }
}
