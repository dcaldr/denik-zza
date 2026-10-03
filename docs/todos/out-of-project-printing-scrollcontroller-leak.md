# Out-of-Project Investigation: `package:printing` Undisposed `ScrollController` in `PdfPreviewCustom`

**Target Release:** Post-v1 / Upstream Fix  
**Category:** External Dependency Defect / Memory Leak  
**Origin:** Leak Tracker Suite Audit (2026-10-03)  
**Package:** `printing` (version `^5.15.0`)  
**Status:** Documented / Local test ignore applied in PDF preview tests

---

## 1. Problem Summary

During `leak_tracker` integration testing (`flutter test --dart-define=LEAK_TRACKING=true`), tests mounting `PdfPreview` (such as `test/print_ops2/responsive_layouts_test.dart`) report a `notDisposed` memory leak for `ScrollController`.

Investigation of the stack trace revealed that the leak originates inside `package:printing`:
* **File:** `package:printing/src/preview/custom.dart:130`
* **Class:** `PdfPreviewCustomState`

```dart
class PdfPreviewCustomState extends State<PdfPreviewCustom> {
  ...
  final scrollController = ScrollController();
  final transformationController = TransformationController();
  ...
  @override
  void dispose() {
    transformationController.dispose();
    previewUpdate?.cancel();
    super.dispose(); // BUG: scrollController.dispose() is never called!
  }
}
```

---

## 2. Impact & Architectural Evaluation

* **Impact on App:** Minimal in production (disposal of the controller unregisters listeners, but here it's an internal controller scoped to the preview lifetime). However, in automated testing, `leak_tracker` enforces strict zero-undisposed invariants and fails the test run.
* **Our Project Code:** There is no missing `dispose()` in our application codebase. The controller is instantiated privately inside `PdfPreviewCustomState` and cannot be injected, accessed, or disposed from outside.
* **Local Test Mitigation:** In tests rendering `PdfPreview`, `ScrollController` is locally added to `LeakTesting.settings.withIgnored(classes: ['ScrollController'])` so general app leak tracking remains strict while avoiding failures caused by this upstream bug.

---

## 3. Action Items / Upstream Remediation

1. Verify if this issue is already reported on [DavBfr/dart-pdf](https://github.com/DavBfr/dart-pdf/issues).
2. If not reported, file an issue / submit a PR upstream to add `scrollController.dispose();` inside `PdfPreviewCustomState.dispose()`.
3. When a new version of `printing` is released with the fix, update `pubspec.yaml` and remove the local ignore in tests.
