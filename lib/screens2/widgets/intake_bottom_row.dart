import 'package:flutter/material.dart';
import '../../database/in_memory_structures_tmp/memory_osoba.dart';
import '../../design_system/tokens/app_breakpoints.dart';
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
            child: actionButtons,
          );
        }

        return Align(
          alignment: Alignment.bottomRight,
          child: actionButtons,
        );
      },
    );
  }
}

