import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_constants.dart';

/// Record-box border (left/right/top) painted only on pages that need ink.
///
/// Append printing re-imposes already-printed paper pages: any visible ink on
/// a baseline page double-prints and smears. This decoration paints the
/// record-box border only when the page being painted is in [visiblePages];
/// `null` means every page (full print).
///
/// Scoping happens at paint time: [pw.MultiPage]'s build callback runs once
/// with a page-less context, so per-page decisions are impossible at build
/// time. Decorations are repainted once per page slice with a page-set
/// context — the only reliable per-page hook. Layout never sees decorations,
/// so geometry is identical whether the border paints or not.
class PdfPageScopedDecoration extends pw.BoxDecoration {
  const PdfPageScopedDecoration({required this.visiblePages})
      : super(
          border: const pw.Border(
            left: pw.BorderSide(width: kPdfBorderWidth, color: kPdfPrimaryColor),
            right: pw.BorderSide(width: kPdfBorderWidth, color: kPdfPrimaryColor),
            top: pw.BorderSide(width: kPdfBorderWidth, color: kPdfPrimaryColor),
          ),
        );

  /// Pages (1-indexed) that may receive border ink. `null` = all pages.
  final Set<int>? visiblePages;

  bool isVisibleOnPage(int page) =>
      visiblePages == null || visiblePages!.contains(page);

  /// Note: [paint] is kept for compatibility if used directly within a [pw.Container.decoration],
  /// but in the primary print pipeline ([GeneratePdfTemplate]), borders are drawn directly
  /// onto the canvas via [pw.CustomPaint] inside `PageTheme.buildBackground` using [isVisibleOnPage]
  /// to avoid MultiPage border slicing anomalies across page boundaries.
  @override
  void paint(pw.Context context, PdfRect box,
      [pw.PaintPhase phase = pw.PaintPhase.all]) {
    final page = _tryPageNumber(context);
    if (page == null) {
      // Page unknown (test-only paths): full print keeps borders; append
      // stays ink-free (safe side of overprinting).
      if (visiblePages == null) super.paint(context, box, phase);
      return;
    }
    if (!isVisibleOnPage(page)) return;
    super.paint(context, box, phase);
  }

  static int? _tryPageNumber(pw.Context context) {
    try {
      final n = context.pageNumber;
      return n > 0 ? n : null;
    } catch (_) {
      return null;
    }
  }
}
