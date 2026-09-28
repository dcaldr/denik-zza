///Manin [MemoryOsoba] class
///
/// Holds all nesserary data for one person, might be later restroctured to be multiple classes
///
/// TODO(ARCH-1, DEFERRED): this IS the domain type. The convertor mapping in
/// drift_database_connector.dart (~220 LOC) is mostly non-mechanical business
/// logic. Not worth automating now. See technical-todo.md.
///
class MemoryOsoba {
  /// Gender constants for pohlavi field
  // ignore: constant_identifier_names
  static const int POHLAVI_MUZ = 1;
  // ignore: constant_identifier_names
  static const int POHLAVI_ZENA = 2;

  /// Centralized Single Source of Truth (SSOT) for required participant fields.
  static const Set<String> requiredParticipantFields = {'jmeno', 'prijmeni'};

  /// Returns true if the given [fieldKey] is required for a participant.
  static bool isParticipantFieldRequired(String fieldKey) =>
      requiredParticipantFields.contains(fieldKey);

  
  late int id; // may use -1 means not assigned
  String jmeno;
  String prijmeni;
  int? pohlavi; // muž == POHLAVI_MUZ (1), žena == POHLAVI_ZENA (2)
  String? adresa;
  String? cisloPojisteni;
  DateTime? datumNarozeni;
  String? jmenoRodice; //FIXME: zařadit do aplikace
  String? telefonRodice; // rodiče
  String? emailRodice; //FIXME: zařadit do aplikace
  bool? zpusobilost;
  bool? bezinfekcnost;
  bool? wasPrinted;
  String? zdravotniPojistovna;
  String? oddil; //FIXME: zařadit do aplikace - lze změnit typ, jde o návrh
  String? poznamka; //FIXME zařadit do aplikace
  bool prisel = false; //FIXME: zařadit do aplikace
  String? potvrzeniPath; //FIXME: zařadit do aplikace

 /// Constructs a [MemoryOsoba] instance with essential parameters.
  MemoryOsoba( this.jmeno,  this.prijmeni, this.datumNarozeni, this.adresa,
      this.telefonRodice, this.zdravotniPojistovna, this.cisloPojisteni, this.pohlavi,);

      /// Constructs a basic [MemoryOsoba] instance with only name and surname.
  MemoryOsoba.basic(this.jmeno, this.prijmeni);

/// Constructs a [MemoryOsoba] instance with named parameters.
  MemoryOsoba.named({
    required this.id,
    required this.jmeno,
    required this.prijmeni,
    this.pohlavi,
    this.adresa,
    this.cisloPojisteni,
    this.datumNarozeni,
    this.telefonRodice,
    required this.zpusobilost,
    required this.bezinfekcnost,
    this.wasPrinted,
    this.zdravotniPojistovna,
  });

  /// Constructs a [MemoryOsoba] instance with dummy data.
  MemoryOsoba.dummyData( this.jmeno,  this.prijmeni, this.datumNarozeni, this.adresa,
      this.telefonRodice, this.zdravotniPojistovna, this.cisloPojisteni, this.pohlavi,);
/// Constructs a [MemoryOsoba] instance in cooperation with csv parser
  MemoryOsoba.csvNamed({
  required this.jmeno,
    required this.prijmeni,
    this.cisloPojisteni,
    this.pohlavi,
    this.adresa,
    this.datumNarozeni,
    this.jmenoRodice,
    this.telefonRodice,
    this.emailRodice,
    this.zpusobilost,
    this.zdravotniPojistovna,
    this.poznamka
  });
  /// Constructs a [MemoryOsoba] instance with all parameters.
  ///
  /// This constructor is used to convert between classes, will be tested that
  /// all parameters are present
  MemoryOsoba.fullNamed({
    required int? id,
    required this.jmeno,
    required this.prijmeni,
    required this.pohlavi,
    required this.adresa,
    required this.cisloPojisteni,
    required this.datumNarozeni,
    required this.jmenoRodice,
    required this.telefonRodice,
    required this.emailRodice,
    required  this.zpusobilost,
    required this.bezinfekcnost,
    required this.wasPrinted,
    required  this.zdravotniPojistovna,
    required  this.oddil,
    required  this.poznamka,
    required  bool? prisel,
    required  this.potvrzeniPath,
  }) {
    this.id = id ?? -1;
    this.prisel = prisel ?? false;
  }

  /// Returns true if this person matches the given [query] string.
  /// Matches against firstName, lastName, fullName, and birth/insurance number.
  /// Strips slashes ('/') and extra whitespace for delimiter-insensitive matching.
  bool matchesQuery(String query) {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty) return true;

    final queryParts = cleanQuery
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map((p) => p.replaceAll('/', ''))
        .toList();

    final lowerFirst = jmeno.toLowerCase();
    final lowerLast = prijmeni.toLowerCase();
    final lowerInsurance = cisloPojisteni?.toLowerCase().replaceAll('/', '') ?? '';

    return queryParts.every((part) =>
        lowerFirst.contains(part) ||
        lowerLast.contains(part) ||
        lowerInsurance.contains(part));
  }

  /// Returns the age of the person on [onDate] (defaults to now).
  int? calculateAge([DateTime? onDate]) {
    if (datumNarozeni == null) return null;
    final target = onDate ?? DateTime.now();
    int personAge = target.year - datumNarozeni!.year;
    if (target.month < datumNarozeni!.month ||
        (target.month == datumNarozeni!.month && target.day < datumNarozeni!.day)) {
      personAge--;
    }
    return personAge;
  }

  int? get age => calculateAge();

  /// Returns true if this person's birthday falls on [date] (defaults to now).
  bool hasBirthdayOn([DateTime? date]) {
    if (datumNarozeni == null) return false;
    final target = date ?? DateTime.now();
    return datumNarozeni!.month == target.month && datumNarozeni!.day == target.day;
  }

  bool get hasBirthdayToday => hasBirthdayOn();


}
