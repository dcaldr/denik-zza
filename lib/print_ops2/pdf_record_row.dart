import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:denik_zza/database/in_memory_structures_tmp/memory_zaznam.dart';
import 'package:denik_zza/input/temperature_input.dart';
import 'package:denik_zza/utils/date_format_utils.dart';
import 'package:denik_zza/print_ops2/pdf_constants.dart';

/// Abstract base for a record row in PDF.
///
/// **Architecture Note**: Retained as an abstract interface because future per-event
/// printing will add `EventPdfRecordRow` (where participant name and age form a single column).
abstract class PdfRecordRow {
  pw.Widget buildRow();
}

/// Concrete implementation for person record row
class PersonPdfRecordRow extends PdfRecordRow {
  final MemoryZaznam record;
  final PdfColor? textColor;

  PersonPdfRecordRow(this.record, {this.textColor});

  @override
  pw.Widget buildRow() {
    // Current implementation for MemoryZaznam
    final rowContent = pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Align(
          alignment: pw.Alignment.topLeft,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                formatCzechDate(record.casZaznamu),
                style: pw.TextStyle(
                    fontSize: kPdfRecordDateFontSize, color: textColor),
              ),
              pw.Text(
                formatCzechTime(record.casZaznamu),
                style: pw.TextStyle(
                    fontSize: kPdfRecordTimeFontSize, color: textColor),
              ),
            ],
          ),
        ),
        pw.SizedBox(width: kPdfRecordGapWidth),
        pw.Flexible(
          child: pw.RichText(
            text: pw.TextSpan(
              text: record.nazev ?? ' ',
              style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold, color: textColor),
              children: <pw.TextSpan>[
                if (record.teplota != null)
                  pw.TextSpan(
                    text: _formatTemperature(record.teplota!),
                    style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold, color: textColor),
                  ),
                pw.TextSpan(
                  text: record.nazev != null ? ' - ${record.popis}' : ' ${record.popis}',
                  style: pw.TextStyle(
                      fontWeight: pw.FontWeight.normal, color: textColor),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return rowContent;
  }

  /// Formats temperature with Czech comma and pads 1-decimal values with one
  /// space so ' 37,7 °C ' and ' 37,71 °C' keep identical width in CourierPrime.
  static String _formatTemperature(double temperature) {
    final formatted = TemperatureInput.format(temperature).replaceAll(' ', '\u00A0');
    final padded = formatted.contains(',') && formatted.split(',')[1].split('\u00A0')[0].length == 1
        ? '$formatted '
        : formatted;
    return ' $padded';
  }
}

// Future: EventPdfRecordRow for per event print
