import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/screens2/services/event_service.dart';
import 'package:denik_zza/screens2/widgets/event_list_constants.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// List item widget representing an event in the EventList screen.
class EventListItem extends StatelessWidget {
  final MemoryAction action;
  final bool isPinned;
  final EventService _eventService;
  final VoidCallback onPinToggled;
  final VoidCallback onTap;

  EventListItem({
    super.key,
    required this.action,
    required this.isPinned,
    EventService? eventService,
    required this.onPinToggled,
    required this.onTap,
  }) : _eventService = eventService ?? EventService();

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd.MM.yyyy', 'cs_CZ');
    return FutureBuilder<int>(
      future: _eventService.getParticipantCount(action.idAkce ?? -1),
      builder: (context, participantSnapshot) {
        if (participantSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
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
                  icon: Icon(isPinned ? Icons.push_pin : Icons.push_pin_outlined),
                  onPressed: onPinToggled,
                ),
              ],
            ),
            onTap: onTap,
          );
        }
      },
    );
  }
}
