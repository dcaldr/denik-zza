# V1 Needs Testing: Mobile & Responsive Viewports

> Skipped for now per project decision. Focus remains on desktop workflow testing and core business logic coverage. Mobile, tablet, and dynamic window resize testing will be addressed in a dedicated responsive testing cycle.

---

### 1. Intake Mobile PageView (`lib/screens2/widgets/intake_main_content.dart`)
* **Behavior:** When viewport width is `< 600px`, the side-by-side desktop layout collapses into a horizontal 2-page `PageView`.
  - **Page 1:** Participant Registration / Intake Form.
  - **Page 2:** Medical Document Viewer (`FileViewerScreenWidget`).
* **Needs Testing Later:**
  - Page navigation via left/right chevron arrow buttons (`_goToPreviousPage`, `_goToNextPage`).
  - Page navigation via bottom dot indicator taps (`_clickableDot`).
  - Horizontal touch swipe gestures between pages.
  - Automatic keyboard focus dismissal (`FocusScope.of(context).unfocus()`) when transitioning between pages.

---

### 2. New Record Viewport Breakpoints (`lib/screens2/new_record/`)
* **Behavior:** Controlled by `AppBreakpoints.compactHeight` (`700px`) and `AppBreakpoints.isMobile` (`< 600px`):
  - **Desktop Expanded (`width >= 900` AND `height > 700`):**
    - Renders `NewRecordHealthChipWrap` with expandable allergy and medication chips.
    - Inline note `TextField`.
  - **Compact / Mobile (`height <= 700` or `width < 900`):**
    - Collapses health information into `NewRecordHealthBadges`.
    - Modal bottom sheet `NewRecordHealthBottomSheet` for reading full allergy/medication notes.
    - Modal bottom sheet `showPoznamkaBottomSheet` (triggered by yellow sticky note icon) for editing notes.
* **Needs Testing Later:**
  - Pumping at `Size(1280, 800)` to exercise `NewRecordHealthChipWrap` and the `+N` overflow chip badge.
  - Pumping at mobile/compact sizes (`Size(400, 800)` and `Size(800, 600)`) to exercise `NewRecordHealthBottomSheet` and `showPoznamkaBottomSheet`.

---

### 3. Aggregated Print Mobile Layout (`lib/print_ops2/aggregated_print_page.dart`)
* **Behavior:** When width is `< 600px`:
  - Switches from top action bar to a mobile vertical layout.
  - Separate mobile "Select All" checkbox row.
  - Separate mobile bottom print button container.
* **Needs Testing Later:**
  - Pumping `AggregatedPrintPage` at phone dimensions (`Size(400, 800)`).
  - Verifying mobile "Select All" toggle and bottom print trigger.

---

### 4. Dynamic Desktop Window Resizing & Split-Screen Multitasking
* **Needs Testing Later:**
  - Window resizing on desktop (Windows, Linux, macOS) crossing the `900px` and `600px` breakpoints while form fields are dirty.
  - Verifying no text controller state loss or scroll position jumps occur during responsive rebuilds.
