/// Analysis results from the multi-pass append algorithm.
///
/// Stores only the raw inputs (baselinePages, finalPages, _pagesAfterFirst).
/// All other fields are computed getters derived from these three values.
class AppendAnalysis {
  /// Number of pages in original document
  final int baselinePages;

  /// Number of pages in final document
  final int finalPages;

  /// Pages after adding first new record (private — only used to derive reusedLastPage)
  final int _pagesAfterFirst;

  AppendAnalysis._({
    required this.baselinePages,
    required this.finalPages,
    required int pagesAfterFirst,
  }) : _pagesAfterFirst = pagesAfterFirst;

  /// Direct constructor for test use only.
  /// Prefer [AppendAnalysis.fromPageCounts] in production code.
  AppendAnalysis({
    required this.baselinePages,
    required int pagesAfterFirst,
    required this.finalPages,
  }) : _pagesAfterFirst = pagesAfterFirst;

  /// Creates analysis from page counts using the three-pass algorithm logic.
  factory AppendAnalysis.fromPageCounts({
    required int baselinePages,
    required int pagesAfterFirst,
    required int finalPages,
  }) {
    return AppendAnalysis._(
      baselinePages: baselinePages,
      pagesAfterFirst: pagesAfterFirst,
      finalPages: finalPages,
    );
  }

  /// Whether the first new record fits on the last existing page.
  bool get reusedLastPage =>
      baselinePages > 0 && _pagesAfterFirst == baselinePages;

  /// Page number where new content starts (1-indexed).
  int get insertionPage => reusedLastPage ? baselinePages : baselinePages + 1;

  /// 0-based page indices that contain visible ink to be printed.
  ///
  /// Baseline pages before [insertionPage] contain only transparent blanked content
  /// and must NOT be fed through the physical printer.
  List<int> get zeroBasedPrintIndices =>
      [for (int p = insertionPage; p <= finalPages; p++) p - 1];

  /// Page number where header should be hidden (null if no hiding needed).
  /// For first print (baseline=0), null. For append, the last baseline page.
  int? get hideHeaderOnPage => baselinePages > 0 ? baselinePages : null;

  /// Pages (1-indexed) that did NOT exist in the baseline document.
  /// These pages need visible footer and record box borders.
  Set<int> get newPages =>
      {for (int i = baselinePages + 1; i <= finalPages; i++) i};

  /// Additional pages created by appending.
  int get additionalPages => finalPages - baselinePages;

  /// Human-readable description of the append mode.
  String getAppendModeDescription() {
    if (baselinePages == 0) {
      return 'První tisk ($finalPages stran)';
    }

    if (reusedLastPage) {
      return 'Pokračování na straně $insertionPage (celkem $finalPages stran)';
    } else {
      return 'Nová strana $insertionPage (celkem $finalPages stran)';
    }
  }

  @override
  String toString() {
    return 'AppendAnalysis('
        'baseline: $baselinePages, '
        'afterFirst: $_pagesAfterFirst, '
        'final: $finalPages, '
        'reused: $reusedLastPage, '
        'insertion: $insertionPage, '
        'hideHeader: $hideHeaderOnPage, '
        'newPages: $newPages)';
  }
}
