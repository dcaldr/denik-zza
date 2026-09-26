import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/print_ops2/widgets/print_confirm_dialog.dart';
import 'package:denik_zza/print_ops2/widgets/append_instruction_dialog.dart';
import 'package:denik_zza/print_ops2/print_center_controller.dart';
import 'package:denik_zza/print_ops2/person_mode_flow_page.dart';
import 'package:denik_zza/utils/app_logger.dart';

/// Step 2 & 3 stage widget handling mode selection and PDF preview pane.
class ModeAndPreviewStage extends StatelessWidget {
  final PrintCenterController ctrl;

  const ModeAndPreviewStage({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      key: const ValueKey('mode-preview'),
      builder: (context, constraints) {
        final vertical = AppBreakpoints.isMobile(constraints.maxWidth);

        final leftWidget = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Osoba', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Card(
              child: ListTile(
                title:
                    Text('${ctrl.selected!.jmeno} ${ctrl.selected!.prijmeni}'),
                subtitle: Text('ID: ${ctrl.selected!.id}'),
                trailing: TextButton.icon(
                  key: const Key('PersonMode_changePerson'),
                  onPressed: () => ctrl.resetFlow(),
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Změnit'),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Režim tisku', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            RadioGroup<PrintMode>(
              groupValue: ctrl.mode,
              onChanged: (v) {
                if (v != null) ctrl.changeMode(v);
              },
              child: Column(
                children: [
                  RadioListTile<PrintMode>(
                    key: const Key('PersonMode_fullPrint'),
                    value: PrintMode.full,
                    title: const Text('Úplný tisk'),
                    subtitle: const Text(
                        'Vytiskne kompletní kartu od začátku.'),
                  ),
                  RadioListTile<PrintMode>(
                    key: const Key('PersonMode_appendPrint'),
                    value: PrintMode.append,
                    title: Row(
                      children: const [
                        Text('Dostisk'),
                        SizedBox(width: 6),
                        Tooltip(
                            message:
                                'Dotiskne pouze nově přidané záznamy na dříve vytištěný papír.',
                            child: Icon(Icons.info_outline, size: 16)),
                      ],
                    ),
                    subtitle: _appendSubtitle(context, ctrl),
                    secondary: (ctrl.appendPossible == false)
                        ? Tooltip(
                            message:
                                'Nelze použít – nejsou k dispozici žádné nové záznamy k dotištění.',
                            child: Icon(Icons.block,
                                color: AppColors.greyIcon))
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _AppendHintBox(
                mode: ctrl.mode, canAppend: ctrl.appendPossible ?? false),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: const Key('PersonMode_printButton'),
                icon: const Icon(Icons.print),
                label: const Text('Tisk'),
                onPressed: (ctrl.mode == PrintMode.append &&
                        ctrl.appendPossible != true)
                    ? null
                    : () async {
                        Future<void> runPrintCycle() async {
                          try {
                            if (ctrl.mode == PrintMode.append) {
                              final proceed = await showDialog<bool>(
                                context: context,
                                barrierDismissible: false,
                                builder: (context) =>
                                    AppendInstructionDialog(controller: ctrl),
                              );

                              if (proceed != true) return;
                            }

                            final printed = await SystemInterface.instance.printPdf(
                              onLayout: (_) => ctrl.generateCurrentPdf(),
                              name:
                                  'Osoba_${ctrl.selected?.id ?? "export"}_${ctrl.mode == PrintMode.append ? "Dostisk" : "Uplny"}',
                            );
                            if (!printed) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Tisk byl zrušen')),
                                );
                              }
                              return;
                            }
                            if (context.mounted) {
                              await _showConfirmDialog(context, ctrl,
                                  onReprint: runPrintCycle);
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Chyba tisku: $e')),
                              );
                            }
                          }
                        }

                        await runPrintCycle();
                      },
              ),
            ),
          ],
        );

        final rightWidget = _PersonPdfPreviewPane(controller: ctrl);

        if (vertical) {
          return SingleChildScrollView(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: leftWidget,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 500,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: rightWidget,
                  ),
                ),
              ],
            ),
          );
        }

        return Row(
          children: [
            Expanded(
              flex: 3,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: leftWidget,
              ),
            ),
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: rightWidget,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _appendSubtitle(BuildContext context, PrintCenterController ctrl) {
    if (ctrl.appendChecking) {
      return const Text('Ověřuji možnost dostisku…');
    }
    if (ctrl.appendError != null) {
      return Text('Chyba: ${ctrl.appendError}',
          style: TextStyle(color: Theme.of(context).colorScheme.error));
    }
    if (ctrl.appendPossible != null) {
      return Text(ctrl.appendPossible!
          ? 'Připraveno k dostisku nových záznamů.'
          : 'Dostisk není k dispozici.');
    }
    return const Text('Čekám na ověření…');
  }

  Future<void> _showConfirmDialog(
      BuildContext context, PrintCenterController ctrl,
      {VoidCallback? onReprint}) async {
    final result = await showPrintConfirmDialog(
      context: context,
      appendActive: ctrl.mode == PrintMode.append,
      appendPossible: ctrl.appendPossible,
    );

    if (result == null) return;
    await ctrl.confirmPrintResult(result);
    if (result == PrintSimulationResult.resetAndReprint) onReprint?.call();
  }
}

class _PersonPdfPreviewPane extends StatelessWidget {
  final PrintCenterController controller;
  const _PersonPdfPreviewPane({required this.controller});

  @override
  Widget build(BuildContext context) {
    if (controller.selected == null) {
      return ModeFlowInfoBox(
        color: Theme.of(context).colorScheme.surface,
        icon: Icons.info_outline,
        text: 'Vyberte osobu vlevo…',
      );
    }
    return Card(
      key: const Key('PersonMode_pdfPreview'),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color:
                  Theme.of(context).colorScheme.primary.withValues(alpha: .1),
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4), topRight: Radius.circular(4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf),
                const SizedBox(width: 8),
                Text('Náhled PDF',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                if (controller.appendChecking)
                  const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                if (!controller.appendChecking &&
                    controller.appendPossible == true)
                  Icon(Icons.check_circle,
                      color: AppColors.greenIcon, size: 18),
                if (!controller.appendChecking &&
                    controller.appendPossible == false)
                  Icon(Icons.block,
                      color: Theme.of(context).colorScheme.error, size: 18),
              ],
            ),
          ),
          Expanded(
            child: (controller.mode == PrintMode.append &&
                    controller.appendPossible == false)
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.l),
                      child: ModeFlowInfoBox(
                        color: AppColors.orangeBackground,
                        icon: Icons.warning_amber_outlined,
                        text:
                            'Náhled dostisku není k dispozici, protože nejsou k dispozici žádné nové záznamy k dotištění.',
                      ),
                    ),
                  )
                : PdfPreview(
                    build: (format) => controller.generateCurrentPdf(),
                    initialPageFormat: PdfPageFormat.a4,
                    maxPageWidth: 600,
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    pdfFileName: 'osoba_${controller.selected!.id}.pdf',
                    onError: (context, error) {
                      AppLogger.l.e('PDF Preview error: $error');
                      return Center(
                        child: Text(
                          'Chyba náhledu PDF: $error',
                          style: const TextStyle(color: Colors.red),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AppendHintBox extends StatelessWidget {
  final PrintMode mode;
  final bool canAppend;
  const _AppendHintBox({required this.mode, required this.canAppend});

  @override
  Widget build(BuildContext context) {
    if (mode == PrintMode.full) {
      return ModeFlowInfoBox(
        color: AppColors.blueBackground,
        icon: Icons.info_outline,
        text:
            'Úplný tisk: vytiskne kompletní kartu osoby od začátku včetně všech záznamů.',
      );
    }
    return ModeFlowInfoBox(
      color: canAppend ? AppColors.greenBackground : AppColors.orangeBackground,
      icon:
          canAppend ? Icons.check_circle_outline : Icons.warning_amber_outlined,
      text: canAppend
          ? 'Režim Dostisk: Připraveno k tisku nových záznamů.'
          : 'Režim Dostisk: Podmínky pro dostisk nejsou splněny.',
    );
  }
}
