import 'dart:async';
import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/database_wrapper.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/print_ops2/generate_pdf_template.dart';
import 'package:denik_zza/print_ops2/models/person_print_state.dart';
import 'package:denik_zza/print_ops2/print_utils.dart' as import_utils;
import 'package:denik_zza/utils/app_logger.dart';
import 'package:denik_zza/utils/record_sort_utils.dart';

/// Service vrstva pro Tisk Centrum.
/// Nemá žádnou UI logiku, pouze získává data a vrací je dále controlleru.
class PrintCenterService {
  final DatabaseInterface _db;

  /// Constructor injection for testing and DI.
  PrintCenterService({DatabaseInterface? database})
      : _db = database ?? DatabaseWrapper.getDatabase();

  /// Factory for use with AppDependencies (future).
  // factory PrintCenterService.fromDeps(AppDependencies deps) =>
  //     PrintCenterService(database: deps.database);

  /// Sleduje účastníky aktuální akce.
  Stream<List<MemoryOsoba>> watchCurrentEventParticipants() {
    return _db.watchParticipantsByCurrentEvent();
  }

  /// Computes derived print state for a single person and their records.
  static PersonPrintState derivePersonPrintState(
      MemoryOsoba person, List<MemoryZaznam> records) {
    final sortedRecords = List.of(records);
    sortRecordsByTime(sortedRecords);
    final template = GeneratePdfTemplate.named(
      osoba: person,
      zaznamList: sortedRecords,
    );
    final canAppend = template.canAppend();
    final flags = sortedRecords.map((r) => r.isPrinted).toList();
    final isSequenceValid = import_utils.isSequenceValid(flags);

    return PersonPrintState(
      person: person,
      records: sortedRecords,
      appendPossible: canAppend,
      hasSequenceIssue: !isSequenceValid,
    );
  }

  /// Watches combined print states for all participants in the current event.
  ///
  /// This merges participant data with their records and computes derivation logic
  /// (append possibility, sequence validity) in a single reactive stream.
  Stream<List<PersonPrintState>> watchPersonPrintStates() {
    return _db.watchPersonDetailsByCurrentEvent().map((rows) {
      return rows.map((row) => derivePersonPrintState(row.person, row.records)).toList();
    }).distinct((prev, curr) {
      if (identical(prev, curr)) return true;
      if (prev.length != curr.length) return false;
      for (int i = 0; i < prev.length; i++) {
        if (prev[i] != curr[i]) return false;
      }
      return true;
    }); // Use distinct with element equality to prevent redundant emissions
  }

  Future<List<MemoryZaznam>> getRecords(int participantId) {
    return _db.getRecordsByParticipantID(participantId);
  }

  Future<List<MemoryLek>> getLeky(int participantId) {
    return _db.getLekyByParticipantID(participantId);
  }

  Future<List<MemoryOmezeni>> getOmezeni(int participantId) {
    return _db.getOmezeniByParticipantID(participantId);
  }

  Future<bool> getParticipantPrintedFlag(int participantId) async {
    try {
      final participant = await _db.getOsobaById(participantId);
      return participant.wasPrinted ?? false;
    } catch (e, st) {
      AppLogger.l.e(
          'Failed to load participant printed flag for id=$participantId',
          error: e,
          stackTrace: st);
      return false;
    }
  }

  Future<Map<int, bool>> getRecordPrintedFlags(int participantId) async {
    final records = await _db.getRecordsByParticipantID(participantId);
    return {
      for (final record in records) record.idZaznamu: record.isPrinted,
    };
  }

  Future<int> countPrintedRecords(int participantId) async {
    final records = await _db.getRecordsByParticipantID(participantId);
    return records.where((record) => record.isPrinted).length;
  }

  /// Sets participant printed flag with error handling
  Future<bool> setParticipantPrintedFlag(
      int participantId, bool wasPrinted) async {
    try {
      final success =
          await _db.setParticipantPrintedValue(participantId, wasPrinted);
      return success;
    } catch (e) {
      AppLogger.l.e(
          'Failed to set participant printed flag for id=$participantId',
          error: e);
      return false;
    }
  }

  /// Sets record printed flag with error handling
  Future<bool> setRecordPrintedFlag(int recordId, bool isPrinted) async {
    try {
      final success = await _db.setRecordPrintedValue(recordId, isPrinted);
      return success;
    } catch (e) {
      AppLogger.l
          .e('Failed to set record printed flag for id=$recordId', error: e);
      return false;
    }
  }

  /// Sets multiple record printed flags
  Future<List<bool>> setMultipleRecordPrintedFlags(
      List<int> recordIds, bool isPrinted) async {
    final results = <bool>[];
    for (final recordId in recordIds) {
      final success = await setRecordPrintedFlag(recordId, isPrinted);
      results.add(success);
    }
    return results;
  }

  Future<void> setPrinterPage1OnTop(bool? page1OnTop) {
    return _db.setPrinterPage1OnTop(page1OnTop);
  }

  Future<void> completeCalibration(bool? page1OnTop) {
    return _db.setPrinterPage1OnTop(page1OnTop);
  }

  /// Runs a sequence of database operations in a single atomic transaction.
  Future<T> transaction<T>(Future<T> Function() action) {
    return _db.transaction(action);
  }
}
