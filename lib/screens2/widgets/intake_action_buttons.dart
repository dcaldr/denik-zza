import 'package:flutter/material.dart';
import '../../database/in_memory_structures_tmp/memory_osoba.dart';
import '../participant_registration_form.dart';
import '../shared/intake_types.dart';

/// Action buttons for the Intake Form.
///
/// ⚠️ PROTECTED STYLING - DO NOT MODIFY BUTTON COLORS ⚠️
/// The green/blue/red colors are intentional design choices that must remain
/// exactly as they are. Do not replace with design system tokens.
class IntakeActionButtons extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final MemoryOsoba? selectedPerson;
  final FileUploadedCallback onFileUploaded;
  final SaveCallback handleSave;
  final ParticipantRegistrationForm participantRegistrationForm;
  final VoidCallback? onCancel;

  const IntakeActionButtons({
    super.key,
    required this.formKey,
    required this.selectedPerson,
    required this.onFileUploaded,
    required this.handleSave,
    required this.participantRegistrationForm,
    this.onCancel,
  });
  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final buttonPadding = isMobile
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final spacing = isMobile ? 6.0 : 10.0;
    final iconSize = isMobile ? 18.0 : 24.0;
    final arrivedLabel = selectedPerson?.pohlavi == MemoryOsoba.POHLAVI_ZENA
        ? 'uložit a přišla'
        : 'uložit a přišel';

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
      if (isMobile) {
        return ElevatedButton(
          key: key,
          onPressed: onPressed,
          style: style,
          child: Icon(icon, color: Colors.white, size: iconSize),
        );
      } else {
        return ElevatedButton.icon(
          key: key,
          onPressed: onPressed,
          icon: Icon(icon, color: Colors.white, size: iconSize),
          label: Text(labelText),
          style: style,
        );
      }
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Tooltip(
          message: arrivedLabel,
          child: buildButton(
            key: const Key('IntakeForm_saveAndArrived_button'),
            onPressed: () => handleSave(true),
            icon: Icons.check_circle,
            labelText: arrivedLabel,
            color: Colors.green,
          ),
        ),
        SizedBox(width: spacing),
        Tooltip(
          message: 'uložit',
          child: buildButton(
            key: const Key('IntakeBottomRow_save_button'),
            onPressed: () => handleSave(false),
            icon: Icons.save,
            labelText: 'uložit',
            color: Colors.blue,
          ),
        ),
        SizedBox(width: spacing),
        Tooltip(
          message: 'neukládat',
          child: buildButton(
            key: const Key('IntakeForm_cancel_button'),
            onPressed: onCancel,
            icon: Icons.cancel,
            labelText: 'neukládat',
            color: Colors.red,
          ),
        ),
      ],
    );
  }
}
