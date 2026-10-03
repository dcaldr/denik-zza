import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

/// Enhanced service for managing medical records
/// Provides more functionality than the basic version
class RecordService {
  final DatabaseInterface _db;

  RecordService({DatabaseInterface? db})
      : _db = db ?? DatabaseWrapper.getDatabase();

  /// Add a new medical record
  Future<void> addRecord(MemoryZaznam record) async {
    await _db.addZaznam(record);
  }

  /// Atomically add a record and optionally update participant's note if changed.
  Future<void> addRecordWithParticipantNote({
    required MemoryZaznam record,
    required int participantId,
    String? currentNote,
    String? newNote,
  }) async {
    await _db.transaction(() async {
      await _db.addZaznam(record);
      if (newNote != null && currentNote != newNote.trim()) {
        final updateResult = await _db.setNoteValue(
          participantId,
          newNote.trim(),
        );
        if (!updateResult) {
          throw Exception('Failed to update participant note in transaction');
        }
      }
    });
  }

  /// Get all records for a specific participant
  Future<List<MemoryZaznam>> getRecordsByParticipant(int participantId) async {
    return await _db.getRecordsByParticipantID(participantId);
  }

  /// Validate record data before saving
  static String? validateRecord({
    required String title,
    required String description,
  }) {
    if (title.trim().isEmpty) {
      return 'Název je povinný';
    }

    if (title.length > 200) {
      return 'Název nesmí být delší než 200 znaků';
    }

    if (description.length > 1024) {
      return 'Popis nesmí být delší než 1024 znaků';
    }

    return null; // No validation errors
  }
}
