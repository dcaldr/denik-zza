# print_ops2 — append & full printing

Multi-page PDF printing for the Deník ZZA medical records. Append mode reprints already-printed paper: previously printed content is rendered transparent so it is never re-inked.

## Core idea

Full print and every append pass share **one layout** (`GeneratePdfTemplate._buildMultiPage`). They differ only in *ink visibility*:

- full print — everything visible, borders on every page
- append — already-printed content transparent (`kPdfTransparentColor`), borders only on pages being (re)printed

Visibility is decided **at paint time** by `PdfPageScopedDecoration` (a `pw.BoxDecoration` subclass). It reads `context.pageNumber`, which is only valid inside the paint phase, so layout is identical across passes while each printed page shows only its own ink.

## Append flow

`GeneratePdfTemplate.analyzeAndBuildAppend()` runs three passes over the shared layout:

1. **Baseline** — render only printed content → existing page count
2. **Probe** — add first unprinted record → does it fit on the last page?
3. **Final** — render with `transparentHeader` / `maskPrintedRecords` / `borderedPages` set from the analysis

Append is allowed only when the printed prefix is chronologically consistent (`isRecordsOk()`); the header must already be printed (`osoba.wasPrinted`).

## Key files

- `generate_pdf_template.dart` — shared `_buildMultiPage` factory, passes, `_renderDoc`
- `pdf_page_scoped_decoration.dart` — paint-time border visibility
- `pdf_constants.dart` — `kPdfPrimaryColor`, `kPdfTransparentColor`
- `pdf_header_section.dart`, `pdf_record_row.dart` — header + record row builders
- `print_center_controller.dart` — orchestrates analysis, exposes `analyzeAppendScenario()`
- `print_center_service.dart` — updates `isPrinted`/`wasPrinted` flags in DB
- `widgets/append_instruction_dialog.dart` — "insert correct paper" instructions
- `print_state_management_page.dart` — manual flag override (`person_print_state_card.dart`, `record_print_toggle_row.dart`)

## Tests

`test/print_ops2/` (187 tests). Key files:

- `append_full_alignment_test.dart` — full vs append layout parity (page count, record positions, borders, ink)
- `multipage_append_test.dart`, `multipage_integration_test.dart`, `multipage_persistence_ext_test.dart`, `multipage_comprehensive_edge_cases_test.dart` — append analysis & multi-page behavior
- `append_logic_test.dart`, `append_pdf_output_test.dart`, `full_print_border_test.dart`, `pdf_section_builders_test.dart` — validation, output, borders, builders
- `print_state_controller_test.dart`, `print_state_widgets_test.dart` — manual override

Run: `flutter test test/print_ops2/` (uses `HardcodedTestSetup`).

## Rules

- Widgets never touch the DB directly — via `PrintCenterController` → `PrintCenterService`
- Use `AppLogger.l`, not `print()`
- Never change full-print output: append tests assert parity with it
