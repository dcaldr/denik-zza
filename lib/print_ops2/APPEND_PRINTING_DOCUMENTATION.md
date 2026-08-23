# Append Printing System Documentation

**Feature:** print_ops2 Append Printing  
**Last Updated:** 2026-08-03

## Problem setting

> What gets printed to the paper should not get printed again, to avoid smears/blurs. Append print and full print should produce the same result in the end.

1) Pages have "decorations" that should be printed exactly once:
   1. page 1 — header(s), footer, box around records
   2. additional pages — footer, box around records
2) Appends can be:
   1. in the same page
   2. creating only new page(s)
   3. both same page and new pages
3) Tests:
   - append and full print may differ in color (e.g. p1 printed, p2 new → append prints p1 blank, full prints both). Parity tests must therefore not count color; separate tests assert color usage.
   - do not rely on "13 records == 1 page"; verify it before use.
4) Future: per-event printing (adds name column, different header).

## Architecture

Full print and every append pass share **one layout**: `GeneratePdfTemplate._buildMultiPage()`. Passes differ only in ink visibility, configured by `_PdfRenderConfig`:

| config | transparentHeader | maskPrintedRecords | borderedPages |
|---|---|---|---|
| `fullPrint` | false | false | null (all pages) |
| `probePass` | — | — | {} (no borders) |
| append final | true | true | pages being (re)printed |

Visibility is decided **at paint time** by `PdfPageScopedDecoration` (subclass of `pw.BoxDecoration`). `MultiPage.build()` runs once with a page-less context where `context.pageNumber` throws; the paint phase re-runs per page slice with a valid `pageNumber`, so the decoration decides border color (primary vs `kPdfTransparentColor`) per page. Same layout in every pass → append and full print cannot diverge.

- Already-printed records: `color = isPrinted && maskPrintedRecords ? kPdfTransparentColor : headerPrimaryColor`
- Header: `transparentHeader ? kPdfTransparentColor : primary`
- Bottom border drawn in a footer callback so the records "box" reaches the page bottom regardless of record count. `pw.Flexible` is unusable here — `MultiPage.postProcess()` treats it as a SpanningWidget and asserts.

## Append flow

`GeneratePdfTemplate.analyzeAndBuildAppend()` — three passes:

1. **Baseline** — render only printed content → existing page count
2. **Probe** — add first unprinted record → does it fit on the last page?
3. **Final** — render with append config → `AppendBuildResult` + `AppendAnalysis`

## Validation

- Append allowed only if `person.wasPrinted` and record sequence is chronologically consistent (`isRecordsOk()`): printed records must form a contiguous prefix. A gap (unprinted followed by printed) → broken → append refused, full reprint required.
- Nothing may change after printing: inserting into a printed sequence, editing a printed record, or changing name/restrictions invalidates the print.

## Manual override

`PrintStateManagementPage` (Print Center → "Správa stavu") toggles flags when automatic tracking is wrong:

- Person `wasPrinted` toggle — unmarking cascades to all records
- Record `isPrinted` toggle — unmarking cascades to chronologically-later records, preserving the contiguous-prefix invariant
- Bulk "Označit vše" / "Odznačit vše" with confirmation
- Impact preview before destructive toggles (how many records affected, append still possible?)

Files: `print_state_management_page.dart`, `print_state_controller.dart`, `widgets/person_print_state_card.dart`, `widgets/record_print_toggle_row.dart`, `models/toggle_impact.dart`, `models/person_print_state.dart`.

## Known limitations

- No print queue / retry — print errors give snackbar feedback only
- Full-print "start from scratch" reset of all flags is user-driven via manual override, not automatic

## Key files

- `generate_pdf_template.dart` — shared layout + three-pass append
- `pdf_page_scoped_decoration.dart` — paint-time border visibility
- `pdf_constants.dart` — `kPdfPrimaryColor`, `kPdfTransparentColor`
- `pdf_header_section.dart`, `pdf_record_row.dart`
- `print_center_controller.dart`, `print_center_service.dart`
- `widgets/append_instruction_dialog.dart`

## Changelog

- **2026-08-03** — Append/full parity: single `_buildMultiPage` shared by all passes; paint-time decoration (`PdfPageScopedDecoration`) replaces per-pass layout differences. Parity tests in `test/print_ops2/append_full_alignment_test.dart`.
- **2026-07-21** — Records box bottom border moved to page bottom (footer callback); `pw.Flexible` failed with SpanningWidget assertion.
- **2026-07-19** — Record layout reverted to single bordered `Container+Column` (per-record boxing in `386f1e5` dropped); `PrintPdfRecords` deleted.
- **2026-07-??** — Header unifies name + restrictions (`PersonPdfHeaderSection`).
