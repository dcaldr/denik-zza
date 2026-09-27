import 'dart:convert';

import 'package:denik_zza/csv/csv_definitions.dart';
import 'package:denik_zza/input/input_hold.dart';
import 'package:denik_zza/input/input_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CsvColumnDefinitions template and sample getters', () {
    test('headerColumns contains all 12 main definition columns', () {
      final columns = CsvColumnDefinitions.headerColumns;
      expect(columns.length, 12);
      expect(columns, [
        'jméno',
        'příjmení',
        'rodné číslo',
        'pohlaví',
        'adresa',
        'datum narození',
        'jméno rodič',
        'telefon rodič',
        'email rodič',
        'způsobilost',
        'pojišťovna',
        'poznámka',
      ]);
    });

    test('headerRow is formatted with semicolon delimiter', () {
      final header = CsvColumnDefinitions.headerRow;
      expect(
        header,
        'jméno;příjmení;rodné číslo;pohlaví;adresa;datum narození;jméno rodič;telefon rodič;email rodič;způsobilost;pojišťovna;poznámka',
      );
    });

    test('templateCsv ends with CRLF', () {
      expect(CsvColumnDefinitions.templateCsv, endsWith('\r\n'));
      expect(
        CsvColumnDefinitions.templateCsv,
        '${CsvColumnDefinitions.headerRow}\r\n',
      );
    });

    test('templateCsvBytes starts with UTF-8 BOM for Excel compatibility', () {
      final bytes = CsvColumnDefinitions.templateCsvBytes;
      expect(bytes.length, greaterThan(3));
      expect(bytes[0], 0xEF);
      expect(bytes[1], 0xBB);
      expect(bytes[2], 0xBF);

      final decoded = utf8.decode(bytes.sublist(3));
      expect(decoded, CsvColumnDefinitions.templateCsv);
    });

    test('exampleRow passes all parser validations cleanly', () async {
      final parts = CsvColumnDefinitions.exampleRow.split(';');
      expect(parts.length, CsvColumnDefinitions.headerColumns.length);

      final parser = InputParser();
      final Map<int, String> sparseData = {};
      for (int i = 0; i < parts.length; i++) {
        sparseData[i] = parts[i];
      }

      final Answer answer = await parser.parseLine(sparseData);
      expect(answer.lineStatus, ParseStatus.ok,
          reason: 'Every field in exampleRow should parse with OK status');

      for (final InputHold hold in answer.data) {
        expect(
          hold.status,
          ParseStatus.ok,
          reason: 'Field "${hold.columnName}" failed validation: ${hold.status}',
        );
      }
    });
  });
}
