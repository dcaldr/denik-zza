import 'package:flutter/material.dart';

import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/widgets/adaptive_fit_or_scroll.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_form_fields.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_health_info.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_header_section.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_history_section.dart';
import 'package:denik_zza/screens2/new_record/widgets/new_record_action_buttons.dart';

class NewRecordBodyLayout extends StatelessWidget {
  final bool isNarrow;
  final bool showInlineActionButtons;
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
    required this.isNarrow,
    this.showInlineActionButtons = false,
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
      isCompact: isNarrow,
      isExpanded: !isNarrow,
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

    if (isNarrow) {
      return SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            headerSection,
            SizedBox(height: spacing),
            historySection,
            SizedBox(height: spacing),
            formSection,
            if (showInlineActionButtons) ...[
              SizedBox(height: spacing),
              SafeArea(
                top: false,
                child: NewRecordActionButtons(
                  isNarrow: true,
                  isSaving: isSaving,
                  onSave: onSave,
                  onCancel: onCancel,
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Desktop single-tree 1-pass layout: fits header + history + form in the
    // viewport without page scrolling whenever history has room for its header
    // plus at least ~1.25 dense rows; seamlessly scrolls only the excess on
    // tight windows or high textScaleFactor without losing TextField focus.
    final textScaler = MediaQuery.textScalerOf(context);
    final minHistoryHeight = textScaler.scale(12.0) +
        AppSpacing.l +
        AppBreakpoints.getListHeight(
          context,
          itemCount: 1,
          peekRatio: 0.25,
          dense: true,
        );

    return AdaptiveFitOrScroll(
      top: headerSection,
      middle: historySection,
      bottom: formSection,
      minMiddleHeight: minHistoryHeight,
      middleFit: FlexFit.loose,
      spacing: spacing,
      padding: AppSpacing.screenPadding,
    );
  }
}
