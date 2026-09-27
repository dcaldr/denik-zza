import 'dart:convert';
import 'dart:typed_data';

import 'package:denik_zza/input/input_hold.dart';

/// Column definitions for CSV import formats.
/// Use static members instead of instantiation.
class CsvColumnDefinitions {
  // Private constructor to prevent instantiation
  CsvColumnDefinitions._();

  /// Standard participant CSV format with all required fields.
  static final List<InputHold> main = [
    JmenoHold(columnName: "jméno"),
    JmenoHold(columnName: "příjmení"),
    CisloPojisteniHold(columnName: "rodné číslo"),
    PohlaviHold(columnName: "pohlaví"),
    AdresaHold(columnName: "adresa"),
    DatumNarozeniHold(columnName: "datum narození"),
    JmenoHold(columnName: 'jméno rodič'),
    TelefonHold(columnName: "telefon rodič"),
    EmailHold(columnName: "email rodič"),
    PotvrzeniHold(columnName: "způsobilost"),
    PojistovnaHold(columnName: "pojišťovna"),
    TextHold(columnName: "poznámka"),
  ];

  /// Extract column names from a list of InputHold definitions.
  static List<String> extractColumnNames(List<InputHold> columnsList) {
    return columnsList.map((InputHold item) => item.columnName).toList();
  }

  /// Ordered column names for the standard participant CSV header.
  static List<String> get headerColumns => extractColumnNames(main);

  /// CSV header row joined by semicolon (;).
  static String get headerRow => headerColumns.join(';');

  /// A representative, fully valid sample row that passes all validation checks.
  static const String exampleRow =
      'Jan;Novák;130610/2567;muž;Polní 12, Praha;10.06.2013;Petr Novák;+420777123456;petr.novak@email.cz;ano;VZP;bez omezení';

  /// Standard template CSV content containing the clean header row.
  static String get templateCsv => '$headerRow\r\n';

  /// Standard template CSV bytes encoded in UTF-8 with BOM (\uFEFF) for Excel compatibility.
  static Uint8List get templateCsvBytes => Uint8List.fromList(
        <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(templateCsv)],
      );
}