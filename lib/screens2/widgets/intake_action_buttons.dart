import 'package:flutter/material.dart';
import '../../database/in_memory_structures_tmp/memory_osoba.dart';
import '../shared/intake_types.dart';

/// Action buttons for the Intake Form.
///
/// ⚠️ PROTECTED STYLING - DO NOT MODIFY BUTTON COLORS ⚠️
/// The green/orange/blue/red colors are intentional design choices that must remain
/// exactly as they are. Do not replace with design system tokens.
class IntakeActionButtons extends StatelessWidget {
  final MemoryOsoba? selectedPerson;
  final SaveCallback handleSave;
  final VoidCallback? onCancel;
  final bool isNarrow;

  const IntakeActionButtons({
    super.key,
    required this.selectedPerson,
    required this.handleSave,
    this.onCancel,
    required this.isNarrow,
  });

  @override
  Widget build(BuildContext context) {
    final buttonPadding = isNarrow
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final spacing = isNarrow ? 6.0 : 10.0;
    final iconSize = isNarrow ? 18.0 : 24.0;
    final isAlreadyArrived = selectedPerson?.prisel ?? false;
    final isFemale = selectedPerson?.pohlavi == MemoryOsoba.POHLAVI_ZENA;
    final arrivedLabel = isAlreadyArrived
        ? (isFemale ? 'nepřišla a uložit' : 'nepřišel a uložit')
        : (isFemale ? 'uložit a přišla' : 'uložit a přišel');
    final arrivedIcon =
        isAlreadyArrived ? Icons.remove_circle_outline : Icons.check_circle;
    final arrivedColor =
        isAlreadyArrived ? Colors.orange.shade800 : Colors.green;

    Widget buildButton({
      required Key key,
      required VoidCallback? onPressed,
      required IconData icon,
      required String labelText,
      required Color color,
    }) {
      final style = ElevatedButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: color,
        padding: buttonPadding,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      );
      return ElevatedButton.icon(
        key: key,
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white, size: iconSize),
        label: Text(labelText),
        style: style,
      );
    }

    final arrivedButton = Tooltip(
      message: arrivedLabel,
      child: buildButton(
        key: const Key('IntakeForm_saveAndArrived_button'),
        onPressed: () => handleSave(isAlreadyArrived ? false : true),
        icon: arrivedIcon,
        labelText: arrivedLabel,
        color: arrivedColor,
      ),
    );
    final saveButton = Tooltip(
      message: 'uložit',
      child: buildButton(
        key: const Key('IntakeBottomRow_save_button'),
        onPressed: () => handleSave(null),
        icon: Icons.save,
        labelText: 'uložit',
        color: Colors.blue,
      ),
    );
    final cancelButton = Tooltip(
      message: 'neukládat',
      child: buildButton(
        key: const Key('IntakeForm_cancel_button'),
        onPressed: onCancel,
        icon: Icons.cancel,
        labelText: 'neukládat',
        color: Colors.red,
      ),
    );

    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: double.infinity, child: arrivedButton),
          SizedBox(height: spacing),
          SizedBox(width: double.infinity, child: saveButton),
          SizedBox(height: spacing),
          SizedBox(width: double.infinity, child: cancelButton),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        cancelButton,
        SizedBox(width: spacing),
        saveButton,
        SizedBox(width: spacing),
        arrivedButton,
      ],
    );
  }
}
