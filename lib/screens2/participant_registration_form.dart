import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/widgets/custom_date_picker.dart';
import 'package:denik_zza/screens2/widgets/restrictions_widget.dart';
import 'package:denik_zza/screens2/services/participant_registration_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/services/event_service.dart';
import '../input/input_hold.dart';
import '../input/rodne_cislo.dart';
import '../input/text_tools.dart';
import '../input/poistovny.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_colors.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_radii.dart';
import 'package:denik_zza/design_system/widgets/adaptive_fit_or_scroll.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';
import 'package:denik_zza/screens2/widgets/memory_restriction_widget.dart';
import 'package:denik_zza/screens2/widgets/intake/intake_dialogs.dart';
import 'package:denik_zza/utils/app_logger.dart';

class ParticipantRegistrationForm extends StatefulWidget {
  final bool enableStickyFooter;
  final bool bypassLayoutBuilder;
  final MemoryOsoba? osoba;
  final Function(bool Function())? onValidate;
  final Function(MemoryOsoba)? onOsobaEdited;
  final VoidCallback? onRefresh;
  final int? columnsOverride;

  /// Optional: inject shared logic instances so the caller controls saving.
  /// When null the form creates its own instances (standalone page behaviour).
  final MemoryOmezeniLogic? omezeniLogic;
  final MemoryLekLogic? lekLogic;

  /// Optional footer widget rendered at the bottom of the form in bounded mode
  /// (e.g. Page submit button). Falls back to the built-in submit button when
  /// [footer] is null and [enableStickyFooter] is false.
  final Widget? footer;

  /// Optional outer padding applied inside [AdaptiveFitOrScroll] in bounded mode.
  final EdgeInsetsGeometry? contentPadding;

  /// Optional key forwarded to [AdaptiveFitOrScroll.scrollViewKey].
  final Key? scrollViewKey;

  /// Keyboard dismiss behavior forwarded to [AdaptiveFitOrScroll].
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  const ParticipantRegistrationForm({
    super.key,
    this.osoba,
    this.onValidate,
    this.onOsobaEdited,
    this.onRefresh,
    this.enableStickyFooter = false,
    this.bypassLayoutBuilder = false,
    this.columnsOverride,
    this.omezeniLogic,
    this.lekLogic,
    this.footer,
    this.contentPadding,
    this.scrollViewKey,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  @override
  State<ParticipantRegistrationForm> createState() =>
      ParticipantRegistrationFormState();
}

/// State class made public to allow GlobalKey access from parent widgets.
/// This enables syncing form data before external save operations.
class ParticipantRegistrationFormState
    extends State<ParticipantRegistrationForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {
    'jmeno': TextEditingController(),
    'prijmeni': TextEditingController(),
    'datumNarozeni': TextEditingController(),
    'adresa': TextEditingController(),
    'cisloPojisteni': TextEditingController(),
    'jmenoRodice': TextEditingController(),
    'telefonRodice': TextEditingController(),
    'emailRodice': TextEditingController(),
    'zdravotniPojistovna': TextEditingController(),
    'poznamka': TextEditingController(),
    'pohlavi': TextEditingController(),
  };

  final Map<String, InputHold> _validators = {
    'jmeno': JmenoHold(),
    'prijmeni': JmenoHold(),
    'datumNarozeni': DatumNarozeniHold(),
    'adresa': AdresaHold(),
    'cisloPojisteni': CisloPojisteniHold(),
    'jmenoRodice': JmenoHold(columnName: 'jmeno rodiče'),
    'telefonRodice': TelefonHold(),
    'emailRodice': EmailHold(),
    'zdravotniPojistovna': PojistovnaHold(),
    'poznamka': TextHold(),
    'pohlavi': PohlaviHold(),
  };

  // State variables for checkboxes
  bool _zpusobilost = false;
  bool _bezinfekcnost = false;

  // Baseline snapshot for dirty-state detection (avoids false positives on existing persons)
  Map<String, String> _initialTexts = const {};
  bool _initialZpusobilost = false;
  bool _initialBezinfekcnost = false;

  // Restrictions and medications logic
  // Lazily assigned in initState — may be injected by parent.
  late final MemoryOmezeniLogic _omezeniLogic;
  late final MemoryLekLogic _lekLogic;
  final ParticipantRegistrationService _participantService =
      ParticipantRegistrationService();

  String? _lastAddedName;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Use injected logic instances when provided (e.g. from intake form),
    // otherwise create standalone instances for the registration page.
    _omezeniLogic = widget.omezeniLogic ?? MemoryOmezeniLogic();
    _lekLogic = widget.lekLogic ?? MemoryLekLogic();

    if (widget.osoba == null ||
        (widget.osoba!.id == -1 &&
            widget.osoba!.jmeno.isEmpty &&
            widget.osoba!.prijmeni.isEmpty)) {
      // Start with clear fields for new person
      clearFields();
    } else {
      // Populate fields for existing person
      _populateFields(widget.osoba!);
      // Only load from DB when using own instances; injected instances are
      // already loaded by the parent (IntakeController.selectPerson).
      if (widget.omezeniLogic == null) {
        _loadRestrictionsForExistingPerson();
      }
    }
    _controllers['cisloPojisteni']!.addListener(() {
      if (!mounted) {
        return;
      }
      setState(() {
        guessAndFillFields(_controllers['cisloPojisteni']!.text);
      });
    });
    widget.onValidate?.call(validateForm);
  }

  void _captureInitialSnapshot() {
    _initialTexts = {
      for (final e in _controllers.entries) e.key: e.value.text.trim(),
    };
    _initialZpusobilost = _zpusobilost;
    _initialBezinfekcnost = _bezinfekcnost;
  }

  /// Whether user has modified any participant field or checkbox compared to initial state.
  bool get hasUnsavedChanges {
    if (_zpusobilost != _initialZpusobilost ||
        _bezinfekcnost != _initialBezinfekcnost) {
      return true;
    }
    return _controllers.entries.any(
      (e) => e.value.text.trim() != (_initialTexts[e.key] ?? ''),
    );
  }

  void clearFields() {
    _controllers.forEach((key, controller) {
      controller.clear();
    });

    // Reset checkbox values
    _zpusobilost = false;
    _bezinfekcnost = false;
    _captureInitialSnapshot();

    // Reset restrictions
    _participantService.resetRestrictions(
      omezeniLogic: _omezeniLogic,
      lekLogic: _lekLogic,
    );
  }

  /// Programmatically toggles the způsobilost checkbox.
  /// Called from parent widgets (like IntakeForm) when a file is uploaded.
  void setZpusobilostCheckbox(bool value) {
    if (mounted) {
      setState(() {
        _zpusobilost = value;
      });
    }
  }

  /// Load restrictions for an existing person
  Future<void> _loadRestrictionsForExistingPerson() async {
    if (widget.osoba != null && widget.osoba!.id > 0) {
      try {
        await _participantService.loadRestrictionsForParticipant(
          participantId: widget.osoba!.id,
          omezeniLogic: _omezeniLogic,
          lekLogic: _lekLogic,
        );
        if (!mounted) {
          return;
        }
        setState(() {}); // Refresh UI after loading restrictions
      } catch (e, st) {
        AppLogger.l.w(
          'Failed to load restrictions for participantId=${widget.osoba!.id}',
          error: e,
          stackTrace: st,
        );
        if (mounted) {
          _showSnackBar('Nepodařilo se načíst omezení.');
        }
      }
    }
  }

  @override
  void didUpdateWidget(covariant ParticipantRegistrationForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.osoba != oldWidget.osoba) {
      if (widget.osoba == null ||
          (widget.osoba!.id == -1 &&
              widget.osoba!.jmeno.isEmpty &&
              widget.osoba!.prijmeni.isEmpty)) {
        // Clear fields for new person
        clearFields();
      } else {
        // Populate fields for existing person
        _populateFields(widget.osoba!);
        if (widget.omezeniLogic == null) {
          _loadRestrictionsForExistingPerson();
        }
      }
    }
  }

  bool validateForm() {
    return _formKey.currentState?.validate() ?? false;
  }

  void _populateFields(MemoryOsoba osoba) {
    _controllers['jmeno']!.text = osoba.jmeno;
    _controllers['prijmeni']!.text = osoba.prijmeni;
    _controllers['cisloPojisteni']!.text = osoba.cisloPojisteni ?? '';
    if (osoba.datumNarozeni != null) {
      _controllers['datumNarozeni']!.text =
          DateFormat('dd.MM.yyyy').format(osoba.datumNarozeni!);
    }
    _controllers['pohlavi']!.text = _formatGenderForDisplay(osoba.pohlavi);
    _controllers['zdravotniPojistovna']!.text = osoba.zdravotniPojistovna ?? '';
    _controllers['adresa']!.text = osoba.adresa ?? '';
    _controllers['jmenoRodice']!.text = osoba.jmenoRodice ?? '';
    _controllers['emailRodice']!.text = osoba.emailRodice ?? '';
    _controllers['telefonRodice']!.text = osoba.telefonRodice ?? '';
    _controllers['poznamka']!.text = osoba.poznamka ?? '';

    // Initialize checkbox values
    _zpusobilost = osoba.zpusobilost ?? false;
    _bezinfekcnost = osoba.bezinfekcnost ?? false;
    _captureInitialSnapshot();
  }

  @override
  void dispose() {
    _controllers.forEach((_, controller) => controller.dispose());
    super.dispose();
  }

  // This method should only be called for standalone usage (not from intake form)
  void _submitForm() async {
    if (_isSaving) return;
    try {
      final currentEventId =
          await EventService().getCurrentEventId();
      if (!mounted) {
        return;
      }
      if (currentEventId == null) {
        _showSnackBar('Nejprve vytvořte akci');
        return;
      }

      if (_formKey.currentState!.validate()) {
        setState(() {
          _isSaving = true;
        });
        MemoryOsoba osoba = createMemoryOsoba();
        widget.onOsobaEdited?.call(osoba); // Ensure callback is called

        // Use the service to save participant with restrictions
        final participantId =
            await _participantService.saveParticipantWithRestrictions(
          osoba: osoba,
          omezeniLogic: _omezeniLogic,
          lekLogic: _lekLogic,
        );

        if (!mounted) {
          return;
        }

        if (participantId != null) {
          if (widget.osoba == null) {
            // Success for NEW participant -> Inline Message
            final addedName = "${osoba.jmeno} ${osoba.prijmeni}";
            // Update the osoba with the new ID if it was a new participant
            if (osoba.id == -1) {
              osoba.id = participantId;
              widget.onOsobaEdited?.call(osoba);
            }
            clearFields();
            setState(() {
              _lastAddedName = addedName;
            });
          } else {
            // Success for EDIT -> SnackBar (keep existing behavior for edits)
            _showSnackBar('Účastník aktualizován');
          }
        } else {
          _showSnackBar('Chyba při ukládání účastníka');
        }
      }
    } catch (e, st) {
      AppLogger.l.e(
        'ParticipantRegistrationForm submit failed',
        error: e,
        stackTrace: st,
      );
      if (mounted) {
        _showSnackBar('Nepodařilo se uložit účastníka. Zkuste to znovu.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  MemoryOsoba createMemoryOsoba() {
    // Use DatumNarozeniHold validator for consistent date parsing (same as CSV import)
    // This prevents crashes on invalid dates and provides proper validation
    DateTime? parsedDate;
    if (_controllers['datumNarozeni']!.text.isNotEmpty) {
      final validator = _validators['datumNarozeni'] as DatumNarozeniHold;
      validator.addInput(_controllers['datumNarozeni']!.text);
      parsedDate = validator.getOutput();
    }

    return MemoryOsoba.fullNamed(
      id: widget.osoba?.id,
      jmeno: _controllers['jmeno']!.text,
      prijmeni: _controllers['prijmeni']!.text,
      datumNarozeni: parsedDate ?? widget.osoba?.datumNarozeni,
      adresa: _controllers['adresa']!.text.isNotEmpty
          ? _controllers['adresa']!.text
          : widget.osoba?.adresa,
      cisloPojisteni: _controllers['cisloPojisteni']!.text.isNotEmpty
          ? _controllers['cisloPojisteni']!.text
          : widget.osoba?.cisloPojisteni,
      jmenoRodice: _controllers['jmenoRodice']!.text.isNotEmpty
          ? _controllers['jmenoRodice']!.text
          : widget.osoba?.jmenoRodice,
      telefonRodice: _controllers['telefonRodice']!.text.isNotEmpty
          ? (TextTools.normalizePhoneNumber(_controllers['telefonRodice']!.text) ??
              _controllers['telefonRodice']!.text.trim())
          : widget.osoba?.telefonRodice,
      emailRodice: _controllers['emailRodice']!.text.isNotEmpty
          ? _controllers['emailRodice']!.text
          : widget.osoba?.emailRodice,
      zdravotniPojistovna: _controllers['zdravotniPojistovna']!.text.isNotEmpty
          ? canonicalizeInsurance(_controllers['zdravotniPojistovna']!.text)
          : widget.osoba?.zdravotniPojistovna,
      poznamka: _controllers['poznamka']!.text.isNotEmpty
          ? _controllers['poznamka']!.text
          : widget.osoba?.poznamka,
      pohlavi: _controllers['pohlavi']!.text.isNotEmpty
          ? (PohlaviHold.full(_controllers['pohlavi']!.text).output as int?)
          : widget.osoba?.pohlavi,
      zpusobilost: _zpusobilost,
      bezinfekcnost: _bezinfekcnost,
      wasPrinted: widget.osoba?.wasPrinted ?? false,
      oddil: widget.osoba?.oddil ?? '',
      prisel: widget.osoba?.prisel ?? false,
      potvrzeniPath: widget.osoba?.potvrzeniPath,
    );
  }

  void _showSnackBar(String message) {
    // Non-blocking center toast (IgnorePointer) so a lingering message can
    // never cover a bottom action button on the next screen.
    CenterToast.show(context, message);
  }

  void guessAndFillFields(String inText) {
    if (inText.length >= 6) {
      final rc = RodneCislo(inText);
      if (!rc.hasValidFormat) return;
      final datumNarozeni = rc.getDatumNarozeni();
      final pohlavi = rc.getPohlavi();
      if (_controllers['datumNarozeni']!.text.isEmpty) {
        _controllers['datumNarozeni']!.text =
            DateFormat('dd.MM.yyyy').format(datumNarozeni);
      }
      if (_controllers['pohlavi']!.text.isEmpty) {
        _controllers['pohlavi']!.text =
            _formatGenderForDisplay(pohlavi);
      }
    }
  }

  String _formatGenderForDisplay(int? pohlavi) {
    if (pohlavi == null) {
      return '';
    }
    return TextTools.formatGenderLabel(pohlavi.toString());
  }

  @override
  Widget build(BuildContext context) {
    // Phase 7: Clean Split Architecture
    // 1. Calculate layout variables ONCE at the top level
    //    We need width to determine column count.
    //    We check constraints if available (LayoutBuilder parent), else MediaQuery.

    // Use LayoutBuilder at ROOT ONLY to get width for grid columns
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        // 2. Determine Column Count (Responsive Grid)
        // Use CONSTRAINTS width for proper split-screen support.
        // This ensures the form adapts to its actual available space,
        // not the full screen width.
        final columnCount = widget.columnsOverride ?? AppBreakpoints.getColumnCount(width);

        // 3. Determine Layout Mode (Mobile vs Desktop)
        //    We use width for this decision, consistent with AppBreakpoints
        final isMobile = AppBreakpoints.isMobile(width);

        const gap = AppSpacing.s;
        final theme = Theme.of(context);
        final localTheme = theme.copyWith(
          inputDecorationTheme: theme.inputDecorationTheme.copyWith(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              vertical: AppSpacing.s,
              horizontal: AppSpacing.m,
            ),
          ),
        );

        final topFields = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_lastAddedName != null) _buildSuccessMessage(),
            _buildGridView(columnCount, gap),
            const SizedBox(height: gap),
            _buildTextField(
                'poznamka', 'Poznámka (interní – netiskne se)', null,
                minLines: 2, maxLines: 7),
            const SizedBox(height: gap),
            _buildCheckboxSection(),
          ],
        );

        final Widget? resolvedFooter = widget.footer ??
            (!widget.enableStickyFooter
                ? Center(
                    child: FilledButton(
                      key: const Key(
                          'ParticipantRegistrationForm_submit_button'),
                      onPressed: _submitForm,
                      child: Text(widget.osoba == null
                          ? 'Registrovat'
                          : 'Uložit změny'),
                    ),
                  )
                : null);

        final effectivePadding = widget.contentPadding ??
            (isMobile
                ? AppSpacing.containerPadding
                : const EdgeInsets.symmetric(
                    horizontal: AppSpacing.l,
                    vertical: AppSpacing.s,
                  ));

        // 4. Build Content
        if (constraints.hasBoundedHeight) {
          final textScaler = MediaQuery.textScalerOf(context);
          final singlePanelMin = textScaler.scale(14.0) * 1.4 +
              56.0 +
              AppSpacing.s +
              AppBreakpoints.getListHeight(
                context,
                itemCount: 2,
                peekRatio: 0.25,
                dense: true,
              );
          final minMiddleHeight = isMobile
              ? (2 * singlePanelMin + AppSpacing.s)
              : singlePanelMin;

          return Theme(
            data: localTheme,
            child: Form(
              key: _formKey,
              child: AdaptiveFitOrScroll(
                top: topFields,
                middle: _buildRestrictionsSection(
                  isNarrow: isMobile,
                  isBounded: true,
                ),
                bottom: resolvedFooter,
                minMiddleHeight: minMiddleHeight,
                middleFit: FlexFit.tight,
                spacing: AppSpacing.xs,
                padding: effectivePadding,
                scrollViewKey: widget.scrollViewKey,
                keyboardDismissBehavior: widget.keyboardDismissBehavior,
              ),
            ),
          );
        }

        return Padding(
          padding: effectivePadding,
          child: Theme(
            data: localTheme,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  topFields,
                  const SizedBox(height: AppSpacing.xs),
                  _buildRestrictionsSection(
                    isNarrow: isMobile,
                    isBounded: false,
                  ),
                  if (resolvedFooter != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    resolvedFooter,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSuccessMessage() {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.m), // Corrected token
      padding: const EdgeInsets.all(AppSpacing.s), // Corrected token
      decoration: BoxDecoration(
        color: AppColors.greenBackground,
        borderRadius: BorderRadius.circular(AppRadii.small), // Corrected token
        border: Border.all(
            color: AppColors.greenIcon.withValues(alpha: 0.3)), // Compatibility fix
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 20, color: AppColors.greenIcon),
          const SizedBox(width: AppSpacing.s), // Corrected token
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                '$_lastAddedName byl úspěšně přidán',
                style: AppTypography.textTheme.bodyMedium?.copyWith(
                  color: AppColors.greenText,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 18, color: AppColors.greenIcon),
            onPressed: () => setState(() => _lastAddedName = null),
            tooltip: 'Zavřít',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            splashRadius: 20,
          ),
        ],
      ),
    );
  }

  // Deprecated _buildFormContent removed - logic moved to build()

  Widget _buildGridView(int columnCount, double gap) {
    if (columnCount == 2) {
      // Narrow desktop / split view: keep 3 short ID fields on row 1,
      // give longer fields (email, phone, insurance, address) balanced 2-col rows.
      return Column(
        children: [
          _buildFormRow([
            _buildTextField('jmeno', 'Jméno', 'Jméno je povinné pole'),
            _buildTextField('prijmeni', 'Příjmení', 'Příjmení je povinné pole'),
            _buildTextField('cisloPojisteni', 'Číslo Pojištěnce', null),
          ], 3, gap),
          SizedBox(height: gap),
          _buildFormRow([
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    flex: 2,
                    child: CustomDatePicker(
                        key: const Key(
                            'ParticipantRegistrationForm_datumNarozeni_input'),
                        controller: _controllers['datumNarozeni']!,
                        labelText: 'Datum Narození')),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                    flex: 1, child: _buildTextField('pohlavi', 'Pohlaví', null)),
              ],
            ),
            _buildTextField('jmenoRodice', 'Jméno rodiče', null),
          ], 2, gap),
          SizedBox(height: gap),
          _buildFormRow([
            _buildTextField('emailRodice', 'Email rodiče', null),
            _buildTextField('telefonRodice', 'Telefon rodiče', null),
          ], 2, gap),
          SizedBox(height: gap),
          _buildFormRow([
            _buildTextField('zdravotniPojistovna', 'Zdravotní Pojišťovna', null),
            _buildTextField('adresa', 'Adresa', null),
          ], 2, gap),
        ],
      );
    }

    return Column(
      children: [
        // Row 1: Basic identification
        _buildFormRow([
          _buildTextField('jmeno', 'Jméno', 'Jméno je povinné pole'),
          _buildTextField('prijmeni', 'Příjmení', 'Příjmení je povinné pole'),
          _buildTextField('cisloPojisteni', 'Číslo Pojištěnce', null),
        ], columnCount, gap),
        SizedBox(height: gap),
        // Row 2: Birth details and insurance
        _buildFormRow([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 2,
                  child: CustomDatePicker(
                      key: const Key(
                          'ParticipantRegistrationForm_datumNarozeni_input'),
                      controller: _controllers['datumNarozeni']!,
                      labelText: 'Datum Narození')),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                  flex: 1, child: _buildTextField('pohlavi', 'Pohlaví', null)),
            ],
          ),
          _buildTextField('zdravotniPojistovna', 'Zdravotní Pojišťovna', null),
          _buildTextField('adresa', 'Adresa', null),
        ], columnCount, gap),
        SizedBox(height: gap),
        // Row 3: Guardian contact info
        _buildFormRow([
          _buildTextField('jmenoRodice', 'Jméno rodiče', null),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  flex: 1,
                  child: _buildTextField('emailRodice', 'Email rodiče', null)),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                  flex: 1,
                  child: _buildTextField('telefonRodice', 'Telefon rodiče', null)),
            ],
          ),
        ], columnCount, gap),
      ],
    );
  }

  /// Builds a responsive form row: 3 columns on desktop, 2 on tablet, 1 on mobile.
  Widget _buildFormRow(
    List<Widget> fields,
    int columns,
    double gap,
  ) {
    if (columns == 1) {
      // Mobile: Stack vertically with uniform single gap
      final children = <Widget>[];
      for (var i = 0; i < fields.length; i++) {
        children.add(fields[i]);
        if (i < fields.length - 1) {
          children.add(SizedBox(height: gap));
        }
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    // Tablet/Desktop: Chunk into rows with column count
    final rows = <Widget>[];
    for (var i = 0; i < fields.length; i += columns) {
      final chunk = fields.skip(i).take(columns).toList();
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: chunk
            .map((field) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: gap / 2),
                    child: field,
                  ),
                ))
            .toList(),
      ));
      if (i + columns < fields.length) {
        rows.add(SizedBox(height: gap));
      }
    }
    return Column(children: rows);
  }

  static final TextInputFormatter _genderInputFormatter =
      TextInputFormatter.withFunction((oldValue, newValue) {
    // 1. Detect single-character Backspace deletion (newValue is 1 char shorter prefix):
    // never re-expand while the user is backspacing through the word!
    if (newValue.text.length == oldValue.text.length - 1 &&
        oldValue.text.startsWith(newValue.text)) {
      return newValue;
    }

    // 2. Allow quick numeric override at the end of an already-completed label
    if (oldValue.text == 'Muž' && newValue.text == 'Muž2') {
      return const TextEditingValue(
        text: 'Žena',
        selection: TextSelection.collapsed(offset: 4),
      );
    }
    if (oldValue.text == 'Žena' && newValue.text == 'Žena1') {
      return const TextEditingValue(
        text: 'Muž',
        selection: TextSelection.collapsed(offset: 3),
      );
    }

    // 3. Prevent "Mužuž" / "Ženaena" when user keeps typing rest of the word
    // after 'm'/'z' already autocompleted to 'Muž'/'Žena'
    final normalized = TextTools.normText(newValue.text);
    if (oldValue.text == 'Muž' &&
        RegExp(r'^muz[uz]*$').hasMatch(normalized)) {
      return const TextEditingValue(
        text: 'Muž',
        selection: TextSelection.collapsed(offset: 3),
      );
    }
    if (oldValue.text == 'Žena' &&
        RegExp(r'^zena[ena]*$').hasMatch(normalized)) {
      return const TextEditingValue(
        text: 'Žena',
        selection: TextSelection.collapsed(offset: 4),
      );
    }

    // 4. Standard token expansion ('1', 'm', 'muž', '2', 'ž', 'žena', etc.)
    final formatted = TextTools.formatGenderLabel(newValue.text);
    if (formatted.isNotEmpty && formatted != newValue.text) {
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }

    return newValue;
  });

  static const Map<String, int> _fieldMaxLengths = {
    'jmeno': 64,
    'prijmeni': 64,
    'cisloPojisteni': 15,
    'zdravotniPojistovna': 64,
    'adresa': 128,
    'jmenoRodice': 64,
    'emailRodice': 64,
    'telefonRodice': 13,
  };

  Widget _buildTextField(String key, String labelText, String? validatorText,
      {int? maxLines = 1, int? minLines, String? hintText}) {
    final bool isRequired = MemoryOsoba.isParticipantFieldRequired(key);
    final bool isGender = key == 'pohlavi';
    final int? maxLen = _fieldMaxLengths[key];
    final formatters = <TextInputFormatter>[
      if (isGender) _genderInputFormatter,
      if (maxLen != null) LengthLimitingTextInputFormatter(maxLen),
    ];
    return TextFormField(
      key: Key('ParticipantRegistrationForm_${key}_input'),
      controller: _controllers[key],
      inputFormatters: formatters.isEmpty ? null : formatters,
      onEditingComplete: isGender ? _finalizeGenderDisplay : null,
      onTapOutside: isGender ? (_) => _finalizeGenderDisplay() : null,
      decoration: InputDecoration(
        labelText: isRequired ? '$labelText * (povinné)' : labelText,
        hintText: hintText,
        border: (maxLines != null && maxLines > 1) || minLines != null
            ? const OutlineInputBorder()
            : null,
      ),
      validator: (value) {
        if (isRequired && (value == null || value.trim().isEmpty)) {
          return validatorText ?? '$labelText je povinné pole';
        }
        if (key == 'poznamka' && (value == null || value.isEmpty)) {
          return null; // Make 'poznamka' optional
        }
        if (validatorText != null && (value == null || value.isEmpty)) {
          return validatorText;
        }
        return _validators[key]?.validator(value);
      },
      minLines: minLines,
      maxLines: maxLines,
    );
  }

  void _finalizeGenderDisplay() {
    final controller = _controllers['pohlavi'];
    if (controller == null) return;
    final value = controller.text;
    final normalized = TextTools.formatGenderLabel(value);
    if (normalized.isEmpty || normalized == value) return;
    controller.value = controller.value.copyWith(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
      composing: TextRange.empty,
    );
  }

  Widget _buildCheckboxSection() {
    final titleStyle = Theme.of(context).textTheme.titleSmall ??
        const TextStyle(fontWeight: FontWeight.bold);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Potvrzení',
          style: titleStyle,
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _bezinfekcnost = !_bezinfekcnost),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        key: const Key('ParticipantRegistrationForm_bezinfekcnost_checkbox'),
                        value: _bezinfekcnost,
                        onChanged: (bool? value) {
                          setState(() {
                            _bezinfekcnost = value ?? false;
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          'Má bezinfekčnost',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _zpusobilost = !_zpusobilost),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        key: const Key('ParticipantRegistrationForm_zpusobilost_checkbox'),
                        value: _zpusobilost,
                        onChanged: (bool? value) {
                          setState(() {
                            _zpusobilost = value ?? false;
                          });
                        },
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          'Má potvrzení o způsobilosti',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Build the restrictions and medications section with responsive layout.
  /// [isNarrow] and [isBounded] are calculated once at root LayoutBuilder level.
  Widget _buildRestrictionsSection({
    required bool isNarrow,
    required bool isBounded,
  }) {
    final widgets = [
      RestrictionsWidget(
        logic: _omezeniLogic,
        participantId: widget.osoba?.id,
        isBounded: isBounded,
      ),
      RestrictionsWidget(
        logic: _lekLogic,
        participantId: widget.osoba?.id,
        isBounded: isBounded,
      ),
    ];

    if (isNarrow) {
      // Mobile: Stack vertically
      // In bounded mode, wrap in Expanded for each widget to share space
      if (isBounded) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: widgets[0]),
            SizedBox(height: AppSpacing.s),
            Expanded(child: widgets[1]),
          ],
        );
      }
      // In scroll mode: min sizing
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widgets[0],
          SizedBox(height: AppSpacing.s),
          widgets[1],
        ],
      );
    }

    // Desktop/Tablet: Side by side
    // In bounded mode: stretch to fill height
    // In scroll mode: align to start
    return Row(
      crossAxisAlignment:
          isBounded ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      children: [
        Expanded(child: widgets[0]),
        AppSpacing.buttonGap,
        Expanded(child: widgets[1]),
      ],
    );
  }
}

class ParticipantRegistrationPage extends StatefulWidget {
  const ParticipantRegistrationPage({super.key});

  @override
  State<ParticipantRegistrationPage> createState() =>
      _ParticipantRegistrationPageState();
}

class _ParticipantRegistrationPageState
    extends State<ParticipantRegistrationPage> {
  final GlobalKey<ParticipantRegistrationFormState> _formKey =
      GlobalKey<ParticipantRegistrationFormState>();

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final hasChanges = _formKey.currentState?.hasUnsavedChanges ?? false;
        if (!hasChanges) {
          if (context.mounted) {
            Navigator.of(context).pop();
          }
          return;
        }
        final discard = await IntakeDialogs.showDiscardConfirmationDialog(
          context,
          title: 'Neuložené změny',
          content: 'Máte neuložené změny. Opravdu chcete odejít?',
          confirmLabel: 'Odejít',
        );
        if (discard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: canPop
              ? IconButton(
                  key: const Key('ParticipantRegistrationPage_back_button'),
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Zpět',
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null,
          title: const Text('Registrace Účastníka'),
          actions: [
            IconButton(
              key: const Key('ParticipantRegistrationPage_refresh_button'),
              icon: const Icon(Icons.refresh),
              tooltip: 'Vymazat formulář',
              onPressed: () {
                _formKey.currentState?.clearFields();
                _formKey.currentState?.setState(() {});
              },
            ),
          ],
        ),
        drawer: canPop ? null : const AppDrawer(),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.contentMaxWidth,
            ),
            child: ParticipantRegistrationForm(
              key: _formKey,
              enableStickyFooter: true,
              contentPadding: AppSpacing.screenPadding,
              scrollViewKey: const Key('ParticipantRegistrationPage_scrollable'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              footer: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.m),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FilledButton(
                    key: const Key('ParticipantRegistrationPage_submit_button'),
                    onPressed: () => _formKey.currentState?._submitForm(),
                    child: const Text('Registrovat'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
