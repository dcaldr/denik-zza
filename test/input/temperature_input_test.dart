import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/input/temperature_input.dart';

void main() {
  group('TemperatureInput', () {
    group('validateOptional - valid inputs', () {
      test('accepts normal valid decimal temperatures with dot', () {
        expect(TemperatureInput.validateOptional('36.5'), isNull);
        expect(TemperatureInput.validateOptional('37.0'), isNull);
        expect(TemperatureInput.validateOptional('36.09'), isNull);
        expect(TemperatureInput.validateOptional('37.00'), isNull);
      });

      test('accepts valid decimal temperatures with comma', () {
        expect(TemperatureInput.validateOptional('38,2'), isNull);
        expect(TemperatureInput.validateOptional('37,0'), isNull);
        expect(TemperatureInput.validateOptional('37,5'), isNull);
        expect(TemperatureInput.validateOptional('36,09'), isNull);
      });

      test('accepts integer two-digit temperatures', () {
        expect(TemperatureInput.validateOptional('37'), isNull);
        expect(TemperatureInput.validateOptional('36'), isNull);
        expect(TemperatureInput.validateOptional('39'), isNull);
      });

      test('accepts empty and whitespace strings as optional', () {
        expect(TemperatureInput.validateOptional(null), isNull);
        expect(TemperatureInput.validateOptional(''), isNull);
        expect(TemperatureInput.validateOptional('   '), isNull);
      });
    });

    group('validateOptional - invalid inputs', () {
      const expectedError = 'Zadejte teplotu ve formatu nn, nn.n nebo nn.nn';

      test('rejects non-numeric alphabetical strings', () {
        expect(TemperatureInput.validateOptional('abc'), expectedError);
        expect(TemperatureInput.validateOptional('temp'), expectedError);
      });

      test('rejects malformed decimals with multiple separators', () {
        expect(TemperatureInput.validateOptional('36..5'), expectedError);
        expect(TemperatureInput.validateOptional('36.5.5'), expectedError);
        expect(TemperatureInput.validateOptional('36,,5'), expectedError);
      });

      test('rejects negative numbers', () {
        expect(TemperatureInput.validateOptional('-37'), expectedError);
        expect(TemperatureInput.validateOptional('-36.5'), expectedError);
      });

      test('rejects single digit numbers', () {
        expect(TemperatureInput.validateOptional('5'), expectedError);
        expect(TemperatureInput.validateOptional('0'), expectedError);
      });

      test('rejects numbers starting with zero', () {
        expect(TemperatureInput.validateOptional('05'), expectedError);
        expect(TemperatureInput.validateOptional('05.5'), expectedError);
      });

      test('rejects numbers with more than two decimal places', () {
        expect(TemperatureInput.validateOptional('36.123'), expectedError);
        expect(TemperatureInput.validateOptional('37,001'), expectedError);
      });

      test('rejects three-digit integer temperatures', () {
        expect(TemperatureInput.validateOptional('100'), expectedError);
        expect(TemperatureInput.validateOptional('100.0'), expectedError);
      });
    });

    group('validateOptional - physiological extremes (Bug #7 in docs/todos/v1-possible-bugs.md)', () {
      // Documenting current behavior: The regex ^[1-9]\d(?:[.,]\d{1,2})?$
      // validates syntactic shape (2 digits with optional 1-2 decimal places),
      // but lacks physiological sanity boundaries (e.g. 34.0°C - 43.0°C).
      // Per Bug #7, these pass the syntactic regex and return null.
      test('documents that physiologically extreme low temperatures pass regex', () {
        expect(TemperatureInput.validateOptional('10'), isNull);
        expect(TemperatureInput.validateOptional('15.0'), isNull);
      });

      test('documents that physiologically extreme high temperatures pass regex', () {
        expect(TemperatureInput.validateOptional('99.9'), isNull);
        expect(TemperatureInput.validateOptional('90,5'), isNull);
      });
    });

    group('parseOptional', () {
      test('correctly parses valid temperatures with dot and comma', () {
        expect(TemperatureInput.parseOptional('36.5'), 36.5);
        expect(TemperatureInput.parseOptional('37.0'), 37.0);
        expect(TemperatureInput.parseOptional('38,2'), 38.2);
        expect(TemperatureInput.parseOptional('37'), 37.0);
        expect(TemperatureInput.parseOptional('36.09'), 36.09);
        expect(TemperatureInput.parseOptional('37,55'), 37.55);
      });

      test('returns null for empty or null inputs', () {
        expect(TemperatureInput.parseOptional(null), isNull);
        expect(TemperatureInput.parseOptional(''), isNull);
        expect(TemperatureInput.parseOptional('   '), isNull);
      });

      test('returns null for invalid inputs', () {
        expect(TemperatureInput.parseOptional('abc'), isNull);
        expect(TemperatureInput.parseOptional('36..5'), isNull);
        expect(TemperatureInput.parseOptional('-37'), isNull);
        expect(TemperatureInput.parseOptional('100'), isNull);
      });

      test('parses physiological extremes per Bug #7', () {
        expect(TemperatureInput.parseOptional('10'), 10.0);
        expect(TemperatureInput.parseOptional('99.9'), 99.9);
      });
    });
  });
}
