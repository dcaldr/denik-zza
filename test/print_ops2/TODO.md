# TODO: Deepen PDF/Printing Flow Tests

Now that we have `pdf_document` + `pdf_graphics` as dev_dependencies,
we need to significantly expand test coverage for the printing pipeline.

## Unit Tests (test/print_ops2/) — PDF logic, no UI needed

- [ ] Timestamp resolution — verify timestamps appear in extracted PDF text
      API: `PdfTextExtractor.extract(doc, 0).text.contains('10:30')`
- [ ] Page break correctness — count pages, verify content across splits
      API: `PdfDocument.open(bytes).pageCount` + `PdfTextExtractor`
- [ ] Font rendering — verify Czech characters (řčňůěář) in extracted text
      API: `PdfTextExtractor.extract(doc, 0).text.contains('řčň')`
- [ ] Multi-page stress tests — 50+ records, verify content per page
      API: `PdfDocument.open(bytes).page(i)` + text extraction
- [ ] Undefined actions / edge cases — empty records, null fields, corrupted state
      API: Generate PDF with edge cases, verify no crash
- [ ] Append mode edge cases — first print vs append, canAppend validation
      API: `GeneratePdfTemplate.analyzeAndBuildAppend()` + page count assertions

## Widget Tests (test/print_ops2/) — UI layout, mocked services

- [ ] maskPrintedRecords + Container+Column interaction
      Pattern: `testWidgets()` + `tester.pumpWidget()` + `FakePrintCenterService`
- [ ] Border visibility in append mode — transparent vs visible strokes
      API: `RecordingPdfDevice` → `PdfStrokePathCommand` count

## Integration Tests (integration_test/) — real app, real DB

- [ ] Race conditions — concurrent prints, isolate safety
      Pattern: Robot pattern, real app process, `CapturingSystemInterface`
- [ ] User edits after print — record modifications, timestamp changes
      Pattern: Print flow → edit flow → verify UI state
- [ ] Append full workflow — select person → choose append mode → confirm
      Pattern: `PrintCenterRobot` → `PersonModeFlowRobot`

## Manual/Visual (test/print_ops2/manual_verification/)

- [ ] Golden file baseline tests — visual regression
      Pattern: Generate PDFs to disk, human inspection
