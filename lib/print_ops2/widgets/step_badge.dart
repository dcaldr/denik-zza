import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';

// =============================================================================
// STEP BADGE - Individual step indicator
// =============================================================================

/// A badge widget that shows step progress state (pending/active/done).
/// 
/// Used in multi-step wizards to show the current progress.
class StepBadge extends StatelessWidget {
  final String text;
  final bool active;
  final bool done;
  
  const StepBadge({
    super.key,
    required this.text,
    this.active = false,
    this.done = false,
  });

  @override
  Widget build(BuildContext context) {
    Color base;
    if (active) {
      base = Theme.of(context).colorScheme.primary;
    } else if (done) {
      base = AppColors.greenIcon;
    } else {
      base = AppColors.greyTextLight;
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s,
        vertical: AppSpacing.xs,
      ),
      margin: const EdgeInsets.only(
        right: AppSpacing.s,
        bottom: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: base.withValues(alpha: active ? 0.18 : 0.12),
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: base),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done)
            Icon(Icons.check, size: AppSpacing.m, color: AppColors.greenIcon),
          if (done) const SizedBox(width: AppSpacing.xs),
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: base.darken(0.2),
                ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// STEP BADGE ROW - Horizontal scrollable row of step badges
// =============================================================================

/// A horizontal scrollable row of step badges with automatic active/done states.
/// 
/// Generates numbered step badges from a list of labels and highlights the
/// current step based on [currentStep] index.
class StepBadgeRow extends StatefulWidget {
  final List<String> stepLabels;
  final int currentStep;

  const StepBadgeRow({
    super.key,
    required this.stepLabels,
    required this.currentStep,
  });

  @override
  State<StepBadgeRow> createState() => _StepBadgeRowState();
}

class _StepBadgeRowState extends State<StepBadgeRow> {
  final ScrollController _scrollController = ScrollController();
  bool _showRightFade = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateFade);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFade());
  }

  @override
  void didUpdateWidget(covariant StepBadgeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stepLabels != widget.stepLabels) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateFade());
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateFade);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateFade() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    final shouldShow = position.hasContentDimensions &&
        position.maxScrollExtent > 0 &&
        position.pixels < position.maxScrollExtent - 1;
    if (shouldShow != _showRightFade) {
      setState(() => _showRightFade = shouldShow);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fadeColor = Theme.of(context).colorScheme.surface;

    return Stack(
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _updateFade());
            return false;
          },
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: widget.stepLabels
                  .asMap()
                  .entries
                  .map(
                    (e) => StepBadge(
                      key: ValueKey('StepBadge_${e.key}'),
                      text: '${e.key + 1} ${e.value}',
                      active: widget.currentStep == e.key,
                      done: widget.currentStep > e.key,
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        if (_showRightFade)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: AppSpacing.xxl,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      fadeColor.withValues(alpha: 0.0),
                      fadeColor,
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
