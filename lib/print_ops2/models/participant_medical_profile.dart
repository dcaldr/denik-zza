import 'package:denik_zza/database/in_memory_structures_tmp/memory_lek.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_omezeni.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_osoba.dart';
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';

/// Parameter object grouping a participant's medical profile data.
///
/// Encapsulates the person metadata, medical records, active medications,
/// and restrictions passed together across print operations.
class ParticipantMedicalProfile {
  final MemoryOsoba osoba;
  final List<MemoryZaznam> zaznamList;
  final List<MemoryLek> lekList;
  final List<MemoryOmezeni> omezeniList;

  const ParticipantMedicalProfile({
    required this.osoba,
    this.zaznamList = const [],
    this.lekList = const [],
    this.omezeniList = const [],
  });

  /// Creates a copy with optional updated fields.
  ParticipantMedicalProfile copyWith({
    MemoryOsoba? osoba,
    List<MemoryZaznam>? zaznamList,
    List<MemoryLek>? lekList,
    List<MemoryOmezeni>? omezeniList,
  }) {
    return ParticipantMedicalProfile(
      osoba: osoba ?? this.osoba,
      zaznamList: zaznamList ?? this.zaznamList,
      lekList: lekList ?? this.lekList,
      omezeniList: omezeniList ?? this.omezeniList,
    );
  }
}
