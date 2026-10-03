import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/input/file_manager.dart';

/// Domain service for managing event persistence and directory synchronization.
class EventService {
  final DatabaseInterface _db;

  EventService({DatabaseInterface? db})
      : _db = db ?? DatabaseWrapper.getDatabase();

  /// Retrieves all events from the database.
  Future<List<MemoryAction>> getAllEvents() => _db.getAllZzaActions();

  /// Retrieves the currently active event, if one is set.
  Future<MemoryAction?> getCurrentAction() => _db.getCurrentAction();

  /// Retrieves the ID of the currently active event, or null.
  Future<int?> getCurrentEventId() => _db.getCurrentEventID();

  /// Updates the current active event ID and synchronizes FileManager.eventDir.
  Future<void> setCurrentEvent(int? eventId) => _db.updateCurrentEvent(eventId);

  /// Adds a new event to the database.
  Future<bool> addEvent(MemoryAction action) => _db.addEvent(action);

  /// Updates an existing event.
  Future<int> updateEvent(MemoryAction action) =>
      _db.updateEvent(action: action);

  /// Returns the number of participants registered in the given event.
  Future<int> getParticipantCount(int eventId) =>
      _db.getParticipantCountInAction(eventId);

  /// Returns all participants registered in the given event.
  Future<List<MemoryOsoba>> getParticipantsForEvent(int eventId) =>
      _db.getParticipantsByEvent(eventId);

  /// Updates the action's directory path and synchronizes FileManager if it is the current event.
  Future<void> updateEventAndSyncFolder(
      MemoryAction action, String newPath) async {
    action.domovskyAdresarPath = newPath;
    await _db.updateEvent(action: action);
    final currentId = await _db.getCurrentEventID();
    if (currentId == action.idAkce) {
      await FileManager().changeEvent(newPath);
    }
  }

  /// Adds a new event and returns the inserted event matching the input data.
  Future<MemoryAction?> createEvent(MemoryAction action) async {
    final success = await _db.addEvent(action);
    if (!success) return null;
    final allActions = await _db.getAllZzaActions();
    if (allActions.isEmpty) return null;
    return allActions.reversed.firstWhere(
      (a) => a.nadpis == action.nadpis && a.odkdy == action.odkdy,
      orElse: () => allActions.last,
    );
  }
}
