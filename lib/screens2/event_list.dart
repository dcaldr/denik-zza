import 'package:denik_zza/screens2/event_registration_form.dart';
import 'package:denik_zza/screens2/widgets/app_drawer.dart';
import 'package:denik_zza/screens2/widgets/event_list_constants.dart';
import 'package:denik_zza/design_system/tokens/app_spacing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:denik_zza/screens2/event_detail.dart';
import 'package:denik_zza/shared/navigation/app_route_observer.dart';
import 'package:denik_zza/shared/navigation/named_page_route.dart';
import 'package:intl/intl.dart';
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
      final skipChangelog = await database.getSkipChangelog();
      if (skipChangelog) return;

      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;
      final lastVersion = await database.getLastVersion();

      if (!mounted) return;

      if (lastVersion != currentVersion) {
        final changelogContent = await rootBundle.loadString('CHANGELOG.md');
        if (!mounted) return;

        await showChangelogDialog(
          context: context,
          changelogMarkdown: changelogContent,
          lastVersion: lastVersion,
        );
        await database.recordVersionRun(currentVersion);
      }
    } catch (e, st) {
      AppLogger.l.e('[EventList] Changelog check failed',
          error: e, stackTrace: st);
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
    return AppBar(
      title: Text(EventListConstants.title,
          key: const Key('EventList_title'),
          style: EventListConstants.titleStyle),
      actions: <Widget>[
        IconButton(
          key: const Key('EventList_add_button'),
          icon: const Icon(Icons.add),
          onPressed: () => _navigateToEventRegistration(context),
        ),
        const IconButton(
            icon: Icon(Icons.search),
            onPressed: null), // Placeholder for future search functionality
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
            onPressed: () => _navigateToEventRegistration(context),
          );
        } else {
          return Padding(
            padding: AppSpacing.screenPadding,
            child: ListView.builder(
              itemCount: snapshot.data!.length,
              itemBuilder: (context, index) =>
                  _buildActionItem(context, snapshot.data![index]),
            ),
          );
        }
      },
    );
  }

  Future<void> _handlePinnedChanged(MemoryAction event) async {
    if (event.idAkce == _currentEventID) {
      await database.updateCurrentEvent(null);
    } else {
      await database.updateCurrentEvent(event.idAkce);
    }

    if (!mounted) return;
    _refreshData();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text(EventListConstants.pinChangedMessage),
    ));
  }

  Widget _buildActionItem(BuildContext context, MemoryAction action) {
    final dateFormat = DateFormat('dd.MM.yyyy', 'cs_CZ');
    return FutureBuilder<int>(
      future: database.getParticipantCountInAction(action.idAkce ?? -1),
      builder: (context, participantSnapshot) {
        if (participantSnapshot.connectionState == ConnectionState.waiting) {
          return const CircularProgressIndicator();
        } else if (participantSnapshot.hasError) {
          return Text('Error: ${participantSnapshot.error}',
              style: EventListConstants.errorTextStyle);
        } else {
          return ListTile(
            key: Key('EventList_select_action_${action.idAkce}'),
            title: Text(action.nadpis,
                style: EventListConstants.eventTitleStyle),
            subtitle: Text(
                '${dateFormat.format(action.odkdy)} - ${dateFormat.format(action.dokdy)}',
                style: EventListConstants.eventSubtitleStyle),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(participantSnapshot.data.toString(),
                    style: EventListConstants.participantCountStyle),
                const Icon(Icons.people),
                IconButton(
                  icon: Icon(action.idAkce == _currentEventID
                      ? Icons.push_pin
                      : Icons.push_pin_outlined),
                  onPressed: () => _handlePinnedChanged(action),
                ),
              ],
            ),
            onTap: () => _navigateToActionDetail(context, action),
          );
        }
      },
    );
  }

  void _navigateToEventRegistration(BuildContext context) {
    Navigator.push(context,
        NamedPageRoute(routeName: 'EventRegistrationFormScreen', builder: (context) => const EventRegistrationForm()));
  }

  void _navigateToActionDetail(BuildContext context, MemoryAction action) {
    Navigator.push(
      context,
      NamedPageRoute(routeName: 'ActionDetailScreen', builder: (context) => ActionDetail(action: action)),
    );
  }
}
