import 'package:denik_zza/database/database_interface.dart';
class AntigravityDbHelpers {
  /// Asserts exactly [expectedCount] rows exist in the participants table for a given name.
  static Future<void> assertParticipantCount(
      DatabaseInterface db, String firstName, String lastName, int expectedCount) async {
    final participants = await db.getParticipantsByCurrentEvent(); 
    final count = participants.where((p) => p.jmeno == firstName && p.prijmeni == lastName).length;
    if (count != expectedCount) {
      throw Exception('Expected $expectedCount participant(s) named $firstName $lastName, but found $count.');
    }
  }
}
