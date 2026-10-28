import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:denik_zza/input/temperature_input.dart';

void main() {
  group('TemperatureInput.validateOptional', () {
    test('accepts empty as optional', () {
      expect(TemperatureInput.validateOptional(''), isNull);
      expect(TemperatureInput.validateOptional('   '), isNull);
      expect(TemperatureInput.validateOptional(null), isNull);
    });

    test('accepts valid values', () {
      expect(TemperatureInput.validateOptional('34'), isNull);
      expect(TemperatureInput.validateOptional('34.0'), isNull);
      expect(TemperatureInput.validateOptional('37'), isNull);
      expect(TemperatureInput.validateOptional('37.0'), isNull);
      expect(TemperatureInput.validateOptional('37.00'), isNull);
      expect(TemperatureInput.validateOptional('36.09'), isNull);
      expect(TemperatureInput.validateOptional('37.7'), isNull);
      expect(TemperatureInput.validateOptional('37.70'), isNull);
      expect(TemperatureInput.validateOptional('37,0'), isNull);
      expect(TemperatureInput.validateOptional('37,5'), isNull);
      expect(TemperatureInput.validateOptional('36,09'), isNull);
      expect(TemperatureInput.validateOptional('45.9'), isNull);
      expect(TemperatureInput.validateOptional('45,90'), isNull);
    });

    test('rejects invalid values', () {
      expect(TemperatureInput.validateOptional('3'), isNotNull);
      expect(TemperatureInput.validateOptional('33.9'), isNotNull);
      expect(TemperatureInput.validateOptional('46.0'), isNotNull);
      expect(TemperatureInput.validateOptional('37.222'), isNotNull);
      expect(TemperatureInput.validateOptional('37,001'), isNotNull);
      expect(TemperatureInput.validateOptional('.001'), isNotNull);
      expect(TemperatureInput.validateOptional('100'), isNotNull);
      expect(TemperatureInput.validateOptional('100.0'), isNotNull);
      expect(TemperatureInput.validateOptional('-3'), isNotNull);
    });
  });

  group('TemperatureInput.parseOptional', () {
    test('parses valid values', () {
      expect(TemperatureInput.parseOptional('37'), 37.0);
      expect(TemperatureInput.parseOptional('37.0'), 37.0);
      expect(TemperatureInput.parseOptional('37.00'), 37.0);
      expect(TemperatureInput.parseOptional('36.09'), 36.09);
      expect(TemperatureInput.parseOptional('37.7'), 37.7);
      expect(TemperatureInput.parseOptional('37.70'), 37.7);
      expect(TemperatureInput.parseOptional('37,0'), 37.0);
      expect(TemperatureInput.parseOptional('37,5'), 37.5);
      expect(TemperatureInput.parseOptional('36,09'), 36.09);
    });

    test('returns null for empty or invalid values', () {
      expect(TemperatureInput.parseOptional(''), isNull);
      expect(TemperatureInput.parseOptional('3'), isNull);
      expect(TemperatureInput.parseOptional('33.9'), isNull);
      expect(TemperatureInput.parseOptional('46.0'), isNull);
      expect(TemperatureInput.parseOptional('100.0'), isNull);
      expect(TemperatureInput.parseOptional('-3'), isNull);
      expect(TemperatureInput.parseOptional('abc'), isNull);
    });
  });

  group('Temperature TextInputFormatter', () {
    final formatter = TextInputFormatter.withFunction((oldValue, newValue) {
      final regExp = RegExp(r'^(?:[1-9](?:\d(?:[.,]\d{0,2})?)?)?$');
      if (regExp.hasMatch(newValue.text)) {
        return newValue;
      }
      return oldValue;
    });

    test('allows valid typed sequences', () {
      const oldVal = TextEditingValue.empty;
      
      var newVal = const TextEditingValue(text: '3');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '3');
      
      newVal = const TextEditingValue(text: '37');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37');

      newVal = const TextEditingValue(text: '37.');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37.');

      newVal = const TextEditingValue(text: '37.5');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37.5');

      newVal = const TextEditingValue(text: '37.55');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37.55');
    });

    test('rejects invalid typed sequences', () {
      const oldVal = TextEditingValue(text: '37');
      
      var newVal = const TextEditingValue(text: '373');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37');
      
      newVal = const TextEditingValue(text: '33333');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37');

      newVal = const TextEditingValue(text: '37.555');
      expect(formatter.formatEditUpdate(oldVal, newVal).text, '37');
    });
  });
}
