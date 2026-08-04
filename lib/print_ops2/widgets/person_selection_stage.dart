import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';

/// Step 1 stage widget for participant selection in the person print workflow.
class PersonSelectionStage extends StatelessWidget {
  final PrintCenterController ctrl;

  const PersonSelectionStage({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    if (ctrl.loadingParticipants) {
      return const Center(child: CircularProgressIndicator());
    }

    if (ctrl.participants.isEmpty) {
      return ModeFlowInfoBox(
        color: AppColors.orangeBackground,
        icon: Icons.warning_amber,
        text: 'Žádní účastníci\nNejsou k dispozici žádní účastníci pro tisk. '
            'Nejprve importujte nebo přidejte účastníky.',
      );
    }
    return ListView.separated(
      key: const ValueKey('select-person'),
      padding: const EdgeInsets.all(8),
      itemBuilder: (c, i) {
        final p = ctrl.participants[i];
        return ListTile(
          key: Key('PersonMode_select_${p.id}'),
          leading: CircleAvatar(child: Text(p.jmeno.substring(0, 1))),
          title: Text('${p.jmeno} ${p.prijmeni}'),
          subtitle: Text(p.poznamka ?? ''),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ctrl.selectParticipant(p),
        );
      },
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemCount: ctrl.participants.length,
    );
  }
}
