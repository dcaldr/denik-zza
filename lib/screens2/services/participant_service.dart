import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

class ParticipantService {
  final DatabaseInterface _db;

  ParticipantService({DatabaseInterface? db})
      : _db = db ?? DatabaseWrapper.getDatabase();

  /// Fetches all participants for the active current event.
  Future<List<MemoryOsoba>> getParticipantsByCurrentEvent() async {
    return await _db.getParticipantsByCurrentEvent();
  }

  /// Fetches a single participant by ID.
  Future<MemoryOsoba> getParticipantById(int id) async {
    return await _db.getOsobaById(id);
  }

  /// Watches participants for the active current event as a reactive stream.
  Stream<List<MemoryOsoba>> watchParticipantsByCurrentEvent() {
    return _db.watchParticipantsByCurrentEvent();
  }

  /// Updates participant details in the database.
  Future<int> updateParticipant(MemoryOsoba participant) async {
    return await _db.updateParticipant(osoba: participant);
  }

  Future<List<MemoryZaznam>> getParticipantRecords(int participantId) async {
    final records = await _db.getRecordsByParticipantID(participantId);
    return records..sort((a, b) {
      final aTime = a.casZaznamu;
      final bTime = b.casZaznamu;
      if (aTime != null && bTime != null) {
        final cmp = bTime.compareTo(aTime);
        if (cmp != 0) return cmp;
      } else if (aTime == null && bTime != null) {
        return 1;
      } else if (aTime != null && bTime == null) {
        return -1;
      }
      return b.idZaznamu.compareTo(a.idZaznamu);
    });
  }

  Future<List<MemoryOmezeni>> getParticipantOmezeni(int participantId) async {
    return await _db.getOmezeniByParticipantID(participantId);
  }

  Future<List<MemoryLek>> getParticipantLeky(int participantId) async {
    return await _db.getLekyByParticipantID(participantId);
  }
}
