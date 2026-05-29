import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

class ParticipantService {
  DatabaseInterface get _db => DatabaseWrapper.getDatabase();

  Future<List<MemoryZaznam>> getParticipantRecords(int participantId) async {
    return await _db.getRecordsByParticipantID(participantId);
  }
}

