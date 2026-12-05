import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/print_ops2/widgets/step_badge.dart';
import 'package:denik_zza/print_ops2/widgets/person_selection_stage.dart';
import 'package:denik_zza/print_ops2/widgets/mode_and_preview_stage.dart';
import 'package:denik_zza/print_ops2/widgets/post_confirmation_stage.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/utils/app_logger.dart';

/// Guided 4-step person print workflow (Select Person -> Mode -> Preview -> Confirm).
class PersonAndModeFlowPage extends StatefulWidget {
  final MemoryOsoba? initialParticipant;
  final PrintMode? initialMode;

  const PersonAndModeFlowPage({
    super.key,
    this.initialParticipant,
    this.initialMode,
  });

  @override
  State<PersonAndModeFlowPage> createState() => _PersonAndModeFlowPageState();
}

class _PersonAndModeFlowPageState extends State<PersonAndModeFlowPage> {
  @override
  void initState() {
    super.initState();
    if (widget.initialParticipant != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctrl = context.read<PrintCenterController>();
        ctrl.selectParticipant(widget.initialParticipant!);
        if (widget.initialMode != null) {
          ctrl.changeMode(widget.initialMode!);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<PrintCenterController>();
    final steps = [
      StepBadge(
          text: '1 Osoba',
          active: ctrl.selected == null,
          done: ctrl.selected != null),
      StepBadge(
          text: '2 Režim',
          active: ctrl.selected != null && !ctrl.simulatedPrinted,
          done: ctrl.simulatedPrinted),
      StepBadge(
          text: '3 Náhled',
          active: ctrl.selected != null && !ctrl.simulatedPrinted),
      StepBadge(text: '4 Potvrzení', active: ctrl.simulatedPrinted),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tisk osoby – krokový průvodce'),
        foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
        iconTheme: Theme.of(context).appBarTheme.iconTheme,
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: steps),
          ),
          const Divider(height: 1),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _buildStage(context, ctrl),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStage(BuildContext context, PrintCenterController ctrl) {
    if (ctrl.selected == null || ctrl.selectionAbandoned) {
      AppLogger.l.d(
          'PersonMode._buildStage: showing list (selected=${ctrl.selected == null ? "null" : ctrl.selected!.jmeno}, abandoned=${ctrl.selectionAbandoned})');
      return PersonSelectionStage(ctrl: ctrl);
    }
    if (!ctrl.simulatedPrinted) {
      AppLogger.l.d(
          'PersonMode._buildStage: showing mode/preview for ${ctrl.selected!.jmeno}');
      return ModeAndPreviewStage(ctrl: ctrl);
    }
    AppLogger.l.d('PersonMode._buildStage: showing post-confirmation');
    return PostConfirmationStage(ctrl: ctrl);
  }
}

/// Informational box displaying mode-related hints and warnings.
class ModeFlowInfoBox extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const ModeFlowInfoBox({
    super.key,
    required this.color,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadii.buttonRadius,
        border: Border.all(color: color.darken(0.1)),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.greyText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
