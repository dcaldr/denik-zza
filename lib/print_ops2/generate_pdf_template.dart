import 'package:denik_zza/print_ops2/pdf_record_row.dart';
import 'package:denik_zza/print_ops2/pdf_header_section.dart';
import 'package:denik_zza/print_ops2/pdf_constants.dart';
import 'package:denik_zza/print_ops2/pdf_page_scoped_decoration.dart';
import 'package:denik_zza/print_ops2/models/append_analysis.dart';
import 'package:denik_zza/print_ops2/models/append_build_result.dart';
import 'package:denik_zza/print_ops2/models/doc_with_count.dart';
import 'package:denik_zza/print_ops2/print_utils.dart';

import 'package:logger/logger.dart';
import 'package:denik_zza/utils/app_logger.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:denik_zza/print_ops2/pdf_fonts.dart';

import '../database/in_memory_structures_tmp/memory_lek.dart';
import '../database/in_memory_structures_tmp/memory_omezeni.dart';
import '../database/in_memory_structures_tmp/memory_osoba.dart';
import '../database/in_memory_structures_tmp/memory_zaznam.dart';

/// Rendering configuration controlling ink visibility for [GeneratePdfTemplate].
class _PdfRenderConfig {
  /// Whether header text is drawn with transparent color.
  final bool transparentHeader;

  /// Whether already-printed records are drawn with transparent color.
  final bool maskPrintedRecords;

  /// 1-indexed set of pages that draw record-box borders (`null` = all pages).
  final Set<int>? borderedPages;

  const _PdfRenderConfig({
    this.transparentHeader = false,
    this.maskPrintedRecords = false,
    this.borderedPages,
  });

  /// Standard configuration for full-print (all ink visible on all pages).
  static const fullPrint = _PdfRenderConfig(borderedPages: null);

  /// Configuration for append layout probing (baseline & probe passes).
  static const probePass = _PdfRenderConfig(borderedPages: {});
}

/// Generates a pdf template for the given person.
///
/// The template consists of a header, restrictions, and records.
/// Unified single-factory design guarantees layout parity between full print
/// and multi-pass append print.
class GeneratePdfTemplate {
  static final Logger _logger = AppLogger.l;
  static const headerPrimaryColor = kPdfPrimaryColor;

  MemoryOsoba? _osoba;
  List<MemoryZaznam>? _zaznamList;

  GeneratePdfTemplate();

  /// Constructor for initialization with data (used by Controller)
  GeneratePdfTemplate.named({
    required MemoryOsoba osoba,
    required List<MemoryZaznam> zaznamList,
  })  : _osoba = osoba,
        _zaznamList = zaznamList;

  /// Tests if appending is possible or needs to be completely recreated.
  ///
  /// Can be called on an instance initialized with [GeneratePdfTemplate.named],
  /// or with explicit [osoba] and [zaznamList] arguments.
  bool canAppend({MemoryOsoba? osoba, List<MemoryZaznam>? zaznamList}) {
    final targetOsoba = osoba ?? _osoba;
    final targetZaznamList = zaznamList ?? _zaznamList;

    if (targetOsoba == null) return false;
    final wasPrinted = targetOsoba.wasPrinted ?? false;

    if (targetZaznamList == null || targetZaznamList.isEmpty) return false;

    // Verify chronological order without mutating input
    if (!_isChronologicallySorted(targetZaznamList)) {
      _logger.w(
          "Records are not ordered by time, where expected in GeneratePdfTemplate");
    }

    final printedFlags =
        targetZaznamList.map((record) => record.isPrinted).toList();
    return canAppendPrint(wasPrinted: wasPrinted, isPrintedFlags: printedFlags);
  }

  static bool _isChronologicallySorted(List<MemoryZaznam> records) {
    for (int i = 0; i < records.length - 1; i++) {
      final a = records[i].casZaznamu;
      final b = records[i + 1].casZaznamu;
      if (a != null && b != null && a.compareTo(b) > 0) {
        return false;
      }
    }
    return true;
  }

  Future<List<pw.Page>> getPdfPages({
    pw.ThemeData? theme,
    required MemoryOsoba osoba,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
    List<MemoryZaznam>? zaznamList,
  }) async {
    AppLogger.l.d('PDF GEN: getPdfPages START for ${osoba.id}');
    return [
      _buildMultiPage(
        theme: theme ?? await PdfFonts.loadTheme(),
        osoba: osoba,
        omezeniList: omezeniList,
        lekList: lekList,
        zaznamList: zaznamList ?? [],
        config: _PdfRenderConfig.fullPrint,
      ),
    ];
  }

  /// Single MultiPage factory shared by full print and every append pass.
  ///
  /// Layout is identical in all configurations; only ink visibility varies based on [config].
  pw.MultiPage _buildMultiPage({
    required pw.ThemeData theme,
    required MemoryOsoba osoba,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
    required List<MemoryZaznam> zaznamList,
    required _PdfRenderConfig config,
  }) {
    final headerSection = PersonPdfHeaderSection(osoba,
        omezeniList: omezeniList,
        lekList: lekList,
        textColor: config.transparentHeader ? kPdfTransparentColor : null);
    final headerWidget = headerSection.buildHeader();
    final boxDecoration =
        PdfPageScopedDecoration(visiblePages: config.borderedPages);

    final recordRows = zaznamList.map((z) {
      final hide = config.maskPrintedRecords && z.isPrinted;
      return PersonPdfRecordRow(z, textColor: hide ? kPdfTransparentColor : null);
    }).toList();

    return pw.MultiPage(
      pageTheme: pw.PageTheme(
        theme: theme,
        buildBackground: (pw.Context context) {
          if (recordRows.isEmpty) return pw.Container();
          final pageNum = _getPageNumber(context);
          if (!boxDecoration.isVisibleOnPage(pageNum)) return pw.Container();

          final pageFormat = context.page.pageFormat;
          final leftX = 0.0;
          final rightX = pageFormat.availableWidth;
          final bottomY = 0.0;

          // Top of record area: on page 1, immediately below the dynamically measured
          // header widget box; on page 2+, top of available area.
          final headerHeight = headerWidget.box?.height ?? 0.0;
          final topY = pageNum == 1
              ? (pageFormat.availableHeight - headerHeight - kPdfHeaderRecordsGap)
              : pageFormat.availableHeight;

          return pw.CustomPaint(
            painter: (canvas, size) {
              canvas
                ..setStrokeColor(kPdfPrimaryColor)
                ..setLineWidth(kPdfBorderWidth);

              // 1. Top border
              canvas
                ..moveTo(leftX, topY)
                ..lineTo(rightX, topY)
                ..strokePath();

              // 2. Left border down to footer bar
              canvas
                ..moveTo(leftX, topY)
                ..lineTo(leftX, bottomY)
                ..strokePath();

              // 3. Right border down to footer bar
              canvas
                ..moveTo(rightX, topY)
                ..lineTo(rightX, bottomY)
                ..strokePath();
            },
          );
        },
      ),
      build: (pw.Context context) {
        return [
          headerWidget,
          pw.SizedBox(height: kPdfHeaderRecordsGap),
          if (recordRows.isNotEmpty)
            _buildRecordBox(_spacedRows(recordRows)),
        ];
      },
      // Empty: page 1 header is rendered inside build() to participate in normal flow layout.
      header: (pw.Context context) => pw.Container(),
      footer: (pw.Context context) {
        final pageNum = _getPageNumber(context);
        final visible = boxDecoration.isVisibleOnPage(pageNum);
        final color = visible ? headerPrimaryColor : kPdfTransparentColor;
        return _buildFooter(pageNum, color, color);
      },
    );
  }

  static List<pw.Widget> _spacedRows(List<PersonPdfRecordRow> rows) {
    return rows
        .expand((row) => [row.buildRow(), pw.SizedBox(height: kPdfHeaderRecordsGap)])
        .toList()
      ..removeLast();
  }

  static pw.Widget _buildRecordBox(List<pw.Widget> childWidgets) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(kPdfRecordsPadding),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: childWidgets,
      ),
    );
  }

  Future<DocWithCount> _renderDoc(pw.MultiPage page) async {
    final doc = pw.Document();
    doc.addPage(page);
    final bytes = await doc.save();
    int pageCount;
    try {
      pageCount = doc.document.pdfPageList.pages.length;
    } catch (e) {
      _logger.w('Page count read failed, assuming 1: $e');
      pageCount = 1;
    }
    return DocWithCount(doc, pageCount, bytes);
  }

  Future<DocWithCount> _renderPass({
    required pw.ThemeData theme,
    required MemoryOsoba osoba,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
    required List<MemoryZaznam> zaznamList,
    required _PdfRenderConfig config,
  }) {
    return _renderDoc(_buildMultiPage(
      theme: theme,
      osoba: osoba,
      omezeniList: omezeniList,
      lekList: lekList,
      zaznamList: zaznamList,
      config: config,
    ));
  }

  /// Three-pass algorithm for multi-page append analysis and PDF generation
  Future<AppendBuildResult> analyzeAndBuildAppend({
    pw.ThemeData? theme,
    required MemoryOsoba osoba,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
    List<MemoryZaznam>? zaznamList,
    bool validate = true,
  }) async {
    final effectiveTheme = theme ?? await PdfFonts.loadTheme();
    _osoba = osoba;
    _zaznamList = zaznamList;
    if (validate && !canAppend(osoba: osoba, zaznamList: zaznamList)) {
      throw StateError(
          'Cannot build append PDF when canAppend() is false (e.g., no new unprinted records exist).');
    }
    AppLogger.l.d('PDF GEN: analyzeAndBuildAppend START for ${osoba.id}');
    if (zaznamList == null || zaznamList.isEmpty) {
      return _buildEmptyAppendResult(
        theme: effectiveTheme,
        osoba: osoba,
        omezeniList: omezeniList,
        lekList: lekList,
      );
    }

    final printedRecords = zaznamList.where((z) => z.isPrinted).toList();
    final unprintedRecords = zaznamList.where((z) => !z.isPrinted).toList();

    // Pass 1: Baseline PDF with only printed content
    final baselineResult = await _renderPass(
      theme: effectiveTheme,
      osoba: osoba,
      omezeniList: omezeniList,
      lekList: lekList,
      zaznamList: printedRecords,
      config: _PdfRenderConfig.probePass,
    );
    final baselinePages = baselineResult.pageCount;
    _logger.d('Baseline pages: $baselinePages');

    // Pass 2: Add first unprinted record to detect page break boundary
    final probeRecords = [...printedRecords];
    if (unprintedRecords.isNotEmpty) {
      probeRecords.add(unprintedRecords.first);
    }

    final probeResult = await _renderPass(
      theme: effectiveTheme,
      osoba: osoba,
      omezeniList: omezeniList,
      lekList: lekList,
      zaznamList: probeRecords,
      config: _PdfRenderConfig.probePass,
    );
    final pagesAfterFirst = probeResult.pageCount;
    _logger.d('Pages after first new record: $pagesAfterFirst');

    // Pass 3: Final PDF generation with ink-masking on baseline pages
    final estimatedAnalysis = AppendAnalysis.fromPageCounts(
      baselinePages: baselinePages,
      pagesAfterFirst: pagesAfterFirst,
      finalPages: baselinePages + kPdfMaxEstimatedExtraPages,
    );

    AppLogger.l.d('PDF GEN: analyzeAndBuildAppend generating BASE PDF...');
    final finalResult = await _renderPass(
      theme: effectiveTheme,
      osoba: osoba,
      omezeniList: omezeniList,
      lekList: lekList,
      zaznamList: zaznamList,
      config: _PdfRenderConfig(
        transparentHeader: true,
        maskPrintedRecords: true,
        borderedPages: estimatedAnalysis.newPages,
      ),
    );

    final finalAnalysis = AppendAnalysis.fromPageCounts(
      baselinePages: baselinePages,
      pagesAfterFirst: pagesAfterFirst,
      finalPages: finalResult.pageCount,
    );

    _logger.d('Final analysis: $finalAnalysis');
    AppLogger.l.d('PDF GEN: analyzeAndBuildAppend DONE. Yielding Analysis.');

    return AppendBuildResult(
      analysis: finalAnalysis,
      pdfBytes: finalResult.bytes,
      document: finalResult.document,
    );
  }

  Future<AppendBuildResult> _buildEmptyAppendResult({
    required pw.ThemeData theme,
    required MemoryOsoba osoba,
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,
  }) async {
    _logger.w('analyzeAndBuildAppend called with empty records list');
    final result = await _renderPass(
      theme: theme,
      osoba: osoba,
      omezeniList: omezeniList,
      lekList: lekList,
      zaznamList: const [],
      config: _PdfRenderConfig.fullPrint,
    );

    final analysis = AppendAnalysis.fromPageCounts(
      baselinePages: 0,
      pagesAfterFirst: 0,
      finalPages: result.pageCount,
    );

    return AppendBuildResult(
      analysis: analysis,
      pdfBytes: result.bytes,
      document: result.document,
    );
  }

  /// Builds the footer with horizontal bar and page number text.
  static pw.Widget _buildFooter(
    int pageNum,
    PdfColor textColor,
    PdfColor borderColor,
  ) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: double.infinity,
          height: kPdfBorderWidth,
          color: borderColor,
        ),
        pw.SizedBox(height: kPdfFooterBarGap),
        pw.Container(
          alignment: pw.Alignment.center,
          child: pw.Text(
            'Deník ZZA - $pageNum',
            style: pw.TextStyle(fontSize: kPdfFooterFontSize, color: textColor),
          ),
        ),
      ],
    );
  }

  /// Safely get page number with fallback
  int _getPageNumber(pw.Context context) {
    try {
      final pageNum = context.pageNumber;
      return pageNum > 0 ? pageNum : 1;
    } catch (e) {
      // This occurs in some test-only paths; reduce to debug to avoid noise.
      _logger.d('Failed to get page number, using fallback: $e');
      return 1;
    }
  }
}
