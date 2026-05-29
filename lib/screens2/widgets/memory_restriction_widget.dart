import 'dart:collection';
import 'package:denik_zza/screens2/widgets/restrictions_widget.dart';
import 'package:denik_zza/input/text_tools.dart';
import '../../database/database_interface.dart';
import '../../database/database_wrapper.dart';
import '../../database/in_memory_structures_tmp/memory_lek.dart';
import '../../database/in_memory_structures_tmp/memory_omezeni.dart';
import '../../utils/app_logger.dart';

class MemoryOmezeniLogic implements LogicInterface {
  final DatabaseInterface? _injectedDb;
  final List<String> _items = [];
  final List<String> _names = [];
  final Map<String, int> _typeByName = {};
  final List<MemoryOmezeni> _newOmezeni = [];
  final Map<String, MemoryOmezeni> _cachedOmezeniByName = {};
  late int? pid;

  MemoryOmezeniLogic({DatabaseInterface? db}) : _injectedDb = db;

  DatabaseInterface get db => _injectedDb ?? DatabaseWrapper.getDatabase();

  @override
  List<String> get items => _items;
  @override
  List<String> get names => _names;

  @override
  Future<void> fetchData([int? participantId]) async {
    pid = participantId;

    // ALWAYS refresh suggestions from DB for autocomplete
    _names.clear();
    _typeByName.clear();
    List<MemoryOmezeni> allOmezeni = await db.getAllOmezeni();
    for (final omezeni in allOmezeni) {
      _names.add(omezeni.omezeni);
      // If duplicates exist, prefer allergy type when present.
      final existingType = _typeByName[omezeni.omezeni];
      if (existingType == null || omezeni.typOmezeni == 2) {
        _typeByName[omezeni.omezeni] = omezeni.typOmezeni;
      }
    }

    // Load participant's items for edit mode
    if (participantId != null) {
      _items.clear();
      _cachedOmezeniByName.clear();
      List<MemoryOmezeni> participantOmezeni =
          await db.getOmezeniByParticipantID(participantId);
      for (var omezeni in participantOmezeni) {
        _items.add(omezeni.omezeni);
        _cachedOmezeniByName[omezeni.omezeni] = omezeni;
      }
    }
  }

  @override
  void addItem(String name) {
    // Prevent visually-duplicate entries by comparing normalized text
    final norm = TextTools.normText(name);
    for (final existing in _items) {
      if (TextTools.normText(existing) == norm) {
        return;
      }
    }
    _items.add(name);
    final typOmezeni = _resolveRestrictionType(name);
    MemoryOmezeni newOmezeni = MemoryOmezeni(
      omezeni: name,
      idOsoby: pid,
      typOmezeni: typOmezeni,
    );
    _newOmezeni.add(newOmezeni);
  }

  // Keep restriction semantic type when adding existing suggestions.
  // Fallback: if user enters custom text, infer allergy from common prefix.
  int _resolveRestrictionType(String name) {
    final fromDb = _typeByName[name];
    if (fromDb != null) {
      return fromDb;
    }
    if (_looksLikeAllergy(name)) {
      return 2;
    }
    return 1;
  }

  bool _looksLikeAllergy(String value) {
    final normalized = TextTools.normText(value);
    const allergyTokens = <String>[
      'alerg',
      'anafyl',
      'pyl',
      'latex',
      'lakt',
      'ara',
      'orech',
      'bodn',
      'stip',
      'stipn',
      'hmyzi',
      'vcel',
      'epipen',
    ];
    return allergyTokens.any(normalized.contains);
  }

  @override
  String getText() {
    return 'Omezení a alergie';
  }

  @override
  Future<void> update() async {
    AppLogger.l.d('[MemoryOmezeniLogic.update] pid=$pid items=${_items.length} newOmezeni=${_newOmezeni.length} cached=${_cachedOmezeniByName.length}');
    if (pid != null) {
      try {
        final before = await db.getOmezeniByParticipantID(pid!);
        AppLogger.l.d('[MemoryOmezeniLogic.update] before delete count=${before.length} for pid=$pid');
      } catch (e, st) {
        AppLogger.l.w('[MemoryOmezeniLogic.update] failed to read before-delete count: $e');
      }
      await db.deleteAllergiesLimitationsByParticipantID(pid!);
      try {
        final afterDelete = await db.getOmezeniByParticipantID(pid!);
        AppLogger.l.d('[MemoryOmezeniLogic.update] after delete count=${afterDelete.length} for pid=$pid');
      } catch (e, st) {
        AppLogger.l.w('[MemoryOmezeniLogic.update] failed to read after-delete count: $e');
      }
    }
    for (final name in _items) {
      final cached = _cachedOmezeniByName[name];
      if (cached != null) {
        cached.idOsoby = pid;
        cached.id = null;
        AppLogger.l.d('[MemoryOmezeniLogic.update] re-adding cached omezeni="${cached.omezeni}" pid=$pid');
        await db.addOmezeni(cached);
      } else {
        final newOmezeni = _newOmezeni.firstWhere(
          (o) => o.omezeni == name,
          orElse: () => MemoryOmezeni(
            omezeni: name,
            idOsoby: pid,
            typOmezeni: _resolveRestrictionType(name),
          ),
        );
        newOmezeni.idOsoby = pid;
        newOmezeni.id = null;
        AppLogger.l.d('[MemoryOmezeniLogic.update] adding new omezeni="${newOmezeni.omezeni}" pid=$pid');
        await db.addOmezeni(newOmezeni);
      }
    }
    _newOmezeni.clear();
    _items.clear();
    _cachedOmezeniByName.clear();
    await fetchData();
  }

  void reset() {
    _items.clear();
    _newOmezeni.clear();
    _cachedOmezeniByName.clear();
    // Suggestions refreshed on next selectPerson() call via fetchData(participantId)
  }

  /// Update participant ID for all pending restrictions
  void updateParticipantId(int participantId) {
    pid = participantId;
    for (var omezeni in _newOmezeni) {
      omezeni.idOsoby = participantId;
    }
  }
}

class MemoryLekLogic implements LogicInterface {
  final DatabaseInterface? _injectedDb;
  late final List<String> _items = LooseMatchingList(parentLek: this);
  final List<String> _names = [];
  final List<MemoryLek> _newLeky = [];
  final Map<String, MemoryLek> _cachedLekByName = {};
  int? pid;

  MemoryLekLogic({DatabaseInterface? db}) : _injectedDb = db;

  DatabaseInterface get db => _injectedDb ?? DatabaseWrapper.getDatabase();

  @override
  List<String> get items => _items;
  @override
  List<String> get names => _names;

  @override
  Future<void> fetchData([int? participantId]) async {
    pid = participantId;

    // ALWAYS refresh suggestions from DB for autocomplete
    _names.clear();
    List<MemoryLek> allLeky = await db.getAllLeky();
    _names.addAll(allLeky.map((e) => e.nazev));

    // Load participant's items for edit mode
    if (participantId != null) {
      _items.clear();
      _cachedLekByName.clear();
      List<MemoryLek> participantLeky =
          await db.getLekyByParticipantID(participantId);
      for (var lek in participantLeky) {
        final formattedName = lek.popisDavkovani != null && lek.popisDavkovani!.isNotEmpty
            ? '${lek.nazev} (${lek.popisDavkovani})'
            : lek.nazev;
        _items.add(formattedName);
        _cachedLekByName[formattedName] = lek;
      }
    }
  }

  @override
  void addItem(String name) {
    // Medication entries may include dosage in parentheses; compare base name normalized
    final parsed = _parseMedicationInput(name);
    final norm = TextTools.normText(parsed.name);
    for (final existing in _items) {
      final existingParsed = _parseMedicationInput(existing);
      if (TextTools.normText(existingParsed.name) == norm) {
        return;
      }
    }
    _items.add(name);
    MemoryLek newLek = MemoryLek.fullNamed(
      nazev: parsed.name,
      popisDavkovani: parsed.dosage,
      idOsoby: pid ?? -1,
      id: null,
    );
    _newLeky.add(newLek);
  }

  // Accepts either plain names ("Panthenol") or formatted values
  // like "Ibalgin 400mg (1 tableta, Při bolesti)" and preserves structure.
  ({String name, String? dosage}) _parseMedicationInput(String input) {
    final trimmed = input.trim();
    final open = trimmed.lastIndexOf('(');
    final close = trimmed.endsWith(')') ? trimmed.length - 1 : -1;
    if (open > 0 && close > open) {
      final medName = trimmed.substring(0, open).trim();
      final details = trimmed.substring(open + 1, close).trim();
      if (medName.isNotEmpty) {
        return (
          name: medName,
          dosage: details.isEmpty ? null : details,
        );
      }
    }
    return (name: trimmed, dosage: null);
  }

  @override
  String getText() {
    return 'Léky';
  }

  @override
  Future<void> update() async {
    if (pid != null) {
      await db.deleteMedicationsByParticipantID(pid!);
    }
    for (final name in _items) {
      final cached = _cachedLekByName[name];
      if (cached != null) {
        cached.idOsoby = pid ?? -1;
        cached.id = null;
        await db.addLek(cached);
      } else {
        final newLek = _newLeky.firstWhere(
          (l) => l.nazev == name,
          orElse: () {
            final parsed = _parseMedicationInput(name);
            return MemoryLek.fullNamed(
              nazev: parsed.name,
              popisDavkovani: parsed.dosage,
              idOsoby: pid ?? -1,
              id: null,
            );
          },
        );
        newLek.idOsoby = pid ?? -1;
        newLek.id = null;
        await db.addLek(newLek);
      }
    }
    _newLeky.clear();
    _items.clear();
    _cachedLekByName.clear();
    await fetchData();
  }

  void reset() {
    _items.clear();
    _newLeky.clear();
    _cachedLekByName.clear();
    // Suggestions refreshed on next selectPerson() call via fetchData(participantId)
  }

  /// Update participant ID for all pending medications
  void updateParticipantId(int participantId) {
    pid = participantId;
    for (var lek in _newLeky) {
      lek.idOsoby = participantId;
    }
  }
}

class LooseMatchingList extends ListBase<String> {
  final List<String> _delegate = [];
  final MemoryLekLogic parentLek;

  LooseMatchingList({required this.parentLek});

  @override
  int get length => _delegate.length;

  @override
  set length(int newLength) {
    _delegate.length = newLength;
  }

  @override
  String operator [](int index) => _delegate[index];

  @override
  void operator []=(int index, String value) {
    _delegate[index] = value;
  }

  @override
  void add(String element) {
    _delegate.add(element);
  }

  @override
  bool remove(Object? element) {
    if (element is String) {
      if (_delegate.remove(element)) {
        return true;
      }
      final parsedElement = parentLek._parseMedicationInput(element).name.toLowerCase();
      for (int i = 0; i < _delegate.length; i++) {
        final parsedTarget = parentLek._parseMedicationInput(_delegate[i]).name.toLowerCase();
        if (parsedElement == parsedTarget) {
          _delegate.removeAt(i);
          return true;
        }
      }
    }
    return _delegate.remove(element);
  }

  @override
  void clear() {
    _delegate.clear();
  }
}
