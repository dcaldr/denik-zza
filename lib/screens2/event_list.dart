import 'package:denik_zza/screens2/event_registration_form.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/widgets/event_list_constants.dart';
import 'package:denik_zza/screens2/widgets/event_list_item.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:denik_zza/shared/navigation/app_route_observer.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../database/database_interface.dart';
import '../../database/database_wrapper.dart';
import '../../database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/design_system/widgets/empty_state_card.dart';
import 'package:denik_zza/design_system/widgets/changelog_dialog.dart';
import 'package:denik_zza/utils/app_logger.dart';

class EventList extends StatefulWidget {
  const EventList({super.key});

  @override
  State<EventList> createState() => _EventListState();
}

class _EventListState extends State<EventList> with RouteAware {
  late final DatabaseInterface database;
  int? _currentEventID;
  late Future<List<MemoryAction>> _actionsFuture;
  bool _isSearching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    database = DatabaseWrapper.getDatabase();
    _actionsFuture = database.getAllZzaActions();
    _fetchCurrentEventID();
    _checkAndShowChangelog();

    if (DatabaseWrapper.wasCorruptedAndRecovered) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Databáze byla poškozena a musela být obnovena.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 5),
            ),
          );
          DatabaseWrapper.wasCorruptedAndRecovered = false;
        }
      });
    }
  }

  void _fetchCurrentEventID() async {
    _currentEventID = await database.getCurrentEventID();
    if (!mounted) return;
    setState(() {});
  }

  void _checkAndShowChangelog() async {
    try {
      if (await database.getSkipChangelog()) return;
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;
      final lastVersion = await database.getLastVersion();

      if (!mounted) return;

      if (lastVersion == null) {
        // First run on fresh install: record baseline version silently
        await database.recordVersionRun(currentVersion);
        return;
      }

      if (lastVersion != currentVersion) {
        await database.recordVersionRun(currentVersion);
        final changelogContent = await rootBundle.loadString('CHANGELOG.md');
        if (!mounted) return;
        await showChangelogDialog(
          context: context,
          changelogMarkdown: changelogContent,
          lastVersion: lastVersion,
        );
      }
    } catch (e, st) {
      AppLogger.l.e('[EventList] Changelog check failed', error: e, stackTrace: st);
    }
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
    super.dispose();
  }

  @override
  void didPopNext() {
    _refreshData();
  }

  /// Refresh cached data (e.g. after pinning an event)
  void _refreshData() {
    setState(() {
      _actionsFuture = database.getAllZzaActions();
    });
    _fetchCurrentEventID();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(context),
      drawer: const AppDrawer(),
      body: _buildActionList(),
    );
  }

  AppBar _buildAppBar(BuildContext context) {
    if (_isSearching) {
      return AppBar(
        title: TextField(
          key: const Key('EventList_search_field'),
          controller: _searchController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Hledat akci...',
            border: InputBorder.none,
          ),
          onChanged: (value) => setState(() => _searchQuery = value.trim()),
        ),
        actions: [
          IconButton(
            key: const Key('EventList_close_search_button'),
            icon: const Icon(Icons.close),
            onPressed: () {
              setState(() {
                _isSearching = false;
                _searchQuery = '';
                _searchController.clear();
              });
            },
          ),
        ],
      );
    }

    return AppBar(
      title: Text(EventListConstants.title,
          key: const Key('EventList_title'),
          style: EventListConstants.titleStyle),
      actions: <Widget>[
        IconButton(
          key: const Key('EventList_search_button'),
          icon: const Icon(Icons.search),
          tooltip: 'Hledat akci',
          onPressed: () => setState(() => _isSearching = true),
        ),
        IconButton(
          key: const Key('EventList_add_button'),
          icon: const Icon(Icons.add),
          tooltip: 'Vytvořit akci',
          onPressed: () => _navigateToEventRegistration(context),
        ),
      ],
    );
  }

  Widget _buildActionList() {
    return FutureBuilder<List<MemoryAction>>(
      future: _actionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          return Center(
            child: Text('${EventListConstants.errorPrefix}${snapshot.error}',
                style: EventListConstants.errorTextStyle),
          );
        } else if (snapshot.data!.isEmpty) {
          return EmptyStateCard(
            key: const Key('EventList_empty'),
            icon: Icons.event_note,
            title: 'Žádné akce',
            subtitle: 'Vytvořte první akci pro správu účastníků a záznamů',
            actionLabel: 'Vytvořit akci',
            actionKey: const Key('EventList_empty_createActionButton'),
            onPressed: () => _navigateToEventRegistration(context),
          );
        }

        final filteredActions = _searchQuery.isEmpty
            ? snapshot.data!
            : snapshot.data!
                .where((a) =>
                    a.nadpis.toLowerCase().contains(_searchQuery.toLowerCase()))
                .toList();

        if (filteredActions.isEmpty) {
          return EmptyStateCard(
            key: const Key('EventList_search_empty'),
            icon: Icons.search_off,
            title: 'Žádné výsledky pro "$_searchQuery"',
            subtitle: 'Zkuste změnit hledaný výraz',
          );
        }

        return Padding(
          padding: AppSpacing.screenPadding,
          child: ListView.builder(
            itemCount: filteredActions.length,
            itemBuilder: (context, index) {
              final action = filteredActions[index];
              return EventListItem(
                action: action,
                isPinned: action.idAkce == _currentEventID,
                database: database,
                onPinToggled: () => _handlePinnedChanged(action),
                onTap: () => _navigateToActionDetail(context, action),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _handlePinnedChanged(MemoryAction event) async {
    await database.updateCurrentEvent(event.idAkce == _currentEventID ? null : event.idAkce);
    if (!mounted) return;
    _refreshData();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text(EventListConstants.pinChangedMessage),
    ));
  }

  void _navigateToEventRegistration(BuildContext context) => Navigator.push(context,
      NamedPageRoute(routeName: 'EventRegistrationFormScreen', builder: (_) => const EventRegistrationForm()));

  void _navigateToActionDetail(BuildContext context, MemoryAction action) => Navigator.push(
      context, NamedPageRoute(routeName: 'ActionDetailScreen', builder: (_) => ActionDetail(action: action)));
}
