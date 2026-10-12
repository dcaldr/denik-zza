import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:denik_zza/dev/dev_environment.dart';
import 'package:denik_zza/dev/ui/dev_app_builder.dart';
import 'package:flutter/material.dart';

/// Entry point for interactive visual comparison of 6 non-blocking UI nudge variants.
///
/// To run:
/// ```bash
/// flutter run -t lib/dev/workbench/new_record_nudge_workbench.dart
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DevEnvironment.initialize();

  runApp(buildDevAppWithBanner(
    title: 'New Record Nudge Workbench',
    bannerMessage: 'Porovnání 6 variant vedení formuláře',
    bannerIcon: Icons.compare_arrows,
    home: const NewRecordNudgeWorkbenchScreen(),
  ));
}

/// Identifiers for the 6 non-blocking nudge variants.
enum NudgeVariant {
  hintTextNudge,
  watermarkStamp,
  dismissibleInfoStrip,
  pillStatusBadge,
  saveFooterCallout,
  accentFocusBorder,
}

/// Information metadata for a nudge variant.
class _VariantInfo {
  final NudgeVariant variant;
  final String title;
  final String shortLabel;
  final IconData icon;
  final String description;
  final String locationInfo;

  const _VariantInfo({
    required this.variant,
    required this.title,
    required this.shortLabel,
    required this.icon,
    required this.description,
    required this.locationInfo,
  });
}

const List<_VariantInfo> _kVariants = [
  _VariantInfo(
    variant: NudgeVariant.hintTextNudge,
    title: 'Varianta 1: HintText Nudge',
    shortLabel: '1. HintText',
    icon: Icons.lightbulb_outline,
    description:
        'V textovém poli ošetření se zobrazí jemný naváděcí placeholder s tipem. '
        'Jakmile uživatel začne psát, hint zmizí.',
    locationInfo: 'Přímo v textarey ošetření (hintText)',
  ),
  _VariantInfo(
    variant: NudgeVariant.watermarkStamp,
    title: 'Varianta 2: Watermark Stamp',
    shortLabel: '2. Watermark',
    icon: Icons.fingerprint,
    description:
        'Vybledlý vodoznak na pozadí textového pole (přes IgnorePointer, takže neblokuje dotyk ani kliknutí). '
        'Při psaní okamžitě zmizí.',
    locationInfo: 'Podklad textarea karty (IgnorePointer)',
  ),
  _VariantInfo(
    variant: NudgeVariant.dismissibleInfoStrip,
    title: 'Varianta 3: Dismissible Info Strip',
    shortLabel: '3. Info Strip',
    icon: Icons.info_outline,
    description:
        'Nenápadný informační proužek mezi výběrem osoby a diagnózou s možností zavření (✕). '
        'Neruší a uživatel jej může kdykoliv skrýt.',
    locationInfo: 'Mezi výběrem účastníka a diagnózou',
  ),
  _VariantInfo(
    variant: NudgeVariant.pillStatusBadge,
    title: 'Varianta 4: Pill Status Badge',
    shortLabel: '4. Pill Badge',
    icon: Icons.label_important_outline,
    description:
        'Stavový odznak v záhlaví sekce ošetření. Jasně ukazuje stav "⚠️ Bez pacienta" '
        'nebo "✓ Pacient vybrán" bez jakéhokoliv blokování.',
    locationInfo: 'Roh/záhlaví karty ošetření',
  ),
  _VariantInfo(
    variant: NudgeVariant.saveFooterCallout,
    title: 'Varianta 5: Save Footer Callout',
    shortLabel: '5. Footer Callout',
    icon: Icons.call_to_action_outlined,
    description:
        'Vysvětlující poznámka u neaktivního tlačítka Uložit. '
        'Pokud je záznam rozepsán, jemně připomene, že k uložení stačí nahoře vybrat účastníka.',
    locationInfo: 'Dole vedle/nad tlačítkem Uložit',
  ),
  _VariantInfo(
    variant: NudgeVariant.accentFocusBorder,
    title: 'Varianta 6: Accent Focus Border',
    shortLabel: '6. Accent Border',
    icon: Icons.crop_square,
    description:
        'Zvýrazněný modrý rámeček pole výběru účastníka s mikro-tipem. '
        'Přirozeně přitáhne zrak k prvnímu kroku bez překážek pro další pole.',
    locationInfo: 'Rámeček kolem výběru účastníka',
  ),
];

/// Interactive screen comparing all 6 nudge variants.
class NewRecordNudgeWorkbenchScreen extends StatefulWidget {
  const NewRecordNudgeWorkbenchScreen({super.key});

  @override
  State<NewRecordNudgeWorkbenchScreen> createState() =>
      _NewRecordNudgeWorkbenchScreenState();
}

class _NewRecordNudgeWorkbenchScreenState
    extends State<NewRecordNudgeWorkbenchScreen> {
  NudgeVariant _selectedVariant = NudgeVariant.hintTextNudge;

  // Form controllers
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _temperatureController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  // Participant state
  List<MemoryOsoba> _participants = [];
  MemoryOsoba? _selectedParticipant;
  bool _isLoadingParticipants = true;

  // Dismissible state for Variant 3
  bool _infoStripDismissed = false;

  @override
  void initState() {
    super.initState();
    _loadParticipants();
    _descriptionController.addListener(_onFieldChanged);
    _titleController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _descriptionController.removeListener(_onFieldChanged);
    _titleController.removeListener(_onFieldChanged);
    _titleController.dispose();
    _temperatureController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    setState(() {});
  }

  Future<void> _loadParticipants() async {
    try {
      final db = DatabaseWrapper.getDatabase();
      final loaded = await db.getParticipantsByCurrentEvent();
      if (!mounted) return;
      setState(() {
        _participants = loaded;
        _isLoadingParticipants = false;
      });
    } catch (_) {
      // Fallback dummy participants if DB load encounters an edge case
      if (!mounted) return;
      setState(() {
        _participants = [
          MemoryOsoba.basic('Václav', 'Havel')..id = 1,
          MemoryOsoba.basic('Dagmar', 'Havlová')..id = 2,
          MemoryOsoba.basic('Bedřich', 'Smetana')..id = 3,
        ];
        _isLoadingParticipants = false;
      });
    }
  }

  bool get _hasContent =>
      _titleController.text.trim().isNotEmpty ||
      _temperatureController.text.trim().isNotEmpty ||
      _descriptionController.text.trim().isNotEmpty;

  void _fillSampleData() {
    setState(() {
      _titleController.text = 'Odřené koleno při fotbale';
      _temperatureController.text = '36.6';
      _descriptionController.text =
          'Pád na štěrkovém hřišti. Proveden výplach Betadine, nanesena náplast s polštářkem.';
    });
  }

  void _clearForm() {
    setState(() {
      _titleController.clear();
      _temperatureController.clear();
      _descriptionController.clear();
    });
  }

  void _toggleParticipant() {
    setState(() {
      if (_selectedParticipant == null && _participants.isNotEmpty) {
        _selectedParticipant = _participants.first;
      } else {
        _selectedParticipant = null;
      }
    });
  }

  _VariantInfo get _currentInfo =>
      _kVariants.firstWhere((v) => v.variant == _selectedVariant);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.greyBackground,
      appBar: AppBar(
        title: const Text('Dev Workbench: 6 Nudge Variant'),
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('NewRecordNudgeWorkbench_toggle_person_button'),
            tooltip: _selectedParticipant == null
                ? 'Vybrat účastníka'
                : 'Odznačit účastníka',
            icon: Icon(
              _selectedParticipant == null
                  ? Icons.person_add_outlined
                  : Icons.person_remove_outlined,
            ),
            onPressed: _participants.isEmpty ? null : _toggleParticipant,
          ),
          IconButton(
            key: const Key('NewRecordNudgeWorkbench_clear_all_button'),
            tooltip: 'Vymazat pole',
            icon: const Icon(Icons.refresh),
            onPressed: _clearForm,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVariantSelector(),
              const SizedBox(height: AppSpacing.m),
              _buildVariantDescriptionCard(),
              const SizedBox(height: AppSpacing.l),
              _buildFormMock(),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // Variant Switcher & Helper Cards
  // ===========================================================================

  Widget _buildVariantSelector() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.cardRadius,
        side: BorderSide(color: AppColors.greyBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.tune, size: 18, color: AppColors.blueDark),
                const SizedBox(width: AppSpacing.s),
                Text(
                  'Výběr porovnávané varianty:',
                  style: (AppTypography.desktopTextTheme.headlineSmall ??
                          const TextStyle())
                      .copyWith(
                    color: AppColors.blueDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.s,
              children: _kVariants.map((info) {
                final isSelected = _selectedVariant == info.variant;
                return ChoiceChip(
                  key: Key(
                      'NewRecordNudgeWorkbench_chip_${info.variant.name}'),
                  avatar: Icon(
                    info.icon,
                    size: 16,
                    color: isSelected ? Colors.white : AppColors.blueDark,
                  ),
                  label: Text(info.shortLabel),
                  selected: isSelected,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.blueBackground,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.blueDark,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedVariant = info.variant;
                      });
                    }
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariantDescriptionCard() {
    final info = _currentInfo;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.blueBackground,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.blueBorder),
      ),
      padding: const EdgeInsets.all(AppSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(info.icon, color: AppColors.blueDark, size: 20),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  info.title,
                  style: (AppTypography.desktopTextTheme.headlineSmall ??
                          const TextStyle())
                      .copyWith(
                    color: AppColors.blueDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(color: AppColors.blueBorder),
                ),
                child: Text(
                  info.locationInfo,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blueDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            info.description,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppColors.lightColorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('NewRecordNudgeWorkbench_quick_toggle_button'),
                icon: Icon(
                  _selectedParticipant == null
                      ? Icons.person_add
                      : Icons.person_off,
                  size: 16,
                ),
                label: Text(_selectedParticipant == null
                    ? 'Vybrat účastníka'
                    : 'Zrušit výběr účastníka'),
                onPressed: _participants.isEmpty ? null : _toggleParticipant,
              ),
              OutlinedButton.icon(
                key: const Key('NewRecordNudgeWorkbench_quick_sample_button'),
                icon: const Icon(Icons.edit_note, size: 16),
                label: const Text('Vložit vzorový text'),
                onPressed: _fillSampleData,
              ),
              OutlinedButton.icon(
                key: const Key('NewRecordNudgeWorkbench_quick_clear_button'),
                icon: const Icon(Icons.clear_all, size: 16),
                label: const Text('Vymazat text'),
                onPressed: _clearForm,
              ),
              if (_selectedVariant == NudgeVariant.dismissibleInfoStrip &&
                  _infoStripDismissed)
                TextButton.icon(
                  key: const Key('NewRecordNudgeWorkbench_reset_strip_button'),
                  icon: const Icon(Icons.visibility, size: 16),
                  label: const Text('Obnovit zavřený proužek'),
                  onPressed: () {
                    setState(() {
                      _infoStripDismissed = false;
                    });
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // Mock NewRecord Form
  // ===========================================================================

  Widget _buildFormMock() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.greyBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFormHeader(),
          const SizedBox(height: AppSpacing.l),
          _buildParticipantSection(),
          if (_selectedVariant == NudgeVariant.dismissibleInfoStrip &&
              _selectedParticipant == null &&
              !_infoStripDismissed) ...[
            const SizedBox(height: AppSpacing.m),
            _buildVar3DismissibleInfoStrip(),
          ],
          const SizedBox(height: AppSpacing.l),
          _buildDiagnosisAndTempRow(),
          const SizedBox(height: AppSpacing.l),
          _buildTreatmentArea(),
          const SizedBox(height: AppSpacing.xl),
          _buildFooterActions(),
        ],
      ),
    );
  }

  Widget _buildFormHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(Icons.medical_services_outlined,
                color: AppColors.primary, size: 22),
            const SizedBox(width: AppSpacing.s),
            Text(
              'Nový záznam ošetření',
              style: (AppTypography.desktopTextTheme.headlineLarge ??
                      const TextStyle())
                  .copyWith(
                color: AppColors.blueDark,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.greyBackgroundMedium,
            borderRadius: AppRadii.pillRadius,
          ),
          child: Text(
            'Formulář vždy editovatelný (neblokující)',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.greyText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Participant Selector (with Var 6: Accent Focus Border)
  // ---------------------------------------------------------------------------

  Widget _buildParticipantSection() {
    final isVar6 = _selectedVariant == NudgeVariant.accentFocusBorder;
    final isNoParticipant = _selectedParticipant == null;
    final highlightBorder = isVar6 && isNoParticipant;

    return Container(
      padding: AppSpacing.containerPadding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Theme.of(context).colorScheme.primaryContainer,
            Theme.of(context)
                .colorScheme
                .primaryContainer
                .withValues(alpha: 0.5),
          ],
        ),
        borderRadius: AppRadii.containerRadius,
        border: Border.all(
          color: highlightBorder
              ? AppColors.primary
              : Theme.of(context).colorScheme.primary,
          width: highlightBorder ? 2.0 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.s),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadii.medium),
                ),
                child: Icon(
                  _selectedParticipant != null
                      ? Icons.person
                      : Icons.person_search,
                  color: Theme.of(context).colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Účastník',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.blueText,
                    ),
                  ),
                  Text(
                    _selectedParticipant != null
                        ? '${_selectedParticipant!.jmeno} ${_selectedParticipant!.prijmeni}'
                        : 'Vyberte účastníka...',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: _selectedParticipant != null
                          ? AppColors.greyIcon
                          : AppColors.greyText,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (_selectedParticipant != null)
                TextButton.icon(
                  key: const Key(
                      'NewRecordNudgeWorkbench_unselect_participant_btn'),
                  icon: const Icon(Icons.close, size: 14),
                  label: const Text('Odznačit'),
                  onPressed: () {
                    setState(() {
                      _selectedParticipant = null;
                    });
                  },
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          if (_isLoadingParticipants)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8.0),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            InputDecorator(
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.m,
                  vertical: AppSpacing.xs,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.large),
                  borderSide: BorderSide(
                    color: highlightBorder
                        ? AppColors.primary
                        : AppColors.greyBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.large),
                  borderSide: BorderSide(
                    color: highlightBorder
                        ? AppColors.primary
                        : AppColors.greyBorder,
                  ),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<MemoryOsoba?>(
                  key: const Key('NewRecordNudgeWorkbench_participant_dropdown'),
                  value: _selectedParticipant,
                  isExpanded: true,
                  hint: const Text('— Vyberte účastníka (nepovinné pro psaní) —'),
                  items: [
                    const DropdownMenuItem<MemoryOsoba?>(
                      value: null,
                      child: Text('— Žádný účastník (Nevybrán) —'),
                    ),
                    ..._participants.map((person) {
                      return DropdownMenuItem<MemoryOsoba?>(
                        value: person,
                        child: Text('${person.jmeno} ${person.prijmeni}'),
                      );
                    }),
                  ],
                  onChanged: (newPerson) async {
                    if (newPerson == _selectedParticipant) return;

                    // SCÉNÁŘ 1: Žádný účastník -> Vybrán účastník A při rozepsaném textu (none -> text -> participant)
                    if (_selectedParticipant == null && newPerson != null && _hasContent) {
                      final confirmed = await _showLateSelectionClinicalWarningDialog(
                        newPerson: newPerson,
                      );

                      if (!mounted) return;
                      if (!confirmed) {
                        // Uživatel zvolil zrušit/zkontrolovat, účastník se nepřiřadí
                        return;
                      }

                      setState(() {
                        _selectedParticipant = newPerson;
                      });
                      return;
                    }

                    // SCÉNÁŘ 2: Účastník A -> Účastník B při rozepsaném textu (záměna osoby)
                    if (_selectedParticipant != null && newPerson != null && _hasContent) {
                      final action = await _showSwitchParticipantDialog(
                        oldPerson: _selectedParticipant!,
                        newPerson: newPerson,
                      );

                      if (!mounted) return;

                      if (action == _SwitchAction.transfer) {
                        setState(() {
                          _selectedParticipant = newPerson;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Ošetření bylo přeneseno na: ${newPerson.jmeno} ${newPerson.prijmeni}',
                            ),
                          ),
                        );
                      } else if (action == _SwitchAction.discard) {
                        setState(() {
                          _selectedParticipant = newPerson;
                          _titleController.clear();
                          _temperatureController.clear();
                          _descriptionController.clear();
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Formulář promazán pro: ${newPerson.jmeno} ${newPerson.prijmeni}',
                            ),
                          ),
                        );
                      }
                      // Pokud cancel, neděláme nic, zůstává původní
                      return;
                    }

                    setState(() {
                      _selectedParticipant = newPerson;
                    });
                  },
                ),
              ),
            ),
          // Micro-hint for Var 6 Accent Focus Border
          if (highlightBorder) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(Icons.tips_and_updates_outlined,
                    size: 14, color: AppColors.blueDark),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '💡 Začněte výběrem účastníka, nebo pokračujte v psaní níže',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blueDark,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Var 3: Dismissible Info Strip
  // ---------------------------------------------------------------------------

  Widget _buildVar3DismissibleInfoStrip() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.blueBackground,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: AppColors.blueBorder),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.s,
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: AppColors.blueText, size: 20),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              '💡 Tip: Výběrem účastníka nahoře zobrazíte jeho alergie, léky a historii ošetření.',
              style: TextStyle(
                color: AppColors.blueDark,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            key: const Key('NewRecordNudgeWorkbench_dismiss_info_strip'),
            icon: Icon(Icons.close, size: 18, color: AppColors.blueDark),
            tooltip: 'Zavřít tip',
            onPressed: () {
              setState(() {
                _infoStripDismissed = true;
              });
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Diagnosis & Temperature Row
  // ---------------------------------------------------------------------------

  Widget _buildDiagnosisAndTempRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: TextFormField(
            key: const Key('NewRecordNudgeWorkbench_title_input'),
            controller: _titleController,
            enabled: true, // Always editable!
            decoration: InputDecoration(
              labelText: 'Diagnóza / Titulek záznamu',
              hintText: 'Např. Odřené koleno, Bolest břicha...',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.large),
                borderSide: BorderSide(color: AppColors.greyBorder),
              ),
              contentPadding: const EdgeInsets.all(AppSpacing.m),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.m),
        Expanded(
          flex: 1,
          child: TextFormField(
            key: const Key('NewRecordNudgeWorkbench_temperature_input'),
            controller: _temperatureController,
            enabled: true, // Always editable!
            decoration: InputDecoration(
              labelText: 'Teplota (°C)',
              hintText: '36.5',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.large),
                borderSide: BorderSide(color: AppColors.greyBorder),
              ),
              contentPadding: const EdgeInsets.all(AppSpacing.m),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Treatment Textarea (with Var 1, Var 2, Var 4)
  // ---------------------------------------------------------------------------

  Widget _buildTreatmentArea() {
    final isVar1 = _selectedVariant == NudgeVariant.hintTextNudge;
    final isVar2 = _selectedVariant == NudgeVariant.watermarkStamp;
    final isVar4 = _selectedVariant == NudgeVariant.pillStatusBadge;
    final isNoParticipant = _selectedParticipant == null;

    // Hint text for Var 1
    final hintText = (isVar1 && isNoParticipant)
        ? '💡 Tip: Výběrem účastníka nahoře zobrazíte alergie a historii. Zde popište ošetření...'
        : 'Co se stalo, jak k úrazu došlo, jaké ošetření bylo poskytnuto...';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Popis úrazu a ošetření',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.blueDark,
                fontSize: 14,
              ),
            ),
            // Var 4: Pill Status Badge
            if (isVar4) _buildVar4PillBadge(isNoParticipant),
          ],
        ),
        const SizedBox(height: AppSpacing.s),
        SizedBox(
          height: 140,
          child: Stack(
            children: [
              TextFormField(
                key: const Key('NewRecordNudgeWorkbench_description_input'),
                controller: _descriptionController,
                enabled: true, // Always editable!
                maxLines: null,
                minLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: (AppTypography.desktopTextTheme.bodyLarge ??
                        const TextStyle())
                    .copyWith(
                  color: AppColors.lightColorScheme.onSurface,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: TextStyle(
                    color: (isVar1 && isNoParticipant)
                        ? AppColors.blueText
                        : AppColors.greyTextLight,
                    fontStyle: (isVar1 && isNoParticipant)
                        ? FontStyle.normal
                        : FontStyle.italic,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.large),
                    borderSide: BorderSide(color: AppColors.greyBorder),
                  ),
                  contentPadding: const EdgeInsets.all(AppSpacing.l),
                ),
              ),
              // Var 2: Watermark Stamp (Strictly IgnorePointer)
              if (isVar2 &&
                  isNoParticipant &&
                  _descriptionController.text.isEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Opacity(
                        opacity: 0.35,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_search_outlined,
                              size: 40,
                              color: AppColors.blueDark,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Výběrem účastníka nahoře\nzpřístupníte alergie a anamnézu',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.blueDark,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // Var 4 Badge
  Widget _buildVar4PillBadge(bool isNoParticipant) {
    if (isNoParticipant) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.m,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.orangeBackground,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(color: AppColors.orangeBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded,
                size: 14, color: AppColors.orangeText),
            const SizedBox(width: AppSpacing.xs),
            Text(
              '⚠️ Bez pacienta',
              style: TextStyle(
                color: AppColors.orangeText,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.m,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.greenBackground,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: AppColors.greenBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline,
              size: 14, color: AppColors.greenText),
          const SizedBox(width: AppSpacing.xs),
          Text(
            '✓ Pacient vybrán (${_selectedParticipant!.jmeno})',
            style: TextStyle(
              color: AppColors.greenText,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Footer & Var 5: Save Footer Callout
  // ---------------------------------------------------------------------------

  Widget _buildFooterActions() {
    final isVar5 = _selectedVariant == NudgeVariant.saveFooterCallout;
    final isParticipantSelected = _selectedParticipant != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Var 5 Callout above/beside button
        if (isVar5 && !isParticipantSelected) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.m,
              vertical: AppSpacing.s,
            ),
            decoration: BoxDecoration(
              color: AppColors.blueBackground,
              borderRadius: BorderRadius.circular(AppRadii.large),
              border: Border.all(color: AppColors.blueBorderLight),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline,
                    size: 16, color: AppColors.blueDark),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: Text(
                    _hasContent
                        ? 'Záznam je rozepsán. K uložení stačí nahoře vybrat účastníka.'
                        : 'Pro uložení záznamu nejprve vyberte účastníka.',
                    style: TextStyle(
                      color: AppColors.blueDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            OutlinedButton(
              key: const Key('NewRecordNudgeWorkbench_cancel_button'),
              onPressed: _clearForm,
              child: const Text('Zrušit'),
            ),
            const SizedBox(width: AppSpacing.m),
            FilledButton.icon(
              key: const Key('NewRecordNudgeWorkbench_save_button'),
              icon: Icon(
                isParticipantSelected ? Icons.save : Icons.lock_outline,
                size: 18,
              ),
              label: Text(
                isParticipantSelected
                    ? 'Uložit záznam'
                    : (_hasContent
                        ? 'Nelze uložit (vyberte účastníka nahoře)'
                        : 'Uložit (vyberte účastníka)'),
              ),
              onPressed: isParticipantSelected ? _handleSaveRecord : null,
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // None -> Text -> Participant: Clinical Warning Dialog with Footnote
  // ---------------------------------------------------------------------------

  Future<bool> _showLateSelectionClinicalWarningDialog({
    required MemoryOsoba newPerson,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.orangeText),
              const SizedBox(width: AppSpacing.s),
              const Expanded(child: Text('Přiřazení rozepsaného ošetření')),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'K rozepsanému ošetření přiřazujete účastníka: ${newPerson.jmeno} ${newPerson.prijmeni}.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.m),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.m),
                  decoration: BoxDecoration(
                    color: AppColors.yellowBackground,
                    borderRadius: BorderRadius.circular(AppRadii.large),
                    border: Border.all(color: AppColors.yellowBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.medical_services_outlined,
                          size: 18, color: AppColors.yellowTextDark),
                      const SizedBox(width: AppSpacing.s),
                      Expanded(
                        child: Text(
                          '⚠️ Pozor: Zkontrolujte prosím alergie, trvalou medikaci a předchozí ošetření dítěte, zda neovlivňují zapsaný postup.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.yellowTextDark,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.m),
                // Poznámka "skoro pod čarou"
                Text(
                  '💡 Metodické doporučení: Začít výběrem jména předejde chybnému ošetření pacienta bez znalosti jeho omezení.',
                  style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppColors.greyText,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('late_selection_cancel_btn'),
              child: const Text('Zrušit a zkontrolovat'),
              onPressed: () => Navigator.pop(context, false),
            ),
            FilledButton.icon(
              key: const Key('late_selection_confirm_btn'),
              icon: const Icon(Icons.check, size: 16),
              label: const Text('Přiřadit a ponechat text'),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  // ---------------------------------------------------------------------------
  // 3-Option Participant Switch Dialog
  // ---------------------------------------------------------------------------

  Future<_SwitchAction?> _showSwitchParticipantDialog({
    required MemoryOsoba oldPerson,
    required MemoryOsoba newPerson,
  }) {
    return showDialog<_SwitchAction>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.swap_horiz, color: AppColors.primary),
              const SizedBox(width: AppSpacing.s),
              const Expanded(child: Text('Změna účastníka ošetření')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Měníte účastníka z ${oldPerson.jmeno} ${oldPerson.prijmeni} na ${newPerson.jmeno} ${newPerson.prijmeni}.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.m),
              const Text(
                'Ve formuláři máte rozepsané ošetření. Jak chcete pokračovat?',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  key: const Key('switch_dialog_transfer_btn'),
                  icon: const Icon(Icons.sync_alt, size: 16),
                  label: const Text('Přenést ošetření na nového (překlik)'),
                  onPressed: () => Navigator.pop(context, _SwitchAction.transfer),
                ),
                const SizedBox(height: AppSpacing.s),
                OutlinedButton.icon(
                  key: const Key('switch_dialog_discard_btn'),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Zahodit změny a začít pro nového načisto'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                  ),
                  onPressed: () => Navigator.pop(context, _SwitchAction.discard),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  key: const Key('switch_dialog_cancel_btn'),
                  child: const Text('Zrušit (zůstat u původního účastníka)'),
                  onPressed: () => Navigator.pop(context, _SwitchAction.cancel),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  void _handleSaveRecord() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.snackbarBackground,
        content: Text(
          'Záznam pro ${_selectedParticipant?.jmeno} ${_selectedParticipant?.prijmeni} byl úspěšně uložen (mock).',
        ),
      ),
    );
  }
}

enum _SwitchAction {
  transfer,
  discard,
  cancel,
}
