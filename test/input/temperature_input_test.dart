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

    group('validateOptional - physiological bounds (34.0 - 45.9 °C)', () {
      const rangeError = 'Zadejte teplotu v rozsahu 34,0–45,9 °C';

      test('accepts boundary values 34.0 and 45.9', () {
        expect(TemperatureInput.validateOptional('34'), isNull);
        expect(TemperatureInput.validateOptional('34.0'), isNull);
        expect(TemperatureInput.validateOptional('34,00'), isNull);
        expect(TemperatureInput.validateOptional('45.9'), isNull);
        expect(TemperatureInput.validateOptional('45,90'), isNull);
      });

      test('rejects temperatures below 34.0 °C', () {
        expect(TemperatureInput.validateOptional('10'), rangeError);
        expect(TemperatureInput.validateOptional('15.0'), rangeError);
        expect(TemperatureInput.validateOptional('33.9'), rangeError);
        expect(TemperatureInput.validateOptional('33,99'), rangeError);
      });

      test('rejects temperatures above 45.9 °C', () {
        expect(TemperatureInput.validateOptional('45.91'), rangeError);
        expect(TemperatureInput.validateOptional('46'), rangeError);
        expect(TemperatureInput.validateOptional('46,0'), rangeError);
        expect(TemperatureInput.validateOptional('90,5'), rangeError);
        expect(TemperatureInput.validateOptional('99.9'), rangeError);
      });
    });

    group('parseOptional', () {
      test('correctly parses valid temperatures with dot and comma', () {
        expect(TemperatureInput.parseOptional('34.0'), 34.0);
        expect(TemperatureInput.parseOptional('36.5'), 36.5);
        expect(TemperatureInput.parseOptional('37.0'), 37.0);
        expect(TemperatureInput.parseOptional('38,2'), 38.2);
        expect(TemperatureInput.parseOptional('37'), 37.0);
        expect(TemperatureInput.parseOptional('36.09'), 36.09);
        expect(TemperatureInput.parseOptional('37,55'), 37.55);
        expect(TemperatureInput.parseOptional('45,9'), 45.9);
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

      test('returns null for out-of-range physiological extremes', () {
        expect(TemperatureInput.parseOptional('10'), isNull);
        expect(TemperatureInput.parseOptional('33.9'), isNull);
        expect(TemperatureInput.parseOptional('46.0'), isNull);
        expect(TemperatureInput.parseOptional('99.9'), isNull);
      });
    });

    group('format', () {
      test('formats integers and single-decimal temperatures with 1 decimal and Czech comma', () {
        expect(TemperatureInput.format(37.0), '37,0 °C');
        expect(TemperatureInput.format(36.6), '36,6 °C');
        expect(TemperatureInput.format(38.5), '38,5 °C');
        expect(TemperatureInput.format(34.0), '34,0 °C');
        expect(TemperatureInput.format(45.9), '45,9 °C');
      });

      test('formats two-decimal temperatures preserving the second digit', () {
        expect(TemperatureInput.format(36.65), '36,65 °C');
        expect(TemperatureInput.format(37.25), '37,25 °C');
        expect(TemperatureInput.format(38.12), '38,12 °C');
      });

      test('returns empty string for null input', () {
        expect(TemperatureInput.format(null), '');
      });
    });
  });
}
