import 'dart:io';
import 'package:denik_zza/utils/app_logger.dart';

class ScreenTracker {
  static final ScreenTracker instance = ScreenTracker._();
  ScreenTracker._();

  // The primary screens that must be verified and screenshotted
  static const Set<String> targetScreens = {
    'EventListScreen',
    'EventEditorScreen',
    'EventDetailScreen',
    'ParticipantEditorScreen',
    'ParticipantListScreen',
    'ParticipantDetailScreen',
    'FirstPrintScreen',
    'NewIntakeFormImprovedScreen',
    'NewRecordPageScreen',
    'PrintCenterScreen',
    'PersonAndModeFlowPage',
    'AggregatedPrintPage',
    'PrintStateManagementPage',
    'AppDrawer',
  };

  final Set<String> _visitedScreens = {};
  final Set<String> _screenshottedScreens = {};
  final Map<String, List<String>> _screenshotsByScreen = {};

  /// Records a screen visit verified by a robot contract
  void recordVisit(String screenName) {
    _visitedScreens.add(screenName);
  }

  /// Records a successfully written screenshot file
  void recordScreenshot(String screenName, String filename) {
    _screenshottedScreens.add(screenName);
    _screenshotsByScreen.putIfAbsent(screenName, () => []).add(filename);
  }

  /// Archives any previous run directory to history/ to prevent file locking issues (OS Error 1224)
  /// and ensure clean cross-platform execution on Windows, Linux, and macOS.
  void archivePreviousRun({String suiteName = 'jursky_park'}) {
    try {
      final activeDir = Directory('test_outputs/screenshots/${Platform.operatingSystem}/$suiteName');
      if (!activeDir.existsSync()) return;

      final historyBase = Directory('test_outputs/screenshots/history');
      if (!historyBase.existsSync()) {
        historyBase.createSync(recursive: true);
      }

      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').replaceAll('.', '-');
      final targetArchive = Directory('test_outputs/screenshots/history/${timestamp}_${Platform.operatingSystem}_$suiteName');
      activeDir.renameSync(targetArchive.path);
      AppLogger.l.i('[Visual Capture] Archived previous screenshots to: ${targetArchive.path}');
    } catch (e, st) {
      AppLogger.l.w('[Visual Capture] Notice during archive rotation (safe to continue): $e', error: e, stackTrace: st);
    }
  }

  /// Generates a standalone side-by-side HTML comparison dashboard
  Future<void> generateHtmlGallery({String suiteName = 'jursky_park'}) async {
    try {
      final baseDir = Directory('test_outputs/screenshots');
      if (!baseDir.existsSync()) return;

      final winDir = Directory('test_outputs/screenshots/windows/$suiteName');
      final androidDir = Directory('test_outputs/screenshots/android/$suiteName');

      final winFiles = winDir.existsSync()
          ? winDir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList()
          : <File>[];
      final androidFiles = androidDir.existsSync()
          ? androidDir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList()
          : <File>[];

      final allFilenames = <String>{
        ...winFiles.map((f) => f.uri.pathSegments.last.replaceAll('.png', '')),
        ...androidFiles.map((f) => f.uri.pathSegments.last.replaceAll('.png', '')),
      }.toList()..sort();

      final winMap = {for (var f in winFiles) f.uri.pathSegments.last.replaceAll('.png', ''): f};
      final androidMap = {for (var f in androidFiles) f.uri.pathSegments.last.replaceAll('.png', ''): f};

      final winCount = winFiles.length;
      final androidCount = androidFiles.length;
      final bothCount = allFilenames.where((k) => winMap.containsKey(k) && androidMap.containsKey(k)).length;

      final buffer = StringBuffer();
      buffer.writeln('<!DOCTYPE html>');
      buffer.writeln('<html lang="cs">');
      buffer.writeln('<head>');
      buffer.writeln('<meta charset="UTF-8">');
      buffer.writeln('<meta name="viewport" content="width=device-width, initial-scale=1.0">');
      buffer.writeln('<title>Deník ZZA – Vizuální regresní přehled ($suiteName)</title>');
      buffer.writeln('<link rel="preconnect" href="https://fonts.googleapis.com">');
      buffer.writeln('<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>');
      buffer.writeln('<link href="https://fonts.googleapis.com/css2?family=Roboto+Flex:wght@400;500;600&family=Roboto+Mono:wght@400;500&display=swap" rel="stylesheet">');
      buffer.writeln('<style>');
      buffer.writeln(':root {');
      buffer.writeln('  --md-sys-color-primary: #1976d2;');
      buffer.writeln('  --md-sys-color-on-primary: #ffffff;');
      buffer.writeln('  --md-sys-color-surface: #ffffff;');
      buffer.writeln('  --md-sys-color-surface-dim: #f8f9fa;');
      buffer.writeln('  --md-sys-color-surface-container: #f0f4f8;');
      buffer.writeln('  --md-sys-color-on-surface: #1f2937;');
      buffer.writeln('  --md-sys-color-on-surface-variant: #4b5563;');
      buffer.writeln('  --md-sys-color-outline: #d1d5db;');
      buffer.writeln('  --md-sys-color-outline-variant: #e5e7eb;');
      buffer.writeln('  --md-sys-color-error: #b91c1c;');
      buffer.writeln('  --md-sys-color-error-container: #fee2e2;');
      buffer.writeln('  --md-sys-color-success: #15803d;');
      buffer.writeln('  --md-sys-color-success-container: #dcfce7;');
      buffer.writeln('  --md-sys-color-warning: #b45309;');
      buffer.writeln('  --md-sys-color-warning-container: #fef3c7;');
      buffer.writeln('}');
      buffer.writeln('* { box-sizing: border-box; margin: 0; padding: 0; }');
      buffer.writeln('body { font-family: "Roboto Flex", -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; background: #f9fafb; color: var(--md-sys-color-on-surface); line-height: 1.45; }');
      buffer.writeln('.top-app-bar { background: #ffffff; border-bottom: 1px solid var(--md-sys-color-outline-variant); height: 56px; padding: 0 24px; display: flex; align-items: center; justify-content: space-between; position: sticky; top: 0; z-index: 40; }');
      buffer.writeln('.app-title { font-size: 16px; font-weight: 600; letter-spacing: -0.01em; color: var(--md-sys-color-on-surface); }');
      buffer.writeln('.app-meta { font-size: 13px; color: var(--md-sys-color-on-surface-variant); font-family: "Roboto Mono", monospace; }');
      buffer.writeln('.main-content { max-width: 1440px; margin: 0 auto; padding: 24px; }');
      buffer.writeln('.metrics-bar { display: flex; gap: 12px; margin-bottom: 24px; overflow-x: auto; padding-bottom: 4px; }');
      buffer.writeln('.metric-item { background: #ffffff; border: 1px solid var(--md-sys-color-outline-variant); border-radius: 8px; padding: 8px 16px; min-width: 140px; }');
      buffer.writeln('.metric-label { font-size: 11px; text-transform: uppercase; letter-spacing: 0.05em; color: var(--md-sys-color-on-surface-variant); font-weight: 500; }');
      buffer.writeln('.metric-value { font-size: 20px; font-weight: 600; color: var(--md-sys-color-on-surface); margin-top: 2px; }');
      buffer.writeln('.toolbar { display: flex; align-items: center; justify-content: space-between; margin-bottom: 16px; gap: 16px; flex-wrap: wrap; }');
      buffer.writeln('.filter-group { display: flex; gap: 8px; align-items: center; font-size: 13px; color: var(--md-sys-color-on-surface-variant); }');
      buffer.writeln('.search-box { font-family: inherit; font-size: 13px; padding: 6px 12px; border: 1px solid var(--md-sys-color-outline); border-radius: 6px; background: #ffffff; width: 240px; }');
      buffer.writeln('.search-box:focus { outline: 2px solid var(--md-sys-color-primary); border-color: transparent; }');
      buffer.writeln('.view-toggle { display: inline-flex; border: 1px solid var(--md-sys-color-outline); border-radius: 6px; overflow: hidden; }');
      buffer.writeln('.toggle-btn { background: #ffffff; border: none; padding: 6px 12px; font-size: 12px; font-weight: 500; cursor: pointer; color: var(--md-sys-color-on-surface-variant); }');
      buffer.writeln('.toggle-btn.active { background: var(--md-sys-color-surface-container); color: var(--md-sys-color-primary); font-weight: 600; }');
      buffer.writeln('.row-card { background: #ffffff; border: 1px solid var(--md-sys-color-outline-variant); border-radius: 8px; margin-bottom: 16px; overflow: hidden; }');
      buffer.writeln('.row-header { padding: 10px 16px; background: #fafafa; border-bottom: 1px solid var(--md-sys-color-outline-variant); display: flex; justify-content: space-between; align-items: center; }');
      buffer.writeln('.row-title { font-family: "Roboto Mono", monospace; font-size: 13px; font-weight: 500; color: var(--md-sys-color-on-surface); }');
      buffer.writeln('.tag { font-size: 11px; font-weight: 500; padding: 2px 8px; border-radius: 4px; }');
      buffer.writeln('.tag-match { background: var(--md-sys-color-success-container); color: var(--md-sys-color-success); }');
      buffer.writeln('.tag-missing { background: var(--md-sys-color-error-container); color: var(--md-sys-color-error); }');
      buffer.writeln('.tag-warn { background: var(--md-sys-color-warning-container); color: var(--md-sys-color-warning); }');
      buffer.writeln('.screens-split { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; padding: 16px; align-items: start; }');
      buffer.writeln('@media (max-width: 900px) { .screens-split { grid-template-columns: 1fr; } }');
      buffer.writeln('.screen-col { display: flex; flex-direction: column; }');
      buffer.writeln('.col-legend { font-size: 11px; font-weight: 600; text-transform: uppercase; letter-spacing: 0.05em; color: var(--md-sys-color-on-surface-variant); margin-bottom: 6px; display: flex; justify-content: space-between; }');
      buffer.writeln('.img-box { background: #f3f4f6; border: 1px solid var(--md-sys-color-outline-variant); border-radius: 6px; overflow: hidden; display: flex; align-items: center; justify-content: center; min-height: 220px; cursor: pointer; }');
      buffer.writeln('.img-box img { width: 100%; height: auto; max-height: 420px; object-fit: contain; display: block; }');
      buffer.writeln('.missing-pane { width: 100%; height: 220px; border: 1px dashed var(--md-sys-color-outline); border-radius: 6px; display: flex; align-items: center; justify-content: center; color: var(--md-sys-color-on-surface-variant); font-size: 12px; }');
      buffer.writeln('/* Modal Lightbox */');
      buffer.writeln('.modal-backdrop { position: fixed; inset: 0; background: rgba(0, 0, 0, 0.7); display: none; align-items: center; justify-content: center; z-index: 100; padding: 16px; }');
      buffer.writeln('.modal-backdrop.show { display: flex; }');
      buffer.writeln('.modal-window { background: #ffffff; border-radius: 8px; max-width: 96vw; max-height: 94vh; display: flex; flex-direction: column; overflow: hidden; box-shadow: 0 20px 25px -5px rgba(0, 0, 0, 0.2); }');
      buffer.writeln('.modal-header { height: 48px; padding: 0 16px; border-bottom: 1px solid var(--md-sys-color-outline-variant); display: flex; align-items: center; justify-content: space-between; }');
      buffer.writeln('.modal-title { font-family: "Roboto Mono", monospace; font-size: 13px; font-weight: 500; color: var(--md-sys-color-on-surface); }');
      buffer.writeln('.modal-close { background: none; border: none; font-size: 18px; line-height: 1; padding: 4px 8px; cursor: pointer; border-radius: 4px; color: var(--md-sys-color-on-surface-variant); }');
      buffer.writeln('.modal-close:hover { background: var(--md-sys-color-surface-container); color: var(--md-sys-color-on-surface); }');
      buffer.writeln('.modal-body { padding: 12px; background: #0f172a; display: flex; align-items: center; justify-content: center; overflow: auto; }');
      buffer.writeln('.modal-body img { max-width: 92vw; max-height: 82vh; object-fit: contain; display: block; }');
      buffer.writeln('</style>');
      buffer.writeln('</head>');
      buffer.writeln('<body>');
      buffer.writeln('<header class="top-app-bar">');
      buffer.writeln('  <div class="app-title">Deník ZZA — Vizuální matice testů</div>');
      buffer.writeln('  <div class="app-meta">Suite: $suiteName</div>');
      buffer.writeln('</header>');
      buffer.writeln('<main class="main-content">');
      buffer.writeln('  <div class="metrics-bar">');
      buffer.writeln('    <div class="metric-item"><div class="metric-label">Celkem kontrol</div><div class="metric-value">${allFilenames.length}</div></div>');
      buffer.writeln('    <div class="metric-item"><div class="metric-label">Windows (Desktop)</div><div class="metric-value">$winCount</div></div>');
      buffer.writeln('    <div class="metric-item"><div class="metric-label">Android (Mobil)</div><div class="metric-value">$androidCount</div></div>');
      buffer.writeln('    <div class="metric-item"><div class="metric-label">Shodné páry</div><div class="metric-value">$bothCount</div></div>');
      buffer.writeln('  </div>');
      buffer.writeln('  <div class="toolbar">');
      buffer.writeln('    <div class="filter-group">');
      buffer.writeln('      <input type="text" id="filterInput" class="search-box" placeholder="Hledat milník nebo obrazovku..." oninput="filterRows()">');
      buffer.writeln('      <span id="filteredCount"></span>');
      buffer.writeln('    </div>');
      buffer.writeln('    <div class="view-toggle">');
      buffer.writeln('      <button class="toggle-btn active" id="btnBoth" onclick="setViewMode(\'both\')">Obě platformy</button>');
      buffer.writeln('      <button class="toggle-btn" id="btnWin" onclick="setViewMode(\'win\')">Pouze Desktop</button>');
      buffer.writeln('      <button class="toggle-btn" id="btnAndroid" onclick="setViewMode(\'android\')">Pouze Mobil</button>');
      buffer.writeln('    </div>');
      buffer.writeln('  </div>');

      int? lastWinLen;
      for (final name in allFilenames) {
        final winFile = winMap[name];
        final androidFile = androidMap[name];
        final winLen = winFile?.lengthSync();
        final androidLen = androidFile?.lengthSync();

        final isDuplicate = winLen != null && lastWinLen != null && winLen == lastWinLen;
        if (winLen != null) lastWinLen = winLen;

        buffer.writeln('  <div class="row-card" data-name="$name">');
        buffer.writeln('    <div class="row-header">');
        buffer.writeln('      <span class="row-title">$name</span>');
        buffer.writeln('      <div style="display: flex; gap: 6px;">');
        if (winFile != null && androidFile != null) {
          buffer.writeln('        <span class="tag tag-match">Kompletní pár</span>');
        } else {
          buffer.writeln('        <span class="tag tag-missing">Chybí ${winFile == null ? "Windows" : "Android"}</span>');
        }
        if (isDuplicate) {
          buffer.writeln('        <span class="tag tag-warn">Možná duplicita</span>');
        }
        buffer.writeln('      </div>');
        buffer.writeln('    </div>');

        buffer.writeln('    <div class="screens-split">');

        // Windows col
        buffer.writeln('      <div class="screen-col col-win">');
        buffer.writeln('        <div class="col-legend"><span>Windows (Desktop)</span><span>${winLen != null ? "${(winLen / 1024).toStringAsFixed(1)} KB" : ""}</span></div>');
        if (winFile != null) {
          final relPath = 'windows/$suiteName/${winFile.uri.pathSegments.last}';
          buffer.writeln('        <div class="img-box" onclick="showModal(\'$relPath\', \'$name (Windows Desktop)\')">');
          buffer.writeln('          <img src="$relPath" alt="$name Desktop" loading="lazy">');
          buffer.writeln('        </div>');
        } else {
          buffer.writeln('        <div class="missing-pane">Snímek nenalezen</div>');
        }
        buffer.writeln('      </div>');

        // Android col
        buffer.writeln('      <div class="screen-col col-android">');
        buffer.writeln('        <div class="col-legend"><span>Android (Mobil)</span><span>${androidLen != null ? "${(androidLen / 1024).toStringAsFixed(1)} KB" : ""}</span></div>');
        if (androidFile != null) {
          final relPath = 'android/$suiteName/${androidFile.uri.pathSegments.last}';
          buffer.writeln('        <div class="img-box" onclick="showModal(\'$relPath\', \'$name (Android Mobil)\')">');
          buffer.writeln('          <img src="$relPath" alt="$name Mobil" loading="lazy">');
          buffer.writeln('        </div>');
        } else {
          buffer.writeln('        <div class="missing-pane">Snímek nenalezen</div>');
        }
        buffer.writeln('      </div>');

        buffer.writeln('    </div>');
        buffer.writeln('  </div>');
      }

      buffer.writeln('</main>');
      buffer.writeln('<div id="imageModal" class="modal-backdrop" onclick="onBackdropClick(event)">');
      buffer.writeln('  <div class="modal-window">');
      buffer.writeln('    <div class="modal-header">');
      buffer.writeln('      <span id="modalCaption" class="modal-title"></span>');
      buffer.writeln('      <button class="modal-close" onclick="closeModal()">✕</button>');
      buffer.writeln('    </div>');
      buffer.writeln('    <div class="modal-body">');
      buffer.writeln('      <img id="modalImg" src="" alt="Detail snímku">');
      buffer.writeln('    </div>');
      buffer.writeln('  </div>');
      buffer.writeln('</div>');
      buffer.writeln('<script>');
      buffer.writeln('function showModal(src, title) {');
      buffer.writeln('  document.getElementById("modalImg").src = src;');
      buffer.writeln('  document.getElementById("modalCaption").textContent = title;');
      buffer.writeln('  document.getElementById("imageModal").classList.add("show");');
      buffer.writeln('  document.body.style.overflow = "hidden";');
      buffer.writeln('}');
      buffer.writeln('function closeModal() {');
      buffer.writeln('  document.getElementById("imageModal").classList.remove("show");');
      buffer.writeln('  document.body.style.overflow = "";');
      buffer.writeln('}');
      buffer.writeln('function onBackdropClick(e) {');
      buffer.writeln('  if (e.target.id === "imageModal") closeModal();');
      buffer.writeln('}');
      buffer.writeln('document.addEventListener("keydown", function(e) {');
      buffer.writeln('  if (e.key === "Escape") closeModal();');
      buffer.writeln('});');
      buffer.writeln('function filterRows() {');
      buffer.writeln('  const query = document.getElementById("filterInput").value.toLowerCase().trim();');
      buffer.writeln('  const rows = document.querySelectorAll(".row-card");');
      buffer.writeln('  let visible = 0;');
      buffer.writeln('  rows.forEach(r => {');
      buffer.writeln('    const match = r.getAttribute("data-name").toLowerCase().includes(query);');
      buffer.writeln('    r.style.display = match ? "" : "none";');
      buffer.writeln('    if (match) visible++;');
      buffer.writeln('  });');
      buffer.writeln('  const countElem = document.getElementById("filteredCount");');
      buffer.writeln('  countElem.textContent = query ? `(Zobrazeno: \${visible})` : "";');
      buffer.writeln('}');
      buffer.writeln('function setViewMode(mode) {');
      buffer.writeln('  document.querySelectorAll(".toggle-btn").forEach(b => b.classList.remove("active"));');
      buffer.writeln('  if (mode === "both") {');
      buffer.writeln('    document.getElementById("btnBoth").classList.add("active");');
      buffer.writeln('    document.querySelectorAll(".screens-split").forEach(s => s.style.gridTemplateColumns = "1fr 1fr");');
      buffer.writeln('    document.querySelectorAll(".col-win").forEach(c => c.style.display = "");');
      buffer.writeln('    document.querySelectorAll(".col-android").forEach(c => c.style.display = "");');
      buffer.writeln('  } else if (mode === "win") {');
      buffer.writeln('    document.getElementById("btnWin").classList.add("active");');
      buffer.writeln('    document.querySelectorAll(".screens-split").forEach(s => s.style.gridTemplateColumns = "1fr");');
      buffer.writeln('    document.querySelectorAll(".col-win").forEach(c => c.style.display = "");');
      buffer.writeln('    document.querySelectorAll(".col-android").forEach(c => c.style.display = "none");');
      buffer.writeln('  } else if (mode === "android") {');
      buffer.writeln('    document.getElementById("btnAndroid").classList.add("active");');
      buffer.writeln('    document.querySelectorAll(".screens-split").forEach(s => s.style.gridTemplateColumns = "1fr");');
      buffer.writeln('    document.querySelectorAll(".col-win").forEach(c => c.style.display = "none");');
      buffer.writeln('    document.querySelectorAll(".col-android").forEach(c => c.style.display = "");');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln('</script>');
      buffer.writeln('</body>');
      buffer.writeln('</html>');

      final galleryFile = File('test_outputs/screenshots/gallery.html');
      await galleryFile.writeAsString(buffer.toString());
      AppLogger.l.i('[Visual Gallery] Generated dashboard: ${galleryFile.path}');
    } catch (e, st) {
      AppLogger.l.w('[Visual Gallery] Failed to generate gallery.html', error: e, stackTrace: st);
    }
  }

  /// Prints a consolidated checklist report to the console
  void printReport() {
    final buffer = StringBuffer();
    buffer.writeln('\n📊 ================================================');
    buffer.writeln('📋 SCREEN VISITS & SCREENSHOT COVERAGE REPORT');
    buffer.writeln('====================================================');
    
    buffer.writeln('\n🚶 Screen Visit Checklist:');
    for (final screen in targetScreens) {
      final visited = _visitedScreens.contains(screen);
      buffer.writeln('  [${visited ? "x" : " "}] $screen');
    }

    buffer.writeln('\n📸 Screenshot Capture Checklist:');
    for (final screen in targetScreens) {
      final captured = _screenshottedScreens.contains(screen);
      final files = _screenshotsByScreen[screen] ?? [];
      final fileList = files.isNotEmpty ? ' (${files.join(", ")})' : '';
      buffer.writeln('  [${captured ? "x" : " "}] $screen$fileList');
    }

    // Identify gaps
    final unvisited = targetScreens.difference(_visitedScreens);
    final unscreenshotted = targetScreens.difference(_screenshottedScreens);

    if (unvisited.isNotEmpty || unscreenshotted.isNotEmpty) {
      buffer.writeln('\n⚠️ COVERAGE GAPS DETECTED:');
      if (unvisited.isNotEmpty) {
        buffer.writeln('  • Unvisited Screens: ${unvisited.join(", ")}');
      }
      if (unscreenshotted.isNotEmpty) {
        buffer.writeln('  • Unscreenshotted Screens: ${unscreenshotted.join(", ")}');
      }
    } else {
      buffer.writeln('\n🎉 EXCELLENT! 100% Coverage Achieved (All screens visited and screenshotted).');
    }
    buffer.writeln('====================================================\n');

    AppLogger.l.i(buffer.toString());
  }

  /// Clear tracking state
  void reset() {
    _visitedScreens.clear();
    _screenshottedScreens.clear();
    _screenshotsByScreen.clear();
  }
}
