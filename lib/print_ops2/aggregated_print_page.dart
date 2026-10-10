import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'print_center_controller.dart';

// --------------------------- Event Print Flow Page ---------------------------

typedef AggregatedPrintPage = SelectedAggregatedPrintPage;

class SelectedAggregatedPrintPage extends StatefulWidget {
  const SelectedAggregatedPrintPage({super.key});

  @override
  State<SelectedAggregatedPrintPage> createState() =>
      _EventPrintFlowPageState();
}

class _EventPrintFlowPageState extends State<SelectedAggregatedPrintPage> {
  final Set<int> _selectedIds = {};
  bool _loadingPdf = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<PrintCenterController>();
    final isMobile = MediaQuery.sizeOf(context).width < AppBreakpoints.mobile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tisk vybraných – agregace'),
        foregroundColor: Theme.of(context).appBarTheme.foregroundColor,
        iconTheme: Theme.of(context).appBarTheme.iconTheme,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.s),
              itemCount: ctrl.participants.length,
              itemBuilder: (c, i) {
                final p = ctrl.participants[i];
                final sel = _selectedIds.contains(p.id);
                return CheckboxListTile(
                  key: Key('Aggregated_participant_${p.id}'),
                  value: sel,
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _selectedIds.add(p.id);
                      } else {
                        _selectedIds.remove(p.id);
                      }
                    });
                  },
                  title: Text('${p.jmeno} ${p.prijmeni}'),
                  subtitle: Text(
                      'ID: ${p.id}${p.wasPrinted == true ? ' • už tištěno' : ''}'),
                );
              },
              separatorBuilder: (_, __) => const Divider(height: 1),
            ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            key: const Key('Aggregated_selectAll'),
                            value: ctrl.participants.isNotEmpty &&
                                _selectedIds.length == ctrl.participants.length,
                            onChanged: (value) {
                              setState(() {
                                if (value == true) {
                                  _selectedIds
                                    ..clear()
                                    ..addAll(ctrl.participants.map((p) => p.id));
                                } else {
                                  _selectedIds.clear();
                                }
                              });
                            },
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          const Text('Vybrat vše'),
                          const Spacer(),
                          Text('Vybráno: ${_selectedIds.length}'),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Hromadný tisk: vytiskne kompletní karty vybraných osob za sebou (každá osoba celá od začátku na samostatném listu, bez dostisku).',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.greyText,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.m),
                      FilledButton.icon(
                        key: const Key('Aggregated_printButton'),
                        onPressed: _selectedIds.isEmpty || _loadingPdf
                            ? null
                            : () => _handlePrint(context, ctrl),
                        icon: const Icon(Icons.print),
                        label: const Text('Vytisknout vybrané'),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Checkbox(
                        key: const Key('Aggregated_selectAll'),
                        value: ctrl.participants.isNotEmpty &&
                            _selectedIds.length == ctrl.participants.length,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _selectedIds
                                ..clear()
                                ..addAll(ctrl.participants.map((p) => p.id));
                            } else {
                              _selectedIds.clear();
                            }
                          });
                        },
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      const Text('Vybrat vše'),
                      const SizedBox(width: AppSpacing.l),
                      Text('Vybráno: ${_selectedIds.length}'),
                      const SizedBox(width: AppSpacing.l),
                      Expanded(
                        child: Text(
                          'Hromadný tisk: vytiskne kompletní karty vybraných osob za sebou (každá osoba celá od začátku na samostatném listu, bez dostisku).',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: AppColors.greyText,
                              ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.m),
                      FilledButton.icon(
                        key: const Key('Aggregated_printButton'),
                        onPressed: _selectedIds.isEmpty || _loadingPdf
                            ? null
                            : () => _handlePrint(context, ctrl),
                        icon: const Icon(Icons.print),
                        label: const Text('Vytisknout vybrané'),
                      ),
                    ],
                  ),
          ),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePrint(
      BuildContext context, PrintCenterController ctrl) async {
    if (_selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Vyberte alespoň jednoho účastníka k tisku.'),
          backgroundColor: AppColors.orangeText,
        ),
      );
      return;
    }

    setState(() => _loadingPdf = true);
    try {
      if (context.mounted) {
        final printed = await SystemInterface.instance.printPdf(
          onLayout: (_) =>
              ctrl.generateAggregatedPdf(_selectedIds.toList()),
          name: 'Export_Hromadny_${DateTime.now().millisecondsSinceEpoch}',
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
          await _showAggregatedConfirmDialog(context, ctrl);
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Chyba tisku: $e'),
            backgroundColor: AppColors.orangeText,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingPdf = false);
      }
    }
  }

  Future<void> _showAggregatedConfirmDialog(
      BuildContext context, PrintCenterController ctrl) async {
    await showDialog(
      context: context,
      barrierDismissible: false, // Force user decision
      builder: (c) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.greenIcon),
            const SizedBox(width: 8),
            const Text('Potvrzení hromadného tisku'),
          ],
        ),
        content: const Text(
          'Pokud se tisk zdařil, potvrďte prosím úspěch.\n\n'
          'Všechny vybrané osoby a jejich dosavadní záznamy budou označeny jako vytištěné.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(c), // Cancel = no change
            child: const Text('Zrušit (nic neměnit)'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(c);
              final selected = _selectedIds.toList();
              final failedIds = await ctrl.confirmAggregatedPrint(selected);
              if (mounted) {
                if (context.mounted) {
                  if (failedIds.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Hromadný tisk potvrzen a uložen.')),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Tisk byl potvrzen, ale nepodařilo se uložit ${failedIds.length} účastníků. Zkuste znovu.',
                        ),
                        backgroundColor: AppColors.orangeText,
                      ),
                    );
                  }
                }
                // Prune successfully persisted IDs so that _selectedIds retains only failedIds.
                setState(() {
                  if (failedIds.isEmpty) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds.retainWhere((id) => failedIds.contains(id));
                  }
                });
              }
            },
            child: const Text('Potvrdit úspěšný tisk'),
          ),
        ],
      ),
    );
  }
}
