import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';

/// Step 4 stage widget shown post-confirmation in person print workflow.
class PostConfirmationStage extends StatelessWidget {
  final PrintCenterController ctrl;

  const PostConfirmationStage({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('post-confirm'),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: AppColors.greenIcon, size: 64),
            const SizedBox(height: 16),
            Text('Tisk dokončen?',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Text(
              'Tisk byl úspěšně zaznamenán a stav osoby byl uložen do databáze.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.greyText),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              children: [
                FilledButton.icon(
                  key: const Key('PersonMode_backToCenter'),
                  icon: const Icon(Icons.home),
                  label: const Text('Zpět na centrum'),
                  onPressed: () {
                    ctrl.markSelectionAbandoned();
                    Navigator.of(context).pop();
                  },
                ),
                OutlinedButton.icon(
                  key: const Key('PersonMode_newPrint'),
                  icon: const Icon(Icons.replay),
                  label: const Text('Nový tisk'),
                  onPressed: () => ctrl.resetFlow(),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
