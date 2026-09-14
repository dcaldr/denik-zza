import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/print_ops2/widgets/step_helpers.dart';

class FirstPrintStepAppendTest extends StatelessWidget {
  final bool isPrinting;
  final VoidCallback onPrint;
  final Widget navigation;

  const FirstPrintStepAppendTest({
    super.key,
    required this.isPrinting,
    required this.onPrint,
    required this.navigation,
  });

  @override
  Widget build(BuildContext context) {
    return StepContent(
      stepIndex: 5,
      children: [
        const StepHeader(
          icon: Icons.add_to_photos,
          title: 'Test dotisku',
        ),
        const StepSpacing.medium(),
        const Text(
          'Nyní vytiskneme nové záznamy na již vytištěné papíry. '
          'Nové záznamy by se měly objevit pod těmi stávajícími.',
        ),
        const StepSpacing.medium(),
        const InfoBox(
          icon: Icons.warning_amber_rounded,
          title: 'Upozornění před dostiskem',
          content:
              'Před kliknutím na tlačítko se ujistěte, že jste do zásobníku vložili vytištěné testovací papíry přesně podle instrukcí z předchozího kroku.',
        ),
        const StepSpacing.large(),
        Center(
          child: isPrinting
              ? const Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: AppSpacing.s),
                    Text('Tisknu...'),
                  ],
                )
              : FilledButton.icon(
                  key: const Key('FirstPrint_append_print'),
                  onPressed: onPrint,
                  icon: const Icon(Icons.print, size: 28),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxxl,
                      vertical: AppSpacing.l,
                    ),
                  ),
                  label: Text(
                    'Spustit dostisk',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
        ),
        const StepSpacing.large(),
        const InfoBox(
          icon: Icons.info_outline,
          title: 'Potvrzení tisku',
          content:
              'Po každém tisku se zobrazí dialog pro kontrolu výsledku. '
              'V něm můžete potvrdit úspěšný tisk, zopakovat tisk při zaseknutí papíru, nebo provést reset, pokud došlo k chybě (například otočení papíru).',
        ),
        navigation,
      ],
    );
  }
}
