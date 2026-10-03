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

  Future<List<MemoryZaznam>> getParticipantRecords(int participantId) async {
    return await _db.getRecordsByParticipantID(participantId);
  }

  Future<List<MemoryOmezeni>> getParticipantOmezeni(int participantId) async {
    return await _db.getOmezeniByParticipantID(participantId);
  }

  Future<List<MemoryLek>> getParticipantLeky(int participantId) async {
    return await _db.getLekyByParticipantID(participantId);
  }
}
