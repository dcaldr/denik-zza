import 'package:flutter/material.dart';
import 'package:denik_zza/design_system/widgets/center_toast.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/widgets/intake_bottom_row.dart';
import 'package:denik_zza/screens2/widgets/intake_main_content.dart';
import 'package:denik_zza/screens2/widgets/intake_person_row.dart';
import 'package:denik_zza/screens2/widgets/intake/intake_dialogs.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/screens2/controllers/intake_controller.dart';
import 'package:denik_zza/screens2/services/event_service.dart';
import 'package:denik_zza/utils/app_logger.dart';

/// Improved IntakeForm widget using IntakeController for business logic.
///
/// Responsibilities:
/// - Provides app shell (Scaffold, AppBar, AppDrawer, PopScope).
/// - Coordinates [IntakeController] lifecycle and save operations.
/// - Presents user feedback toasts for successful arrival check-ins or data saves.
class NewIntakeFormImproved extends StatefulWidget {
  const NewIntakeFormImproved({super.key});

  @override
  State<NewIntakeFormImproved> createState() => _NewIntakeFormImprovedState();
}

class _NewIntakeFormImprovedState extends State<NewIntakeFormImproved> {
  late final IntakeController _controller;
  final GlobalKey<ParticipantRegistrationFormState> _participantFormKey =
      GlobalKey<ParticipantRegistrationFormState>();

  Key _personAutocompleteKey = UniqueKey();
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller = IntakeController();
    _controller.addListener(_onControllerStateChanged);
    _initializeController();
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerStateChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerStateChanged() {
    if (!mounted) return;
    setState(() {
      if (_controller.isNewPerson &&
          _controller.selectedPerson != null &&
          _controller.selectedPerson!.jmeno.isEmpty &&
          _controller.selectedPerson!.prijmeni.isEmpty) {
        _personAutocompleteKey = UniqueKey();
      }
    });
  }

  void _showError(String message) {
    if (!mounted) return;
    CenterToast.show(
      context,
      message,
      icon: Icons.error_outline,
      iconColor: Colors.red.shade600,
    );
  }

  Future<void> _initializeController() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e, st) {
      AppLogger.l.e('Intake init failed', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showError('Nepodařilo se načíst data pro intake.');
    }
  }

  ParticipantRegistrationForm _createParticipantForm({int? columnsOverride}) {
    return ParticipantRegistrationForm(
      key: _participantFormKey,
      osoba: _controller.selectedPerson,
      onValidate: (validate) => _controller.setValidationFunction(validate),
      onOsobaEdited: (osoba) => _controller.updatePersonData(osoba),
      onRefresh: _refreshPage,
      enableStickyFooter: true,
      columnsOverride: columnsOverride,
      omezeniLogic: _controller.omezeniLogic,
      lekLogic: _controller.lekLogic,
    );
  }

  void _refreshPage() {
    _controller.reset();
    _personAutocompleteKey = UniqueKey();
  }

  Future<void> _onPersonSelected(MemoryOsoba person) async {
    final formHasChanges =
        _participantFormKey.currentState?.hasUnsavedChanges ?? false;
    final controllerHasChanges = _controller.hasUnsavedChanges;

    if (formHasChanges || controllerHasChanges) {
      final discard = await IntakeDialogs.showDiscardConfirmationDialog(
        context,
        title: 'Přepnout účastníka?',
        content: 'Změnou účastníka se ztratí neuložené změny ve formuláři. Chcete pokračovat?',
        confirmLabel: 'Přepnout účastníka',
      );
      if (!discard) {
        if (mounted) {
          setState(() {
            _personAutocompleteKey = UniqueKey();
          });
        }
        return;
      }
    }
    try {
      await _controller.selectPerson(person);
    } catch (e, st) {
      AppLogger.l.w('Selecting participant in intake failed', error: e, stackTrace: st);
      _showError('Nepodařilo se vybrat účastníka.');
    }
  }

  void _onFileUploaded(String newFilePath) {
    _controller.uploadFile(newFilePath);
    if (newFilePath.isNotEmpty) {
      _participantFormKey.currentState?.setZpusobilostCheckbox(true);
    }
  }

  Future<void> _handleSave(bool? markAsArrived) async {
    if (_isSaving || _controller.isSaving) return;
    _isSaving = true;
    try {
      final currentEventId =
          await EventService().getCurrentEventId();
      if (!mounted) return;
      if (currentEventId == null) {
        _showError('Nejprve vytvořte akci');
        return;
      }

      // Extract form data first so it can populate selectedPerson if null
      // (e.g. after cancel+refill where reset() nulls the controller).
      final formData = _participantFormKey.currentState?.createMemoryOsoba();
      if (formData != null) {
        _controller.updatePersonData(formData);
      }

      if (_controller.selectedPerson == null) {
        _showError('Vyberte účastníka');
        return;
      }

      final participantName = _controller.selectedPerson != null
          ? '${_controller.selectedPerson!.jmeno} ${_controller.selectedPerson!.prijmeni}'.trim()
          : 'Účastník';
      final isFemale =
          _controller.selectedPerson?.pohlavi == MemoryOsoba.POHLAVI_ZENA;

      final success = await _controller.saveData(markAsArrived);
      if (!mounted) return;

      final String message;
      final IconData icon;
      final Color iconColor;
      if (success) {
        if (markAsArrived == true) {
          message = '$participantName ${isFemale ? 'přišla' : 'přišel'}';
          icon = Icons.check_circle;
          iconColor = Colors.green.shade600;
        } else if (markAsArrived == false) {
          message =
              '$participantName ${isFemale ? 'označena jako nepřišla' : 'označen jako nepřišel'}';
          icon = Icons.info_outline;
          iconColor = Colors.orange.shade600;
        } else {
          message = '$participantName ${isFemale ? 'uložena' : 'uložen'}';
          icon = Icons.save;
          iconColor = Colors.blue.shade600;
        }
      } else {
        message = '$participantName ${isFemale ? 'neuložena' : 'neuložen'}';
        icon = Icons.error_outline;
        iconColor = Colors.red.shade600;
      }
      CenterToast.show(context, message, icon: icon, iconColor: iconColor);
    } finally {
      if (mounted) {
        _isSaving = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final formWidget = _createParticipantForm(
      columnsOverride: width >= 1200 ? 3 : null,
    );

    final personRow = ListenableBuilder(
      listenable: _controller,
      builder: (context, child) {
        return IntakePersonRow(
          key: _personAutocompleteKey,
          onPersonSelected: _onPersonSelected,
          onRefresh: _refreshPage,
          selectedPerson: _controller.selectedPerson,
          availablePersons: _controller.availablePersons,
          arrivedCount: _controller.arrivedParticipantsCount,
          totalCount: _controller.totalParticipantsCount,
        );
      },
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final formHasChanges =
            _participantFormKey.currentState?.hasUnsavedChanges ?? false;
        final hasChanges = formHasChanges || _controller.hasUnsavedChanges;
        if (!hasChanges) {
          if (context.mounted) {
            Navigator.of(context).pop();
          }
          return;
        }
        final shouldPop = await IntakeDialogs.showDiscardConfirmationDialog(
          context,
          title: 'Neuložené změny',
          content: 'Máte neuložené změny. Opravdu chcete odejít?',
          confirmLabel: 'Odejít',
        );
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Příjímací formulář', key: Key('IntakeForm_title_text')),
        ),
        drawer: const AppDrawer(),
        body: _isLoading
            ? const Center(
                key: Key('IntakeForm_loading'),
                child: CircularProgressIndicator(),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1600),
                  child: Column(
                    children: [
                      Expanded(
                        child: IntakeMainContent(
                          selectedPerson: _controller.selectedPerson,
                          onFileUploaded: _onFileUploaded,
                          participantRegistrationForm: formWidget,
                          personRow: personRow,
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: IntakeBottomRow(
                          selectedPerson: _controller.selectedPerson,
                          handleSave: _handleSave,
                          onCancel: _refreshPage,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
