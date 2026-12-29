import 'package:flutter/material.dart';
import '../../database/in_memory_structures_tmp/memory_osoba.dart';
import '../../design_system/tokens/app_breakpoints.dart';
import '../../design_system/tokens/app_spacing.dart';
import '../shared/intake_types.dart';
import 'intake_action_buttons.dart';

class IntakeBottomRow extends StatelessWidget {
  final MemoryOsoba? selectedPerson;
  final SaveCallback handleSave;
  final VoidCallback? onCancel;

  const IntakeBottomRow({
    super.key,
    required this.selectedPerson,
    required this.handleSave,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = AppBreakpoints.isMobile(constraints.maxWidth);
        final actionButtons = IntakeActionButtons(
          selectedPerson: selectedPerson,
          handleSave: handleSave,
          onCancel: onCancel,
          isNarrow: isNarrow,
        );

        if (isNarrow) {
          return SizedBox(
            width: constraints.maxWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s,
                vertical: AppSpacing.xs,
              ),
              child: actionButtons,
            ),
          );
        }

        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.l,
              AppSpacing.s,
              AppSpacing.l,
              AppSpacing.m,
            ),
            child: actionButtons,
          ),
        );
      },
    );
  }
}

