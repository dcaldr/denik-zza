import 'package:flutter/material.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_form_fields.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_info.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_header_section.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_history_section.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_action_buttons.dart';

class NewRecordBodyLayout extends StatelessWidget {
  final bool isCompact;
  final bool isNarrow;
  final bool shouldUsePageScroll;
  final double spacing;
  final String participantSubtitle;
  final bool hasParticipant;
  final bool hasUnsavedChanges;
  final bool showBirthdateInfo;
  final bool isParticipantSelected;
  final List<MemoryOsoba> availableParticipants;
  final List<MemoryOmezeni> omezeniList;
  final List<MemoryLek> lekyList;
  final MemoryOsoba? selectedParticipant;
  final int recordCount;
  final int refreshCounter;
  final GlobalKey headerKey;
  final GlobalKey historyHeaderKey;
  final GlobalKey formContainerKey;
  final GlobalKey<FormState> formKey;
  final TextEditingController titleController;
  final TextEditingController temperatureController;
  final TextEditingController descriptionController;
  final TextEditingController poznamkaController;
  final String dateTimeLabel;
  final VoidCallback? onSelectDateTime;
  final bool showDateTimeReset;
  final VoidCallback? onResetDateTime;
  final VoidCallback? onPrintFull;
  final VoidCallback? onPrintAppend;
  final Widget? zpusobilostButton;
  final VoidCallback? onShowPoznamka;
  final FormFieldValidator<String>? titleValidator;
  final FormFieldValidator<String>? temperatureValidator;
  final FormFieldValidator<String>? descriptionValidator;
  final VoidCallback onRefresh;
  final ValueChanged<MemoryOsoba> onParticipantSelected;
  final ValueChanged<MemoryOsoba>? onParticipantTapped;
  final VoidCallback onBirthdateInfo;
  final ValueChanged<int> onRecordsLoaded;
  final bool isSaving;
  final VoidCallback? onSave;
  final VoidCallback? onCancel;
  final FocusNode? searchFocusNode;

  const NewRecordBodyLayout({
    super.key,
    required this.isCompact,
    required this.isNarrow,
    required this.shouldUsePageScroll,
    required this.spacing,
    required this.participantSubtitle,
    required this.hasParticipant,
    required this.hasUnsavedChanges,
    required this.showBirthdateInfo,
    required this.isParticipantSelected,
    required this.availableParticipants,
    required this.omezeniList,
    required this.lekyList,
    required this.selectedParticipant,
    required this.recordCount,
    required this.refreshCounter,
    required this.headerKey,
    required this.historyHeaderKey,
    required this.formContainerKey,
    required this.formKey,
    required this.titleController,
    required this.temperatureController,
    required this.descriptionController,
    required this.poznamkaController,
    required this.dateTimeLabel,
    required this.onSelectDateTime,
    required this.showDateTimeReset,
    required this.onResetDateTime,
    required this.onPrintFull,
    required this.onPrintAppend,
    required this.zpusobilostButton,
    required this.onShowPoznamka,
    required this.titleValidator,
    required this.temperatureValidator,
    required this.descriptionValidator,
    required this.onRefresh,
    required this.onParticipantSelected,
    this.onParticipantTapped,
    required this.onBirthdateInfo,
    required this.onRecordsLoaded,
    required this.isSaving,
    required this.onSave,
    required this.onCancel,
    this.searchFocusNode,
  });

  @override
  Widget build(BuildContext context) {
    final formFields = NewRecordFormFields(
      isCompact: isCompact,
      isNarrow: isNarrow,
      isParticipantSelected: isParticipantSelected,
      titleController: titleController,
      temperatureController: temperatureController,
      descriptionController: descriptionController,
      poznamkaController: poznamkaController,
      dateTimeLabel: dateTimeLabel,
      onSelectDateTime: onSelectDateTime,
      showDateTimeReset: showDateTimeReset,
      onResetDateTime: onResetDateTime,
      onPrintFull: onPrintFull,
      onPrintAppend: onPrintAppend,
      zpusobilostButton: zpusobilostButton,
      onShowPoznamka: onShowPoznamka,
      titleValidator: titleValidator,
      temperatureValidator: temperatureValidator,
      descriptionValidator: descriptionValidator,
    );

    final healthInfo = hasParticipant
        ? NewRecordHealthInfo(
            isNarrow: isNarrow,
            omezeniList: omezeniList,
            lekyList: lekyList,
          )
        : null;

    final headerSection = NewRecordHeaderSection(
      isCompact: isCompact,
      isNarrow: isNarrow,
      hasParticipant: hasParticipant,
      hasUnsavedChanges: hasUnsavedChanges,
      participantTitle: 'Účastník',
      participantSubtitle: participantSubtitle,
      showBirthdateInfo: showBirthdateInfo,
      onBirthdateInfo: onBirthdateInfo,
      healthInfo: healthInfo,
      availableParticipants: availableParticipants,
      onParticipantSelected: onParticipantSelected,
      selectedParticipant: selectedParticipant,
      onParticipantTapped: onParticipantTapped,
      onRefresh: onRefresh,
      headerKey: headerKey,
      searchFocusNode: searchFocusNode,
    );

    final historySection = NewRecordHistorySection(
      isCompact: isCompact,
      isExpanded: !shouldUsePageScroll,
      recordCount: recordCount,
      historyHeaderKey: historyHeaderKey,
      selectedParticipant: selectedParticipant,
      refreshCounter: refreshCounter,
      onRecordsLoaded: onRecordsLoaded,
      physics: isNarrow
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
    );

    final formSection = SizedBox(
      key: formContainerKey,
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            formFields,
          ],
        ),
      ),
    );

    if (shouldUsePageScroll) {
      return Padding(
        padding: AppSpacing.screenPadding,
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              headerSection,
              SizedBox(height: spacing),
              historySection,
              SizedBox(height: spacing),
              formSection,
              if (isNarrow) ...[
                SizedBox(height: spacing),
                SafeArea(
                  top: false,
                  child: NewRecordActionButtons(
                    isCompact: isCompact,
                    isNarrow: true,
                    isSaving: isSaving,
                    onSave: onSave,
                    onCancel: onCancel,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // Desktop flex mode: history takes space for ~3-4 records minimum (even when empty/few items)
    // and grows as needed when more records exist until hitting available screen space (no page scroll).
    final minHistoryHeight = AppBreakpoints.getListHeight(
      context,
      itemCount: 3,
      peekRatio: 0.5,
      dense: true,
    );

    return Padding(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerSection,
          SizedBox(height: spacing),
          Flexible(
            fit: FlexFit.loose,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHistoryHeight),
              child: historySection,
            ),
          ),
          SizedBox(height: spacing),
          formSection,
        ],
      ),
    );
  }
}
