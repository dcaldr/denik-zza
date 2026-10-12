import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CustomDatePicker extends StatelessWidget {
  final TextEditingController controller;
  final String labelText;
  final String? validatorText;
  final DateTime? initialDate;
  final DateTime? firstDate;
  final bool Function(DateTime)? selectableDayPredicate;

  const CustomDatePicker({
    super.key,
    required this.controller,
    required this.labelText,
    this.validatorText,
    this.initialDate,
    this.firstDate,
    this.selectableDayPredicate,
  });

  Future<void> _selectDate(BuildContext context) async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: firstDate ?? DateTime(1900),
      lastDate: DateTime(2050),
      selectableDayPredicate: selectableDayPredicate,
    );

    if (pickedDate != null) {
      controller.text = DateFormat('dd.MM.yyyy').format(pickedDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      // Note: Don't pass 'key' to child - outer widget has the key for robot testability
      controller: controller,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: 'DD.MM.RRRR',
        suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 0),
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 0),
          onPressed: () => _selectDate(context),
        ),
      ),
      keyboardType: TextInputType.datetime,
      validator: validatorText != null
          ? (value) {
              if (value == null || value.isEmpty) {
                return validatorText;
              }
              // Validate date format
              try {
                DateFormat('dd.MM.yyyy').parseStrict(value);
              } catch (e) {
                return 'Neplatný formát data';
              }
              return null;
            }
          : null,
      readOnly: false, // Allow manual entry
    );
  }
}
