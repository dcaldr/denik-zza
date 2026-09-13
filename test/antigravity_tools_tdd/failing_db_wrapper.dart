import 'package:denik_zza/database/database_interface.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_akce.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

class FailingDbWrapper implements DatabaseInterface {
  final DatabaseInterface _real;
  
  int _addOsobaCallCount = 0;
  int? failOnAddOsobaCallNumber;
  
  bool failOnNextRestrictionSave = false;
  bool failOnNextNoteSave = false;
  bool failOnAddOmezeni = false;
  bool failOnUpdateParticipant = false;

  FailingDbWrapper(
    this._real, {
    this.failOnAddOmezeni = false,
    this.failOnUpdateParticipant = false,
  });

  @override
  Future<int?> addOsobaAndReturnId(MemoryOsoba osoba) async {
    _addOsobaCallCount++;
    if (failOnAddOsobaCallNumber == _addOsobaCallCount) {
      throw Exception('Simulated DB constraint violation on addOsobaAndReturnId');
    }
    return _real.addOsobaAndReturnId(osoba);
  }
  
  @override
  Future<int> updateParticipant({int? idOverride, required MemoryOsoba osoba}) async {
    if (failOnUpdateParticipant) {
      throw Exception('Simulated DB error during updateParticipant');
    }
    return _real.updateParticipant(idOverride: idOverride, osoba: osoba);
  }

  @override
  Future<bool> addOmezeni(MemoryOmezeni omezeni) async {
    if (failOnNextRestrictionSave) {
      failOnNextRestrictionSave = false;
      throw Exception('Simulated DB failure on addOmezeni');
    }
    return _real.addOmezeni(omezeni);
  }

  @override
  Future<bool> addLek(MemoryLek lek) async {
    if (failOnNextRestrictionSave) {
      failOnNextRestrictionSave = false;
      throw Exception('Simulated DB failure on addLek');
    }
    return _real.addLek(lek);
  }

  @override
  Future<bool> setNoteValue(int personId, String value) async {
    if (failOnNextNoteSave || failOnUpdateParticipant) {
      if (failOnNextNoteSave) {
        failOnNextNoteSave = false;
      }
      throw Exception('Simulated DB failure on setNoteValue');
    }
    return _real.setNoteValue(personId, value);
  }

  // --- Delegate all other methods ---
  
  @override
  Future<bool> addZaznam(MemoryZaznam zaznam) => _real.addZaznam(zaznam);

  @override
  @Deprecated("Remove when possible")
  Future<bool> quickAddNewZaznam(String popis, int idPacient) => _real.quickAddNewZaznam(popis, idPacient);

  @override
  Future<bool> addOsoba(MemoryOsoba osoba) => _real.addOsoba(osoba);

  @override
  @Deprecated("Remove when possible")
  Future<void> quickPrintAllOsoby() => _real.quickPrintAllOsoby();

  @override
  @Deprecated("Remove when possible")
  String quickPrintZaznamyOsoby(int idOsoby) => _real.quickPrintZaznamyOsoby(idOsoby);

  @override
  Future<List<MemoryZaznam>> getRecordsByParticipantID(int id) => _real.getRecordsByParticipantID(id);

  @override
  Future<List<MemoryOsoba>> getParticipantsByEvent(int idEvent) => _real.getParticipantsByEvent(idEvent);

  @override
  Future<List<MemoryOsoba>> getParticipantsByCurrentEvent() => _real.getParticipantsByCurrentEvent();

  @override
  @Deprecated("Remove when possible")
  Future<void> updatePinnedEvent(int? pinnedEventID) => _real.updatePinnedEvent(pinnedEventID);

  @override
  Future<void> updateCurrentEvent(int? currentEventID) => _real.updateCurrentEvent(currentEventID);

  @override
  @Deprecated("Remove when possible")
  Future<int?> getPinnedEventID() => _real.getPinnedEventID();

  @override
  Future<int?> getCurrentEventID() => _real.getCurrentEventID();

  @override
  Future<bool?> getPrinterPage1OnTop() => _real.getPrinterPage1OnTop();

  @override
  Future<void> setPrinterPage1OnTop(bool? value) => _real.setPrinterPage1OnTop(value);

  @override
  Future<List<MemoryAction>> getAllZzaActions() => _real.getAllZzaActions();

  @override
  Future<MemoryAction?> getCurrentAction() => _real.getCurrentAction();

  @override
  Future<bool> addEvent(MemoryAction action) => _real.addEvent(action);

  @override
  Future<int> getParticipantCountInAction(int idAction) => _real.getParticipantCountInAction(idAction);

  @override
  Future<bool> setRecordPrintedValue(int id, bool value) => _real.setRecordPrintedValue(id, value);

  @override
  Future<bool> setParticipantPrintedValue(int id, bool value) => _real.setParticipantPrintedValue(id, value);

  @override
  Stream<List<({MemoryOsoba person, List<MemoryZaznam> records})>> watchPersonDetailsByCurrentEvent() => _real.watchPersonDetailsByCurrentEvent();

  @override
  Future<int> updateEvent({int? idOverride, required MemoryAction action}) => _real.updateEvent(idOverride: idOverride, action: action);

  @override
  Future<List<MemoryLek>> getAllLeky() => _real.getAllLeky();

  @override
  Future<List<MemoryOmezeni>> getAllOmezeni() => _real.getAllOmezeni();

  @override
  Future<List<MemoryLek>> getLekyByParticipantID(int id) => _real.getLekyByParticipantID(id);

  @override
  Future<List<MemoryOmezeni>> getOmezeniByParticipantID(int id) => _real.getOmezeniByParticipantID(id);

  @override
  Future<MemoryOsoba> getOsobaById(int id) => _real.getOsobaById(id);

  @override
  Stream<List<MemoryOsoba>> watchParticipantsByEvent(int idAction) => _real.watchParticipantsByEvent(idAction);

  @override
  Stream<List<MemoryOsoba>> watchParticipantsByCurrentEvent() => _real.watchParticipantsByCurrentEvent();

  @override
  Future<T> transaction<T>(Future<T> Function() action) => _real.transaction(action);

  @override
  Future<void> deleteMedicationsByParticipantID(int id) => _real.deleteMedicationsByParticipantID(id);

  @override
  Future<void> deleteAllergiesLimitationsByParticipantID(int id) => _real.deleteAllergiesLimitationsByParticipantID(id);

  @override
  Future<void> backupDatabase(String targetPath) => _real.backupDatabase(targetPath);

  @override
  Future<String?> getLastVersion() => _real.getLastVersion();

  @override
  Future<void> recordVersionRun(String version) => _real.recordVersionRun(version);

  @override
  Future<bool> getSkipChangelog() => _real.getSkipChangelog();

  @override
  Future<void> setSkipChangelog(bool value) => _real.setSkipChangelog(value);

  @override
  Future<void> close() => _real.close();
}
