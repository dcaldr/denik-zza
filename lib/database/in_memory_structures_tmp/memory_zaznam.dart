/// development version of [Zaznam] class
///
/// More fileds can be added but use primary public methods
///
class MemoryZaznam {
  DateTime? casZaznamu = DateTime.now();
  late int idPacient;
  late int idZaznamu;
  String? nazev;
  String? popis;
  @Deprecated('navíc')
  String? lecba; //TODO:Remove
  String? poznamka;
  double? teplota;  //FIXME: zařadit do aplikace, optional kolonka
  String? obrazekPath; //FIXME: azřadit do aplikace //-- bude hoodně v budoucnu
  // may use -1 means not assigned
  late int idAuthor; // may use -1 means not assigned
  bool isPrinted = false; //preset
  // ponytail: operator==/hashCode deferred — late int fields (idZaznamu, idPacient, idAuthor)
  //           are not set by all constructors, so they would crash Map/Set usage on pre-DB objects.

 /// Constructs a [MemoryZaznam] instance with essential parameters.
  MemoryZaznam(this.nazev, this.popis, this.poznamka, this.idZaznamu,
      this.idAuthor, this.idPacient);

  /// Constructs a [MemoryZaznam] instance with a short description and participant ID.
  MemoryZaznam.short(this.popis, this.idPacient);

  /// Constructs a [MemoryZaznam] instance with a longer description, name, and participant ID.
  MemoryZaznam.longer(this.nazev, this.popis, this.idPacient);

  /// Constructs a [MemoryZaznam] instance with named parameters.
  ///
  /// Forces to provide all parameters. good for converting between classes
  MemoryZaznam.fullNamed({
    required this.idZaznamu,
    required this.casZaznamu,
    required this.nazev,
    required this.popis,
     this.lecba, // will be removed
    required this.isPrinted,
    required this.idAuthor,
    required this.idPacient,
    required this.poznamka,
    required this.teplota,
    required this.obrazekPath,
  });
  /// QuickFix for old UI
  ///
  /// creates a [MemoryZaznam] instance with essential parameters. for one ui element
  @Deprecated('just for one ui')
  MemoryZaznam.oldUI({
    required this.nazev,
    required this.popis,
    required this.idPacient,
    required this.idZaznamu,
    required this.casZaznamu,
    required this.isPrinted,
    required this.idAuthor,
  });

 /// Overrides the default toString() method to provide a formatted representation of the [MemoryZaznam] instance.
  @override
  String toString() {
    return 'MemoryZaznam{casZaznamu: $casZaznamu, idPacient: $idPacient, idZaznamu: $idZaznamu, nazev: $nazev, popis: $popis, poznamka: $poznamka, idAuthor: $idAuthor}';
  }

}
