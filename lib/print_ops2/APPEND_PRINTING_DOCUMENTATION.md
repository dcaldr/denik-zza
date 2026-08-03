# Append Printing System Documentation

**Feature:** print_ops2 Append Printing  
**Purpose:** Technical documentation for developers implementing append printing functionality  
**Last Updated:** July 21, 2026

### Changelog
- **2026-07-21**: Records box bottom border now sits at page bottom (footer callback) instead of hugging last record. Implemented via footer border fallback after `pw.Flexible` approach failed with SpanningWidget assertion.
- **2026-08-03**: Problem setting for append print
---

## Overview

The append printing system enables printing new medical records onto previously printed paper by making already-printed content transparent. This conserves paper during events where records are continuously added throughout the day. As of 2026, the system supports both single-page and multi-page append printing, with advanced transparency logic and per-page analysis.

## Problem setting 
> **what gets printed to the paper should not get printed again to aviod smears blurs and similar, append print and full print should produce same results in the end**
1) pages have "decorations" that should be printed exactly once 
   1. for first page its header(s), footer and box around records 
   2. for additional pages its footer and box around records
2) appends can be 
   1. in same page 
   2. creating only new page(s)
   3. in same and creating new pages 
3) tests 
   - append print and full print can differ in some scenarios in color ie. if p1 printed and p2 new records --> append print will have p1 blank, full print will have both 
      1. this means that tests can verify samness without counting for color
      2. but then there must be some tests that account for proper color usage 
   - due to changes we cannot rely on "13 records == 1page" we must verify it before using 
4) future 
   - there will be option for per event printing
     - similar to current but it will have + name column and wont have same header 

## Core Concept

### Physical Process
1. User generates initial print with records A, B
2. Later, new record C needs to be added
3. User puts the previously printed paper back in printer
4. System generates new print job where A, B are transparent, C is visible
5. Result: Same paper now contains A, B, C

### Technical Implementation
- **Transparency**: Already-printed content is rendered with `hiddenColor = PdfColor(0, 0, 0, 0)`. This is implemented for both single and multi-page documents.
- **State Tracking**: Records track `isPrinted` status; Person tracks `wasPrinted`.
- **Record Validation**: Only chronological record order is validated. The system does not allow append if there are no records, even if the header is printed.
- **Records Box Layout**: The records container uses `pw.Border` with only left/right/top sides. The bottom border is drawn in the `footer` callback, which always renders at the page bottom. This ensures the visual "box" extends to the page bottom regardless of record count. Note: `pw.Flexible` cannot be used because `MultiPage.postProcess()` treats it as a SpanningWidget, causing assertion failures.

---

## Append Validation Logic

### Validation Approach

The system validates **chronological record order** and ensures that all printed records are at the start of the list. If there are gaps (an unprinted record followed by a printed one), append is not allowed. The code logs and asserts if records are not sorted chronologically.

#### ✅ **SAFE TO APPEND:**
```dart
// Scenario 1: Adding chronologically after printed records
Records: [A(printed), B(printed)] → Adding C(new, after B)
Result: APPEND OK - hide A,B; print C

// Scenario 2: All records unprinted
Records: [A(unprinted), B(unprinted)] → Modifying A or adding C
Result: APPEND OK - print all visible records
```

#### ❌ **REQUIRES FULL REPRINT:**
```dart
// Scenario 1: Insertion in middle of printed sequence
Records: [A(printed), B(printed), C(printed)] → Adding Ab(between A & B)
Result: REPRINT REQUIRED - paper cannot be changed retroactively

// Scenario 2: Modifying printed records  
Records: [A(printed), B(printed)] → Modifying A
Result: REPRINT REQUIRED - printed content cannot be changed

// Scenario 3: First print ever
Records: [] → Adding A
Result: REPRINT REQUIRED - no previous paper exists

// Scenario 4: No person header printed
Person: [wasPrinted = false] → Any operation
Result: REPRINT REQUIRED - no base to append to
```

### Record Validation Rules

The system validates only the chronological integrity of records:

```dart
bool canAppend() {
  // 1. Must have person header previously printed
  if (!person.wasPrinted) return false;
  
  // 2. Validate record chronological sequence
  isRecordsOk(); 
  if (_recordStatus == OkCodes.broken) return false;
  
  return true;
}
```

**Record Sequence Validation:**
- Records must be sorted chronologically (oldest first)
- Once a record is marked `isPrinted = true`, all subsequent records in time must also be printed
- **Broken state**: Any gap where `isPrinted = false` followed by `isPrinted = true` in chronological order

---

## Multi-Page Support

### Multi-Page Support

**Current Implementation:**
- Uses `pw.MultiPage` for both full and append print modes.
- Append logic applies transparency to already-printed content on a per-page basis.
- Multi-page append printing is fully supported, including header hiding, page counting, and transparent masking per page.

**Implementation Strategy:**
- Print mode selection is handled in the UI and controller logic (currently only full and append modes are implemented).
- Shared content builders are used for both modes.
- Header differentiation for page 1 vs. subsequent pages is partially implemented; per-page header logic is planned for future refinement.

---

## Architecture & Abstractions

### Consistent Abstraction Pattern

The system uses a consistent abstraction pattern for all PDF components:

```dart
// Base abstractions
abstract class PdfHeaderSection {
  pw.Widget buildHeader();
}

abstract class PdfRecordRow {
  pw.Widget buildRow();
}

// Per-person implementations
class PersonPdfHeaderSection extends PdfHeaderSection {
  final MemoryOsoba osoba;
  final List<MemoryOmezeni>? omezeniList;
  final List<MemoryLek>? lekList;
  
  // Builds unified header including restrictions
  @override
  pw.Widget buildHeader() { /* person info + restrictions */ }
}

class PersonPdfRecordRow extends PdfRecordRow {
  final MemoryZaznam record;
  
  @override
  pw.Widget buildRow() { /* chronological record display */ }
}
```

### Design Decisions

**Why restrictions are in header:**
- Restrictions only apply to per-person printing
- Per-event printing will have different header structure
- Avoids over-abstraction of person-specific features

**Why only record validation:**
- Headers are treated as atomic units (print all or none)
- PDF library handles page breaks and layout
- Simpler, more reliable than complex state tracking

---

## State Management

### Simplified Status Tracking

```dart
enum OkCodes {
  unprinted,  // All records not printed
  printed,    // All records printed in chronological order
  broken,     // Mixed state - chronological integrity violated
  unset,      // Not yet evaluated
}

class GeneratePdfTemplate {
  MemoryOsoba? _osoba;
  List<MemoryZaznam>? _zaznamList;
  OkCodes _recordStatus = OkCodes.unset;
  
  bool canAppend() {
    if (!(_osoba?.wasPrinted ?? false)) return false;
    isRecordsOk();
    return _recordStatus != OkCodes.broken;
  }
}
```

**Removed Complexity:**
- No separate restriction status tracking  
- No page-level validation
- No header change detection beyond person.wasPrinted
- No complex multi-page state management

---

## Business Rules

### Print Modes

1. **Full Print Mode**
  - Prints complete document from scratch
  - Marks everything as printed after completion

2. **Append Print Mode**
  - Adds new records using transparency logic
  - Supported for both single and multi-page documents

**Note:** Only full and append print modes are currently implemented. "Print All People" and "Quick Copy" modes are not present in the codebase as of 2026.

### Event-Based Workflow

**Recommended Usage:**
1. Print initial records immediately as events occur
2. Use append printing for additional records
3. Validate record sequence before each append
4. Fall back to full reprint if chronological integrity broken

**Validation Focus:**
- Ensure chronological record order maintained
- Prevent modifications to already-printed records
- Maintain paper conservation while ensuring accuracy
```dart
// Scenario 1: Insertion in middle of printed sequence
Records: [A(printed), B(printed), C(printed)] → Adding Ab(between A & B)
Result: REPRINT REQUIRED - paper cannot be changed retroactively

// Scenario 2: Modifying printed records  
Records: [A(printed), B(printed)] → Modifying A
Result: REPRINT REQUIRED - printed content cannot be changed

// Scenario 3: Name or restrictions change after printing
Person: [Name(printed), Restrictions(printed)] → Changing name OR any restriction
Result: REPRINT REQUIRED - header unit invalidated

// Scenario 4: First print ever
Records: [] → Adding A
Result: REPRINT REQUIRED - no previous paper exists

// Scenario 5: User-requested reset
Previous print marked as "start from scratch"
Result: REPRINT REQUIRED - user feedback override
```

### 2. What Records/Headers to Hide?

#### Header Logic by Page Type

**Page 1 Header (Name + Restrictions Combined)**
- **Content**: Person details + all restrictions/medications
- **Treated as single unit** - cannot partially hide
- **Hide when**: Appending to existing page 1 AND person was previously printed
- **Show when**: Creating new page 1 OR first print ever
- **Change invalidation**: ANY change to name OR restrictions invalidates entire print

**Page 2+ Headers (Simplified)**  
- **Content**: Name + Age/Birthdate only (no restrictions)
- **Hide when**: Appending to existing page N AND person was previously printed on page N
- **Show when**: Creating new page N OR first time printing page N

#### Header Visibility Rules
```dart
// Page 1 header visibility
if (isAppendingToExistingPage1 && osoba.wasPrinted) {
  hideHeader(); // Make transparent
} else {
  showHeader(); // Always visible on new pages
}

// Page 2+ header visibility  
if (isAppendingToExistingPageN && pageN.wasPrinted) {
  hideSimplifiedHeader();
} else {
  showSimplifiedHeader();
}
```

#### Records Section
- **Hide individual records** where `record.isPrinted == true`
- **Show individual records** where `record.isPrinted == false`
- **Maintain chronological order** - gaps allowed but order preserved

### 3. Multi-Page Handling (Future)

Complex scenarios for multi-page documents:

#### Append to Existing Page
- New records fit on existing page with printed content
- **Hide printed content** (including headers if page was previously printed)
- **Show new content** on same page

#### Append + New Pages  
- Some new records fit on existing page, others require new pages
- **Hide printed content** on existing page (including existing page header)
- **Show full headers** on entirely new pages
- Create entirely new pages for overflow

#### New Pages Only
- Existing pages completely full, all new content goes to new pages
- **Don't modify existing pages** at all
- **Show full headers** on new pages (Page 1 style for first new page, simplified for subsequent)

---

## State Management

### Status Tracking with OkCodes

```dart
enum OkCodes {
  unprinted,  // All items in category not printed
  printed,    // All items in category printed  
  broken,     // Mixed state - some printed, some not
  unset,      // Not yet evaluated
}
```

### State Fields in GeneratePdfTemplate

```dart
class GeneratePdfTemplate {
  // Page 1 header (name + restrictions as single unit)
  OkCodes _page1HeaderStatus = OkCodes.unset;     // Combined name + restrictions
  
  // Individual page tracking for multi-page
  Map<int, OkCodes> _pageStatus = {};             // Per-page print status
  
  // Records status  
  OkCodes _recordStatus = OkCodes.unset;          // Records status

  // Validation methods
  bool canAppend()                    // Main entry point
  void isPage1HeaderOk()              // Validates name + restrictions as unit
  void isRecordsOk()                  // Validates chronological record sequence
  void isPageHeaderOk(int pageNum)    // Validates specific page header
}
```

**Key Changes from Current Implementation:**
- Removed separate `_omezeniStatus`, `_lekStatus`, `_allRestrictionsStatus`
- Added `_page1HeaderStatus` for combined name + restrictions
- Added `_pageStatus` map for multi-page header tracking

### State Validation Flow --needs review, aligment 

```dart
bool canAppend() {
  // 1. Check if we have any previous print to append to
  if (!hasAnyPreviousPrint()) return false;
  
  // 2. Validate page 1 header consistency (name + restrictions)
  isPage1HeaderOk();
  if (_page1HeaderStatus == OkCodes.broken) return false;
  
  // 3. Validate records chronological consistency
  isRecordsOk(); 
  if (_recordStatus == OkCodes.broken) return false;
  
  // 4. Check for name/restriction changes that invalidate print
  if (hasHeaderChangesAfterPrint()) return false;
  
  // 5. Validate page-specific scenarios for multi-page
  for (int pageNum in getAffectedPages()) {
    isPageHeaderOk(pageNum);
    if (_pageStatus[pageNum] == OkCodes.broken) return false;
  }
  
  return true;
}
```

---

## Business Rules

### Print Modes

1. **Print Person (Entire/Full)**
   - Prints all records for one person from scratch
   - Resets all `wasPrinted` flags before printing
   - Uses standard PDF generation without transparency logic
   - Marks everything as printed after successful completion
   - Used for complete record printouts or when append is not possible

2. **Append Print Person**
   - Adds new records to existing printout using transparency
   - **Requires specialized computation logic** beyond simple printing:
     - Complex validation of what can be appended
     - Transparency rendering for already-printed content
     - Chronological insertion conflict detection
     - Multi-page append scenario handling
   - May be disabled if validation fails
   - Primary mode during active events

3. **Print All People** 
   - Prints records for all people (full print mode)
   - Option to include people without records
   - Batch operation for end-of-event
   - Always uses full print logic (no append)

4. **Quick Copy Mode** (Future)
   - Reprints existing content without changing print status
   - Used for creating backup copies
   - Bypasses append logic entirely

### Event-Based Workflow

**Recommended Usage:**
1. Print records immediately as events occur ("get it to paper fast")
2. Use append printing for additional records throughout event
3. Don't wait until event end for bulk printing

**Why This Matters:**
- Field conditions require immediate paper documentation
- Paper supplies may be limited 
- Multiple staff may need access to printed records
- Digital backups may not be available/reliable

### User Feedback Requirements

After each print job, the system collects user feedback via a confirmation dialog with four options:
1. **All went well** → Mark all as printed
2. **Reprint the job** → Retry same print job
3. **Don't mark as printed but continue** → Keep current state
4. **Mark all as unprinted** → Reset all flags (reset logic is not fully implemented in the database as of 2026)

**Why User Feedback Is Critical:**
- Automatic detection cannot catch all physical errors
- Paper jams, wrong orientation, wrong paper type
- User may insert wrong previous printout
- Print quality issues (low ink, misalignment)

---

## Implementation Status

### ✅ Currently Implemented
- Basic state tracking with OkCodes
- Chronological validation logic
- Abstract interfaces for different printing modes
- Font loading and PDF generation infrastructure
- Simple/Full printing: Standard PDF generation
- Append print computation engine: Transparency rendering for already-printed content, multi-page support, and per-page analysis
- Print mode selection UI (full/append)
- User feedback system: Post-print confirmation dialog with four options

### ❌ Missing or Partial Components
- **Full Print Reset**: No explicit UI or controller logic to reset all `isPrinted` flags before a full print
- **Print Queue Management**: No print queue or job management
- **Manual Override UI**: No UI for manual toggle of print flags
- **Automated Testing**: Comprehensive unit/integration tests for append logic are still needed

### 🚨 Known Bugs
- **Infinite recursion** in setter methods (critical)
- **Incomplete interface implementation** in PrintPdfRestrictions
- **Type safety issues** with dynamic typing

---

## Future Enhancements

### Per-Event Printing Mode
Alternative to per-person printing:
- Multiple people per page in columnar format
- Columns: Name, Birthdate, Record Details
- Used for event-wide record keeping

### Quick Copy Mode  
Special printing mode:
- Prints entire pages without changing print status
- Used for creating backup copies
- Doesn't affect append logic state

### Advanced Multi-Page Append
Complex scenarios for large record sets:
- Intelligent page break handling
- Header repetition on new pages
- Page numbering with append considerations

---

## Implementation Requirements

### Print Mode Selection API
```dart
enum PrintMode {
  entirePerson,     // Full reprint (reset all print status)
  appendPerson,     // Append new content (complex computation)
  allPeople,        // Print all people (full mode only)
  quickCopy,        // Reprint without changing print status
}

class GeneratePdfTemplate {
  Future<List<pw.Page>> getPdfPages({
    required MemoryOsoba osoba,
    required PrintMode mode,          // NEW: Explicit mode selection
    List<MemoryOmezeni>? omezeniList,
    List<MemoryLek>? lekList,  
    List<MemoryZaznam>? zaznamList,
  })
}
```

### Mode-Specific Processing
```dart
Future<List<pw.Page>> getPdfPages(...) async {
  switch (mode) {
    case PrintMode.entirePerson:
      return await _generateFullPrint(...);     // Simple, standard logic
      
    case PrintMode.appendPerson:
      return await _generateAppendPrint(...);   // Complex computation engine
      
    case PrintMode.allPeople:
      return await _generateBatchPrint(...);    // Batch processing
      
    case PrintMode.quickCopy:
      return await _generateQuickCopy(...);     // Copy without status change
  }
}
```

### Append Print Computation Engine
**Key Point**: Append printing requires sophisticated computation logic beyond simple PDF generation:

```dart
Future<List<pw.Page>> _generateAppendPrint(...) async {
  // Step 1: Validate append possibility
  if (!canAppend()) throw AppendNotPossibleException();
  
  // Step 2: Calculate content visibility per page  
  final visibilityMap = await _calculateContentVisibility();
  
  // Step 3: Apply transparency to printed content
  final processedContent = await _applyTransparencyLogic(visibilityMap);
  
  // Step 4: Handle multi-page append scenarios
  final pages = await _generatePagesWithAppendLogic(processedContent);
  
  return pages;
}
```

### UI Updates for Print Mode Selection
```dart
// PersonSelectionScreen with multiple print options
ListTile(
  title: Text('${person.jmeno} ${person.prijmeni}'),
  trailing: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // Full Print Button
      IconButton(
        icon: Icon(Icons.print),
        tooltip: 'Print Entire Person',
        onPressed: () => _navigateToPrint(person, PrintMode.entirePerson),
      ),
      // Append Print Button (conditional)
      if (_canAppendPrint(person))
        IconButton(
          icon: Icon(Icons.add_to_photos),  
          tooltip: 'Append New Records',
          onPressed: () => _navigateToPrint(person, PrintMode.appendPerson),
        ),
    ],
  ),
)
```

---

## Developer Notes

### Testing Append Logic

Automated tests for append logic, multi-page support, and feedback flows are recommended but not yet present in the codebase. Manual testing is currently required for validation.

### Debugging State Issues
```dart
// Add logging to track state changes
Logger().d('Omezeni status: $_omezeniStatus');
Logger().d('Lek status: $_lekStatus'); 
Logger().d('All restrictions: $_allRestrictionsStatus');
Logger().d('Records status: $_recordStatus');
```

### Integration with Main App
When integrating with main application:
1. Replace demo data with real database queries
2. Implement user feedback collection UI
3. Add proper error handling and user messaging
---

## Implementation Examples

### Basic PDF Generation with Abstractions

```dart
// Create person header with restrictions
final headerSection = PersonPdfHeaderSection(
  osoba, 
  omezeniList: restrictions, 
  lekList: medications
);

// Convert records to rows
final recordRows = records?.map((r) => PersonPdfRecordRow(r)).toList();

// Generate page with single bordered box around all records
final page = pw.Page(
  theme: await _loadFonts(),
  build: (context) => pw.Column(
    children: [
      PrintPdfHeader(headerSection).buildHeader(),
      pw.SizedBox(height: 5),
      if (recordRows != null && recordRows.isNotEmpty)
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(
              width: kPdfBorderWidth,
              color: GeneratePdfTemplate.headerPrimaryColor,
            ),
          ),
          padding: const pw.EdgeInsets.all(kPdfRecordsPadding),
          child: pw.Column(
            children: recordRows.expand((row) => [
              row.buildRow(),
              pw.SizedBox(height: kPdfHeaderRecordsGap),
            ]).toList()..removeLast(),
          ),
        ),
    ],
  ),
);
```

### Future Multi-Page Implementation

```dart
// Full print mode using pw.MultiPage
pdf.addPage(pw.MultiPage(
  build: (context) => buildAllContentWidgets(request),
  header: (context) => buildHeaderForPage(context.pageNumber, patient),
));

// Append mode using existing pw.Page
pdf.addPage(pw.Page(
  build: (context) => buildWithTransparency(request),
));
```

---

## Development Notes

### Key Files
- `generate_pdf_template.dart` - Main PDF generation logic (simplified validation)
- `pdf_header_section.dart` - Header abstractions (person-specific includes restrictions)  
- `pdf_record_row.dart` - Record row abstractions
- `print_pdf_header.dart` - Header rendering wrapper

### Migration Notes
- **Fixed**: Infinite recursion in setters (critical bug)
- **Simplified**: Removed complex header/page validation  
- **Unified**: Restrictions moved into PersonPdfHeaderSection
- **Reverted**: Record layout from per-record boxing back to single Container+Column (July 2026)
- **Prepared**: Architecture ready for multi-page implementation using `pw.MultiPage`

### Testing Focus
- Chronological record sequence validation
- Append vs. full print decision logic
- Header rendering with/without restrictions
- Record transparency rendering

---

## References

- **Main Report**: `/docs/reports/print2report.md` - High-level analysis and issues
- **Demo Implementation**: `dev_main.dart` - Working example with test data
- **Core Logic**: `generate_pdf_template.dart` - Simplified state management and validation
- **TODO Items**: `todo.md` - Known limitations and planned improvements

---

## Manual Override (Správa stavu)

The Print State Management page (`PrintStateManagementPage`) provides manual control over print flags as a fallback when automatic tracking produces incorrect state:

- **Person-level toggle**: Toggle `wasPrinted` flag. Unmarking a printed person cascades to all their records.
- **Record-level toggle**: Toggle individual `isPrinted` flags. Unmarking cascades to all chronologically-later records, preserving the contiguous-prefix invariant that `isRecordsOk()` requires.
- **Bulk actions**: "Označit vše" (mark all printed) and "Odznačit vše" (reset all) with confirmation dialogs.
- **Impact preview**: Before destructive toggles, the UI shows how many records will be affected and whether append will still be possible.
- **Append indicator**: Each person card shows whether append mode is available after the current flag state.

**Access**: Print Center → "Správa stavu" card.

**Key files**:
- `print_state_management_page.dart` — main page
- `print_state_controller.dart` — ChangeNotifier with cascade logic
- `widgets/person_print_state_card.dart` — per-person expandable card
- `widgets/record_print_toggle_row.dart` — per-record toggle row
- `models/toggle_impact.dart` — cascade impact preview data class
- `models/person_print_state.dart` — per-person state snapshot

---

*This documentation reflects the implementation as of February 2026. Focus on record validation only, leveraging dart_pdf's built-in capabilities for layout and pagination.*

---

## Changelog

### July 19, 2026 - Record Layout Reverted to Single Box

**What changed:**
- Record layout reverted from per-record boxing (each record in its own bordered box) back to single Container+Column (all records in one bordered box)
- `PrintPdfRecords` class deleted (dead code after revert)
- Added `pdf_document` and `pdf_graphics` as dev_dependencies for PDF structure testing
- Added regression tests to prevent silent layout overrides

**Before (per-record boxing):**
```dart
// Each record had its own bordered box
for (final row in recordRows) {
  content.add(
    pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(width: kPdfBorderWidth, color: borderColor),
      ),
      padding: const pw.EdgeInsets.all(kPdfRecordsPadding),
      child: row.buildRow(),
    ),
  );
  content.add(pw.SizedBox(height: kPdfHeaderRecordsGap));
}
```

**After (single Container+Column):**
```dart
// All records in one bordered box
final childWidgets = <pw.Widget>[];
for (final row in recordRows) {
  childWidgets.add(row.buildRow());
  childWidgets.add(pw.SizedBox(height: kPdfHeaderRecordsGap));
}
if (childWidgets.isNotEmpty) {
  childWidgets.removeLast(); // remove trailing gap
}
content.add(
  pw.Container(
    decoration: pw.BoxDecoration(
      border: pw.Border.all(width: kPdfBorderWidth, color: borderColor),
    ),
    padding: const pw.EdgeInsets.all(kPdfRecordsPadding),
    child: pw.Column(children: childWidgets),
  ),
);
```

**Why:**
- Per-record boxing was introduced in commit `386f1e5` (May 25 2026) and replaced the proven `PrintPdfRecords` single-box approach
- The single-box approach was used successfully for 2 years (Jul 2024 – May 2026)
- `pw.Column` is a spanning widget (`flex.dart:527` — `canSpan => direction == Axis.vertical`) that splits across pages automatically
- `pw.Container` delegates `canSpan` to its child via `StatelessWidget` chain (`widget.dart:268-272`)
- The three-pass append algorithm was designed to work with the single-box approach
- Double-border at page splits is expected behavior — each paper sheet is viewed independently

**Files changed:**
- `lib/print_ops2/generate_pdf_template.dart` — Two code locations updated (getPdfPages and _generateBasePdf)
- `lib/print_ops2/print_pdf_records.dart` — Deleted (dead code)
- `test/print_ops2/pdf_section_builders_test.dart` — Removed tests for deleted class
- `test/print_ops2/pdf_structure_regression_test.dart` — New regression tests added
- `lib/utils/mode_coordinator.dart` — Centralized keepLast constant
- `test/utils/capturing_system_interface.dart` — Uses centralized constant
- `integration_test/flutter_test_config.dart` — Uses centralized constant
- `pubspec.yaml` — Added pdf_document and pdf_graphics dev_dependencies
