import 'dart:io';

import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:denik_zza/design_system/tokens/app_typography.dart';
import 'package:denik_zza/design_system/widgets/empty_state_card.dart';
import 'package:denik_zza/input/file_manager.dart';
import 'package:denik_zza/screens2/csv/import_screen.dart';
import 'package:denik_zza/screens2/event_registration_form.dart';
import 'package:denik_zza/screens2/participant_registration_form.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/widgets/event_detail_header.dart';
import 'package:denik_zza/screens2/widgets/event_participant_search_bar.dart';
import 'package:denik_zza/screens2/widgets/missing_folder_warning_card.dart';
import 'package:denik_zza/screens2/widgets/participant_list_item.dart';
import 'package:denik_zza/shared/navigation/app_route_observer.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';
import 'package:denik_zza/services/csv_import_service.dart';
import 'package:denik_zza/services/system/system_interface.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

/// Screen displaying event details, participant list, and folder management.
class ActionDetail extends StatefulWidget {
  final MemoryAction action;

  const ActionDetail({super.key, required this.action});

  @override
  State<ActionDetail> createState() => _ActionDetailState();
}

class _ActionDetailState extends State<ActionDetail> with RouteAware {
  late final DatabaseInterface _database;
  final Logger _logger = AppLogger.l;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';

  late MemoryAction _currentAction;
  List<MemoryOsoba> _allParticipants = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _database = DatabaseWrapper.getDatabase();
    _currentAction = widget.action;
    _loadParticipants();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  void didPopNext() {
    _refreshEvent();
  }

  Future<void> _refreshEvent() async {
    try {
      final actions = await _database.getAllZzaActions();
      final updated = actions.cast<MemoryAction?>().firstWhere(
        (a) => a?.idAkce == _currentAction.idAkce, orElse: () => null,
      );
      if (updated != null && mounted) setState(() => _currentAction = updated);
    } catch (e) {
      _logger.w('Failed to reload action details: $e');
    }
    _loadParticipants();
  }

  Future<void> _loadParticipants() async {
    try {
      final participants = await _database.getParticipantsByEvent(_currentAction.idAkce!);
      if (!mounted) return;
      setState(() {
        _allParticipants = participants;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      _logger.e('Chyba při načítání účastníků akce', error: e);
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  bool get _isFolderMissing {
    final folderPath = _currentAction.domovskyAdresarPath;
    if (folderPath == null || folderPath.trim().isEmpty) return false;
    return !Directory(folderPath).existsSync();
  }

  Future<void> _pickAndSetFolder() async {
    final picked = await SystemInterface.instance.getDirectoryPath(dialogTitle: 'Vyberte složku akce');
    if (picked != null) await _updateActionFolder(picked);
  }

  Future<void> _recreateDefaultFolder() async {
    final created = await FileManager().createNewEventDataDir(_currentAction.nadpis);
    if (created != null) await _updateActionFolder(created.path);
  }

  Future<void> _updateActionFolder(String newPath) async {
    _currentAction.domovskyAdresarPath = newPath;
    await _database.updateEvent(action: _currentAction);
    if (await _database.getCurrentEventID() == _currentAction.idAkce) {
      await FileManager().changeEvent(newPath);
    }
    if (mounted) setState(() {});
  }

  List<MemoryOsoba> _filterParticipants(List<MemoryOsoba> participants) {
    if (_searchQuery.trim().isEmpty) return participants;
    return participants.where((p) => p.matchesQuery(_searchQuery)).toList();
  }

  void _navigateToAddParticipant() => Navigator.push(context,
      NamedPageRoute(routeName: 'ParticipantRegistrationPageScreen', builder: (_) => const ParticipantRegistrationPage()));

  Future<void> _navigateToCsvImport() async {
    final result = await Navigator.push<CsvFinalizeResult?>(
      context,
      NamedPageRoute(routeName: 'CsvImportScreen', builder: (_) => const CsvImportScreen()),
    );
    if (result != null && result.savedCount > 0 && mounted) {
      await _loadParticipants();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Úspěšně importováno ${result.savedCount} účastníků.')));
    }
  }

  Future<void> _openEditEvent() async {
    await Navigator.push(context,
        NamedPageRoute(routeName: 'EventRegistrationFormScreen', builder: (_) => EventRegistrationForm(action: _currentAction)));
    _refreshEvent();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text('Detail Akce: ${_currentAction.nadpis}'),
        actions: [
          IconButton(
            key: const Key('EventDetail_editButton'),
            icon: const Icon(Icons.edit),
            onPressed: _openEditEvent,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Chyba: $_error'))
              : SingleChildScrollView(
                  child: Padding(
                    padding: AppSpacing.screenPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EventDetailHeader(
                          action: _currentAction,
                          participantCount: _allParticipants.length,
                        ),
                        if (_isFolderMissing)
                          MissingFolderWarningCard(
                            folderPath: _currentAction.domovskyAdresarPath,
                            onPickFolder: _pickAndSetFolder,
                            onRecreateDefault: _recreateDefaultFolder,
                          ),
                        AppSpacing.smallGap,
                        EventParticipantSearchBar(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onChanged: (value) =>
                              setState(() => _searchQuery = value),
                          onAddParticipant: _navigateToAddParticipant,
                        ),
                        AppSpacing.smallGap,
                        Text(
                          'Účastníci',
                          style: AppTypography.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s),
                        if (_allParticipants.isEmpty && _searchQuery.isEmpty)
                          EmptyStateCard(
                            key: const Key('EventDetail_emptyParticipants'),
                            icon: Icons.people_outline,
                            title: 'Žádní účastníci',
                            subtitle: 'Přidejte účastníky pro tento tábor',
                            actionLabel: 'Přidat ručně', actionIcon: Icons.person_add_outlined,
                            actionKey: const Key('EventDetail_empty_addParticipantButton'),
                            onPressed: _navigateToAddParticipant,
                            secondaryActionLabel: 'Nahrát z CSV', secondaryActionIcon: Icons.file_upload_outlined,
                            secondaryActionKey: const Key('EventDetail_empty_csvImportButton'),
                            onSecondaryPressed: _navigateToCsvImport,
                          )
                        else ...[
                          ..._filterParticipants(_allParticipants).asMap().entries.map(
                                (entry) => ParticipantListItem(
                                  osoba: entry.value,
                                  index: entry.key,
                                ),
                              ),
                          if (_searchQuery.isNotEmpty &&
                              _filterParticipants(_allParticipants).isEmpty)
                            EmptyStateCard(
                              icon: Icons.search_off,
                              title: 'Žádné výsledky pro "$_searchQuery"',
                              subtitle: 'Zkuste změnit hledaný výraz',
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }
}
