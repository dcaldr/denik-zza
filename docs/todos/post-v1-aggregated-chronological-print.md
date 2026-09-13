# Post-v1 TODO: Aggregated Multi-Person Chronological Print Layout Engine called Per-event printing 

**Target Release:** Post-v1  
**Category:** Print Feature / Architectural Enhancement  
**Origin:** Print System Audit & Alignment (2026-09-13)

---

## Background & Discrepancy

In `lib/print_ops2/aggregated_print_page.dart` (lines 99 & 140), UI copy states:
> *"Agregovaný tisk: záznamy budou řazeny podle času napříč osobami."*  
> (Aggregated print: records will be ordered chronologically across all persons).

However, the current generation implementation in `PrintCenterController.generateAggregatedPdf()` (`lib/print_ops2/print_center_controller.dart` lines 287–347) currently outputs sequential individual participant reports (`[Person A: Record 1, Record 2], [Person B: Record 1]`) because `GeneratePdfTemplate` only knows how to lay out single-person cards.

Interestingly, `PrintCenterController.fetchAggregatedRecords()` (lines 482–495) already implements the multi-person record interleaving and chronological sorting logic, but it has no multi-person PDF layout template to render it.

---

## Architectural Work Needed Post-v1

To deliver true event-level chronological logs across participants:
1. **Layout Components**:
   - Create `EventPdfHeaderSection` (event title, date range, camp metadata).
   - Create `EventPdfRecordRow` with a dedicated `"Jméno a příjmení"` column to identify which participant each medical entry belongs to.
   - Create `EventPdfTemplate` capable of multi-page rendering across participants.
2. **Controller Wiring**:
   - Wire `fetchAggregatedRecords` into `generateAggregatedPdf` to feed the new `EventPdfTemplate`.
3. **Alternative Product Decision**:
   - If batch printing of individual participant cards is actually what medical staff prefer on site, permanently update the UI text in `aggregated_print_page.dart` to:
     `"Hromadný tisk: vytiskne jednotlivé karty vybraných účastníků."`
