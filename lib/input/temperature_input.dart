class TemperatureInput {
  TemperatureInput._();

  static const double minTemperature = 34.0;
  static const double maxTemperature = 45.9;

  // Accepts exactly two-digit integers with optional 1-2 decimal digits.
  // Valid examples: 37, 37.0, 37.00, 36.09, 37,5, 36,09
  static final RegExp _format = RegExp(r'^[1-9]\d(?:[.,]\d{1,2})?$');

  static String? validateOptional(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) {
      return null;
    }

    if (!_format.hasMatch(value)) {
      return 'Zadejte teplotu ve formatu nn, nn.n nebo nn.nn';
    }

    final parsed = double.tryParse(value.replaceAll(',', '.'));
    if (parsed == null || parsed < minTemperature || parsed > maxTemperature) {
      return 'Zadejte teplotu v rozsahu 34,0–45,9 °C';
    }

    return null;
  }

  static double? parseOptional(String? raw) {
    final error = validateOptional(raw);
    if (error != null) {
      return null;
    }

    final value = raw?.trim().replaceAll(',', '.') ?? '';
    if (value.isEmpty) {
      return null;
    }

    return double.parse(value);
  }

  /// Formats body temperature for UI display (e.g. '37,0 °C', '36,6 °C', '38,25 °C').
  /// Returns empty string if temperature is null.
  static String format(double? temperature) {
    if (temperature == null) return '';
    final hasSecondDecimal =
        (temperature * 10).truncateToDouble() != temperature * 10;
    final formatted = hasSecondDecimal
        ? temperature.toStringAsFixed(2)
        : temperature.toStringAsFixed(1);
    return '${formatted.replaceAll('.', ',')} °C';
  }
}
