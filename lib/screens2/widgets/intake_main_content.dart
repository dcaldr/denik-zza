import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/input/file_manager.dart';
import '../participant_registration_form.dart';
import 'file_viewer_logic.dart';
import 'file_viewer_screen_widget.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_breakpoints.dart';
import 'intake/intake_mobile_view.dart';
import 'intake/intake_desktop_view.dart';

/// Coordinator widget for the intake screen main content area.
///
/// Responsibilities:
/// - Manages controllers for scrolling and mobile pagination.
/// - Caches document bytes to prevent reloading during layout/orientation changes.
/// - Delegates rendering to [IntakeMobileView] (on mobile) or [IntakeDesktopView] (on desktop/tablet).
class IntakeMainContent extends StatefulWidget {
  final MemoryOsoba? selectedPerson;
  final Function(String) onFileUploaded;
  final ParticipantRegistrationForm participantRegistrationForm;
  final Widget personRow;

  const IntakeMainContent({
    super.key,
    required this.selectedPerson,
    required this.onFileUploaded,
    required this.participantRegistrationForm,
    required this.personRow,
  });

  @override
  State<IntakeMainContent> createState() => _IntakeMainContentState();
}

class _IntakeMainContentState extends State<IntakeMainContent> {
  final ScrollController _formScrollController = ScrollController();
  final PageController _pageController = PageController();

  String? _cachedFilePath;
  Uint8List? _cachedFileBytes;

  bool get _hasUploadedFile {
    final p = widget.selectedPerson?.potvrzeniPath;
    return p != null && p.isNotEmpty;
  }

  String? _buildFullFilePath() {
    if (!_hasUploadedFile) return null;
    final p = widget.selectedPerson!.potvrzeniPath!;
    return FileManager().resolveEventFilePath('zpusobilosti', p);
  }

  @override
  void initState() {
    super.initState();
    _pageController.addListener(_onPageChanged);
  }

  void _onPageChanged() {
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    _pageController.removeListener(_onPageChanged);
    _formScrollController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _handleBytesLoaded(Uint8List bytes, String forPath) {
    final currentPath = _buildFullFilePath();
    if (forPath == currentPath && mounted) {
      setState(() {
        _cachedFilePath = forPath;
        _cachedFileBytes = bytes;
      });
    }
  }

  Widget _buildFileViewer() {
    final currentPath = _buildFullFilePath();

    if (currentPath != null) {
      Uint8List? bytesToUse;
      if (_cachedFilePath == currentPath) {
        bytesToUse = _cachedFileBytes;
      } else {
        _cachedFilePath = null;
        _cachedFileBytes = null;
      }

      return FileViewerScreen(
        initialFilePath: currentPath,
        cachedBytes: bytesToUse,
        onBytesLoaded: _handleBytesLoaded,
        onReset: () => widget.onFileUploaded(''),
      );
    } else {
      return FileViewerLogic(onFileUploaded: widget.onFileUploaded);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacing.screenPadding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = AppBreakpoints.isMobile(constraints.maxWidth);
          final fileViewer = _buildFileViewer();

          if (isNarrow) {
            return IntakeMobileView(
              pageController: _pageController,
              personRow: widget.personRow,
              formWidget: widget.participantRegistrationForm,
              fileViewerWidget: fileViewer,
              hasUploadedFile: _hasUploadedFile,
            );
          }

          return IntakeDesktopView(
            personRow: widget.personRow,
            formWidget: widget.participantRegistrationForm,
            fileViewerWidget: fileViewer,
            constraints: constraints,
            formScrollController: _formScrollController,
          );
        },
      ),
    );
  }
}
