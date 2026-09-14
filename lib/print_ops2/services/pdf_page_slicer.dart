import 'dart:typed_data';
import 'package:pdf_document/pdf_document.dart';

/// Pure utility for creating standalone sub-PDFs from raw PDF bytes.
///
/// NOTE: This file intentionally imports ONLY [package:pdf_document] to avoid
/// symbol collisions with [package:pdf/pdf.dart].
class PdfPageSlicer {
  PdfPageSlicer._();

  /// Slices [sourcePdfBytes] to include only pages at [zeroBasedIndices].
  ///
  /// Returns [sourcePdfBytes] unmodified if [zeroBasedIndices] is null or empty.
  /// Throws [RangeError] if any index is out of bounds.
  static Uint8List slicePdfBytes(
    Uint8List sourcePdfBytes,
    List<int>? zeroBasedIndices,
  ) {
    if (zeroBasedIndices == null || zeroBasedIndices.isEmpty) {
      return sourcePdfBytes;
    }
    final doc = PdfDocument.open(sourcePdfBytes);
    return doc.extractPages(zeroBasedIndices);
  }

  /// Returns total page count of [pdfBytes].
  static int getPageCount(Uint8List pdfBytes) {
    final doc = PdfDocument.open(pdfBytes);
    return doc.pageCount;
  }

  /// Parses a user-entered page selection string into sorted 0-based page indices.
  ///
  /// Supports single pages ("5"), ranges ("1-3"), comma-separated combinations ("1-3, 5, 7-9"),
  /// and "all" or null/empty string (which returns null, meaning all pages).
  /// Throws [FormatException] with a Czech user-facing error message if input is invalid or out of bounds.
  static List<int>? parsePageSelection(String? input, {required int totalPages}) {
    if (input == null) return null;
    final trimmed = input.trim().toLowerCase();
    if (trimmed.isEmpty || trimmed == 'all' || trimmed == 'vše') return null;

    final indices = <int>{};
    final parts = trimmed.split(',');

    for (final part in parts) {
      final token = part.trim();
      if (token.isEmpty) continue;

      if (token.contains('-')) {
        final rangeParts = token.split('-');
        if (rangeParts.length != 2) {
          throw FormatException('Neplatný formát rozsahu: "$token"');
        }
        final start = int.tryParse(rangeParts[0].trim());
        final end = int.tryParse(rangeParts[1].trim());
        if (start == null || end == null) {
          throw FormatException('Neplatná čísla v rozsahu: "$token"');
        }
        if (start > end) {
          throw FormatException('Rozsah nesmí být obrácen ($start > $end)');
        }
        if (start < 1 || end > totalPages) {
          throw FormatException('Rozsah $token je mimo meze dokumentu (1-$totalPages)');
        }
        for (int p = start; p <= end; p++) {
          indices.add(p - 1);
        }
      } else {
        final pageNum = int.tryParse(token);
        if (pageNum == null) {
          throw FormatException('Neplatné číslo strany: "$token"');
        }
        if (pageNum < 1 || pageNum > totalPages) {
          throw FormatException('Strana $pageNum je mimo meze dokumentu (1-$totalPages)');
        }
        indices.add(pageNum - 1);
      }
    }

    if (indices.isEmpty) return null;
    final sorted = indices.toList()..sort();
    if (sorted.length == totalPages && sorted.first == 0 && sorted.last == totalPages - 1) {
      return null;
    }
    return sorted;
  }
}
