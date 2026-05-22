/// Setup state returned by TestDataBuilder after seeding.
///
/// Contains all IDs and names needed for test navigation without
/// additional DB queries.
class TestSetupState {
  /// Event ID for use in navigation and DB verification.
  final int eventId;

  /// Event title (for UI navigation via EventList).
  final String eventTitle;

  /// Map of participant name → ID for lookup.
  final Map<String, int> participantIds;

  /// List of participant names in seeding order (for easy reference).
  final List<String> participantNames;

  /// Paramedic ID (needed for creating records).
  final int paramedicId;

  /// Map of insurance company short name → ID (e.g., 'VZP' → 1).
  final Map<String, int> insuranceIds;

  /// Event directory path (for file operations if needed).
  final String eventDirectoryPath;

  TestSetupState({
    required this.eventId,
    required this.eventTitle,
    required this.participantIds,
    required this.participantNames,
    required this.paramedicId,
    required this.insuranceIds,
    required this.eventDirectoryPath,
  });

  /// Get participant ID by name (convenience method).
  int? getParticipantId(String name) => participantIds[name];

  /// Get insurance ID by short code (e.g., 'VZP').
  int? getInsuranceId(String code) => insuranceIds[code];

  @override
  String toString() => '''TestSetupState(
  eventId: $eventId,
  eventTitle: $eventTitle,
  participants: ${participantNames.length},
  paramedicId: $paramedicId,
  eventDir: $eventDirectoryPath,
)''';
}
