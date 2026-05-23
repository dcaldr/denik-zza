# Navigator.push Refactoring Map
**Scanned**: lib/screens2/ directory (all subdirectories)  
**Total Active Calls**: 26 (1 commented out)  
**Route Naming Convention**: PascalCase screen class name (e.g., `EventList`, `ParticipantDetailPage`)  
**Generation Date**: 2026-05-23

---

## Summary Statistics

| Metric | Count |
|--------|-------|
| Total Navigation Calls Found | 27 |
| Active Push/PushReplacement Calls | 26 |
| Commented Out Calls | 1 |
| Unique Destination Screens | 13 |
| Files with Navigation Logic | 11 |
| Conditional Navigation Branches | 0 |

---

## Destination Screens Reference

| Screen Class | Route Name | File Path | Navigation Type |
|--------------|-----------|-----------|-----------------|
| `EventList` | `EventList` | lib/screens2/event_list.dart | Standard |
| `EventRegistrationForm` | `EventRegistrationForm` | lib/screens2/event_registration_form.dart | Standard |
| `ActionDetail` | `ActionDetail` | lib/screens2/event_detail.dart | Standard |
| `ParticipantDetailPage` | `ParticipantDetailPage` | lib/screens2/participant_detail.dart | Standard |
| `ParticipantRegistrationPage` | `ParticipantRegistrationPage` | lib/screens2/participant_registration_form.dart | Standard |
| `ParticipantListScreen` | `ParticipantListScreen` | lib/screens2/participant_list_screen.dart | Standard |
| `ParticipantEditPage` | `ParticipantEditPage` | lib/screens2/participant_edit_page.dart | Standard w/ Return Value |
| `NewRecordPage` | `NewRecordPage` | lib/screens2/new_record/new_record_page.dart | Standard w/ Return Value |
| `NewIntakeFormImproved` | `NewIntakeFormImproved` | lib/screens2/intake_form_improved.dart | Standard |
| `PrintCenterPage` | `PrintCenterPage` | lib/print_ops2/print_center.dart | Standard |
| `CsvImportScreen` | `CsvImportScreen` | lib/screens2/csv/import_screen.dart | Standard w/ Return Value |
| `CsvReviewTableOverviewScreen` | `CsvReviewTableOverviewScreen` | lib/screens2/csv/table_overview_screen.dart | Standard w/ Return Value |
| `CsvImportSummaryScreen` | `CsvImportSummaryScreen` | lib/screens2/csv/summary_screen.dart | Standard |
| `PersonAndModeFlowPage` | `PersonAndModeFlowPage` | lib/print_ops2/person_mode_flow_page.dart | Standard (ChangeNotifierProvider wrapped) |
| `FileViewerScreen` | `FileViewerScreen` | lib/screens2/widgets/file_viewer_screen_widget.dart | Standard |

---

## Complete Navigation Map

### 1. **event_registration_form.dart**

#### Location 1.1 - Line 107
**Type**: `pushReplacement`  
**Source Context**: After successfully creating a new event (POST action)  
**Trigger**: Form submission success handler after database insert  
**Destination**: `EventList`  
**Route Name**: `EventList`  
**Return Value**: None (replacement)  

```dart
// Context (lines 105-109):
            if (!mounted) return;
            Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (context) => EventList()));
          }
        } else {
```

#### Location 1.2 - Line 122
**Type**: `pushReplacement`  
**Source Context**: After successfully updating an existing event  
**Trigger**: Form submission success handler after database update  
**Destination**: `EventList`  
**Route Name**: `EventList`  
**Return Value**: None (replacement)  

```dart
// Context (lines 120-125):
          if (updateResult > 0) {
            Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (context) => EventList()));
          }
        }
```

---

### 2. **event_list.dart**

#### Location 2.1 - Line 144
**Type**: `push`  
**Source Context**: "Nová akce" (New Event) button in drawer menu  
**Trigger**: `onTap` of ListTile titled "Nová akce"  
**Destination**: `EventRegistrationForm`  
**Route Name**: `EventRegistrationForm`  
**Return Value**: None  

```dart
// Context (lines 142-147):
  void _navigateToEventRegistration(BuildContext context) {
    Navigator.push(context,
        MaterialPageRoute(builder: (context) => const EventRegistrationForm()));
  }
```

#### Location 2.2 - Line 149
**Type**: `push`  
**Source Context**: Event list item tap (event detail/quick view)  
**Trigger**: User taps on event in list to view details  
**Destination**: `ActionDetail`  
**Route Name**: `ActionDetail`  
**Return Value**: None  
**Parameters**: `action: action` (MemoryAction passed to constructor)  

```dart
// Context (lines 148-154):
  void _navigateToActionDetail(BuildContext context, MemoryAction action) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ActionDetail(action: action)),
    );
  }
```

---

### 3. **event_detail.dart**

#### Location 3.1 - Line 125
**Type**: COMMENTED OUT  
**Status**: Inactive (planning phase, not implemented)  
**Destination**: `EditActionPage` (hypothetical, not yet created)  

```dart
// Context (lines 123-130):
            //TODO: could  be rewritten to prefill new action
            icon: Icon(Icons.edit),
            onPressed: null,
            // onPressed: () {
            //   Navigator.push(
            //     context,
            //     MaterialPageRoute(builder: (context) => const EditActionPage()),
            //   );
            // },
```

#### Location 3.2 - Line 204
**Type**: `push`  
**Source Context**: "Přidat účastníka" (Add Participant) FAB button within event detail  
**Trigger**: Floating action button press for adding participant to current event  
**Destination**: `ParticipantRegistrationPage`  
**Route Name**: `ParticipantRegistrationPage`  
**Return Value**: None  

```dart
// Context (lines 202-210):
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) =>
                                          const ParticipantRegistrationPage()),
                                );
```

---

### 4. **csv/summary_screen.dart**

#### Location 4.1 - Line 30
**Type**: `pushReplacement`  
**Source Context**: CSV import finalization/completion  
**Trigger**: After CSV import data review completes and is confirmed  
**Destination**: `CsvImportSummaryScreen`  
**Route Name**: `CsvImportSummaryScreen`  
**Return Value**: None (replacement)  
**Parameters**: `result: CsvFinalizeResult`, `importFileLabel: String`  

```dart
// Context (lines 27-34):
  }) {
    return Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => CsvImportSummaryScreen(
          result: result,
          importFileLabel: importFileLabel,
        ),
```

---

### 5. **csv/import_screen.dart**

#### Location 5.1 - Line 26
**Type**: `push`  
**Source Context**: Static factory method `.open()` for launching CSV import flow  
**Trigger**: External code calls `CsvImportScreen.open(context)`  
**Destination**: `CsvImportScreen`  
**Route Name**: `CsvImportScreen`  
**Return Value**: `Future<CsvFinalizeResult?>` (nullable result type)  

```dart
// Context (lines 23-31):
  static Future<CsvFinalizeResult?> open(BuildContext context) {
    return Navigator.of(context).push<CsvFinalizeResult?>(
      MaterialPageRoute<CsvFinalizeResult?>(
        builder: (BuildContext context) => const CsvImportScreen(),
      ),
    );
  }
```

#### Location 5.2 - Line 256
**Type**: `push`  
**Source Context**: CSV import table overview navigation (after CSV file parsed)  
**Trigger**: User advances from file selection → parsed data review table  
**Destination**: `CsvReviewTableOverviewScreen`  
**Route Name**: `CsvReviewTableOverviewScreen`  
**Return Value**: `Future<CsvFinalizeResult?>` (result of finalization)  
**Parameters**: `payload: CsvReviewPayload`  

```dart
// Context (lines 253-261):
    final CsvFinalizeResult? result =
        await Navigator.of(context).push<CsvFinalizeResult?>(
      MaterialPageRoute<CsvFinalizeResult?>(
        builder: (BuildContext context) => CsvReviewTableOverviewScreen(
          payload: payload,
        ),
```

---

### 6. **widgets/participant_list_item.dart**

#### Location 6.1 - Line 36
**Type**: `push`  
**Source Context**: Participant list item tap (ListTile onTap)  
**Trigger**: User taps on participant name/tile in list  
**Destination**: `ParticipantDetailPage`  
**Route Name**: `ParticipantDetailPage`  
**Return Value**: None  
**Parameters**: `participant: MemoryOsoba` passed to constructor  

```dart
// Context (lines 33-45):
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ParticipantDetailPage(
                participant: osoba,
              ),
            ),
          );
        },
```

#### Location 6.2 - Line 63
**Type**: `push`  
**Source Context**: Detail button press (FilledButton) in participant list item  
**Trigger**: User taps "Detail" button on participant row  
**Destination**: `ParticipantDetailPage`  
**Route Name**: `ParticipantDetailPage`  
**Return Value**: None  
**Parameters**: `participant: MemoryOsoba` passed to constructor  

```dart
// Context (lines 59-72):
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ParticipantDetailPage(
                      participant: osoba,
                    ),
                  ),
                );
              },
              child: const Text('Detail'),
```

---

### 7. **widgets/app_drawer.dart** (8 navigations)

#### Location 7.1 - Line 216
**Type**: `push`  
**Source Context**: "Nová akce" (New Event) drawer menu item  
**Trigger**: Drawer menu item onTap (with preceding `Navigator.pop(context)`)  
**Destination**: `EventRegistrationForm`  
**Route Name**: `EventRegistrationForm`  
**Return Value**: None  

```dart
// Context (lines 213-223):
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (context) => const EventRegistrationForm()),
        );
      },
```

#### Location 7.2 - Line 232
**Type**: `push`  
**Source Context**: "Seznam akcí" (Event List) drawer menu item  
**Trigger**: Drawer menu item onTap (with preceding `Navigator.pop(context)`)  
**Destination**: `EventList`  
**Route Name**: `EventList`  
**Return Value**: None  

```dart
// Context (lines 228-238):
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => EventList()),
        );
      },
```

#### Location 7.3 - Line 275
**Type**: `push`  
**Source Context**: "Seznam účastníků" (Participant List) drawer menu item  
**Trigger**: Drawer ListTile onTap (conditional on hasEvent, with `Navigator.pop`)  
**Destination**: `ParticipantListScreen`  
**Route Name**: `ParticipantListScreen`  
**Return Value**: None  
**Conditional**: Only enabled when `hasEvent == true`  

```dart
// Context (lines 271-283):
      onTap: hasEvent
          ? () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ParticipantListScreen(),
                ),
              );
            }
          : null,
```

#### Location 7.4 - Line 307
**Type**: `push`  
**Source Context**: "Registrovat nového" (Register New Participant) drawer menu item  
**Trigger**: Drawer ListTile onTap (conditional on hasEvent, with `Navigator.pop`)  
**Destination**: `ParticipantRegistrationPage`  
**Route Name**: `ParticipantRegistrationPage`  
**Return Value**: None  
**Conditional**: Only enabled when `hasEvent == true`  

```dart
// Context (lines 303-315):
      onTap: hasEvent
          ? () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const ParticipantRegistrationPage()),
              );
            }
          : null,
```

#### Location 7.5 - Line 337
**Type**: `push`  
**Source Context**: "Importovat CSV" (Import CSV) drawer menu item  
**Trigger**: Drawer ListTile onTap (conditional on hasEvent, with `Navigator.pop`)  
**Destination**: `CsvImportScreen`  
**Route Name**: `CsvImportScreen`  
**Return Value**: None  
**Conditional**: Only enabled when `hasEvent == true`  

```dart
// Context (lines 333-345):
      onTap: hasEvent
          ? () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const CsvImportScreen()),
              );
            }
          : null,
```

#### Location 7.6 - Line 387
**Type**: `push`  
**Source Context**: "Nový záznam" (New Record) drawer menu item  
**Trigger**: Drawer ListTile onTap (conditional on enabled state, with `Navigator.pop`)  
**Destination**: `NewRecordPage`  
**Route Name**: `NewRecordPage`  
**Return Value**: None  
**Conditional**: Enabled state varies (likely based on intake/event phase)  

```dart
// Context (lines 383-395):
      onTap: enabled
          ? () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const NewRecordPage()),
              );
            }
          : null,
```

#### Location 7.7 - Line 421
**Type**: `push`  
**Source Context**: "Príjmovní formulář" (Intake Form) drawer menu item  
**Trigger**: Drawer ListTile onTap (conditional on enabled state, with `Navigator.pop`)  
**Destination**: `NewIntakeFormImproved`  
**Route Name**: `NewIntakeFormImproved`  
**Return Value**: None  
**Conditional**: Enabled state varies (likely intake phase only)  

```dart
// Context (lines 417-429):
      onTap: enabled
          ? () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const NewIntakeFormImproved()),
              );
            }
          : null,
```

#### Location 7.8 - Line 466
**Type**: `push`  
**Source Context**: "Tisk" (Print) drawer menu item  
**Trigger**: Drawer ListTile onTap (conditional on hasEvent state, with `Navigator.pop`)  
**Destination**: `PrintCenterPage`  
**Route Name**: `PrintCenterPage`  
**Return Value**: None  
**Conditional**: Only enabled when `hasEvent == true`  

```dart
// Context (lines 462-474):
      onTap: hasEvent
          ? () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const PrintCenterPage()),
              );
            }
          : null,
```

---

### 8. **participant_detail.dart** (3 navigations)

#### Location 8.1 - Line 97
**Type**: `push` (with await for return value)  
**Source Context**: Edit button (IconButton) on participant detail screen  
**Trigger**: User taps edit icon button  
**Destination**: `ParticipantEditPage`  
**Route Name**: `ParticipantEditPage`  
**Return Value**: `bool` (true if participant was edited, triggers refresh)  
**Parameters**: `participant: MemoryOsoba` passed to constructor  

```dart
// Context (lines 93-108):
            IconButton(
              key: const Key('ParticipantDetail_edit_button'),
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final result = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) =>
                        ParticipantEditPage(participant: widget.participant),
                  ),
                );
                // If participant was edited, refresh the data
                if (result == true && context.mounted) {
                  _fetchRecords(); // This also refreshes participant data
```

#### Location 8.2 - Line 152
**Type**: `push` (with await for return value)  
**Source Context**: "Nový záznam" (New Record) button on participant detail  
**Trigger**: FilledButton.icon press for adding new medical record  
**Destination**: `NewRecordPage`  
**Route Name**: `NewRecordPage`  
**Return Value**: `bool` (true if record was added, triggers refresh)  
**Parameters**: `participant: MemoryOsoba` passed to constructor  

```dart
// Context (lines 148-165):
                FilledButton.icon(
                  key: const Key('ParticipantDetail_newRecord_button'),
                  onPressed: _isParticipantValid
                      ? () async {
                          final result = await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) =>
                                  NewRecordPage(participant: widget.participant),
                            ),
                          );
                          // If a record was added, refresh the records list
                          if (result == true && context.mounted) {
                            _fetchRecords();
```

#### Location 8.3 - Line 176
**Type**: `push`  
**Source Context**: Print button/action on participant detail (PersonAndModeFlowPage wrapped)  
**Trigger**: User initiates print flow for participant records  
**Destination**: `PersonAndModeFlowPage`  
**Route Name**: `PersonAndModeFlowPage`  
**Return Value**: None  
**Special**: Wrapped in `ChangeNotifierProvider.value()` with `PrintCenterController`  
**Parameters**: `initialParticipant: MemoryOsoba`  

```dart
// Context (lines 172-189):
                          final service = PrintCenterService();
                          final controller = PrintCenterController(service);
                          controller.init();
                          if (context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChangeNotifierProvider.value(
                                  value: controller,
                                  child: PersonAndModeFlowPage(
                                    initialParticipant: widget.participant,
                                  ),
```

---

### 9. **participant_list_screen.dart** (2 navigations)

#### Location 9.1 - Line 196
**Type**: `push`  
**Source Context**: "Přidat nového" (Add New) participant button  
**Trigger**: User taps button to add new participant  
**Destination**: `ParticipantRegistrationPage`  
**Route Name**: `ParticipantRegistrationPage`  
**Return Value**: None  

```dart
// Context (lines 192-205):
  void _navigateToAddParticipant(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ParticipantRegistrationPage(),
      ),
    );
  }
```

#### Location 9.2 - Line 207
**Type**: `push`  
**Source Context**: Event detail view (from participant list toolbar/menu)  
**Trigger**: User navigates to current event details  
**Destination**: `ActionDetail`  
**Route Name**: `ActionDetail`  
**Return Value**: None  
**Parameters**: `action: _currentAction!` (non-null assertion, guarded by null check)  

```dart
// Context (lines 206-214):
  void _navigateToActionDetail(BuildContext context) {
    if (_currentAction == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ActionDetail(action: _currentAction!),
      ),
    );
  }
```

---

### 10. **new_record/new_record_page.dart** (2 navigations)

#### Location 10.1 - Line 311
**Type**: `push`  
**Source Context**: Print flow initiation from new record creation page  
**Trigger**: User activates print mode after creating/editing medical record  
**Destination**: `PersonAndModeFlowPage`  
**Route Name**: `PersonAndModeFlowPage`  
**Return Value**: None  
**Special**: Wrapped in `ChangeNotifierProvider()` (creates new controller instance)  
**Parameters**: `initialParticipant: MemoryOsoba`  

```dart
// Context (lines 307-320):
  void _openPrintFlow(PrintMode mode) {
    if (_selectedParticipant == null || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (_) {
            final ctrl = PrintCenterController(PrintCenterService());
            ctrl.init();
            return ctrl;
          },
          child: PersonAndModeFlowPage(
```

#### Location 10.2 - Line 613
**Type**: `push`  
**Source Context**: Participant edit from intake callback (onParticipantTapped)  
**Trigger**: User taps on participant in intake form to edit/view details  
**Destination**: `ParticipantEditPage`  
**Route Name**: `ParticipantEditPage`  
**Return Value**: None  
**Parameters**: `participant: MemoryOsoba (variable p)`  

```dart
// Context (lines 609-620):
            onParticipantTapped: (MemoryOsoba p) {
              // Navigate to participant edit page
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ParticipantEditPage(participant: p),
                ),
              );
            },
```

---

### 11. **new_record/new_record_page_dialogs.dart**

#### Location 11.1 - Line 174
**Type**: `push`  
**Source Context**: File viewing/inspection in new record dialog  
**Trigger**: User selects file to view (PDF, image, or other attachment from record)  
**Destination**: `FileViewerScreen`  
**Route Name**: `FileViewerScreen`  
**Return Value**: None  
**Parameters**: `initialFilePath: String`  

```dart
// Context (lines 170-182):
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FileViewerScreen(
          initialFilePath: filePath,
        ),
      ),
    );
  }
```

---

## Navigation Flow Analysis

### Primary Workflows

**Event Management Workflow**:
```
EventList → EventRegistrationForm (new) → EventList (replacement)
         → ActionDetail (view details)
```

**Participant Management Workflow**:
```
EventList → ParticipantListScreen
         → ParticipantRegistrationPage (new)
         → ParticipantDetailPage (view)
           → ParticipantEditPage (edit, returns bool)
           → NewRecordPage (add medical record, returns bool)
           → PersonAndModeFlowPage (print)
```

**Medical Records Workflow**:
```
ParticipantDetailPage → NewRecordPage (add record)
                     → FileViewerScreen (view attachments)
                     → PersonAndModeFlowPage (print)
```

**Intake Workflow**:
```
AppDrawer → NewIntakeFormImproved (phase-restricted)
          → ParticipantEditPage (inline edit)
```

**CSV Import Workflow**:
```
AppDrawer → CsvImportScreen (awaitable)
          → CsvReviewTableOverviewScreen (awaitable)
          → CsvImportSummaryScreen (replacement)
```

**Print Workflow**:
```
AppDrawer → PrintCenterPage
OR
ParticipantDetailPage → PersonAndModeFlowPage
OR
NewRecordPage → PersonAndModeFlowPage
```

### Return Value Handling

**Screens with return values** (expecting bool or custom result):
- `ParticipantEditPage` → returns `bool`
- `NewRecordPage` → returns `bool`
- `CsvImportScreen` → returns `CsvFinalizeResult?`
- `CsvReviewTableOverviewScreen` → returns `CsvFinalizeResult?`

**Refresh Logic**: When `result == true && context.mounted`, callers invoke:
- `_fetchRecords()` (ParticipantDetailPage)
- Data refresh callbacks

---

## Conditional Navigation Summary

**No conditional branches detected** - All navigations route to a single, deterministic destination.

**Conditional Enablement** (phase-based):
- `ParticipantListScreen`, `ParticipantRegistrationPage`, `CsvImportScreen` - enabled when `hasEvent == true`
- `NewRecordPage`, `NewIntakeFormImproved` - enabled based on phase/state

---

## Phase Restrictions (Future Schema)

| Drawer Item | Phase Restriction | Enabled Condition |
|-------------|-------------------|------------------|
| Nová akce | None | Always |
| Seznam akcí | None | Always |
| Seznam účastníků | PreEvent+ | `hasEvent == true` |
| Registrovat nového | PreEvent+ | `hasEvent == true` |
| Importovat CSV | PreEvent+ | `hasEvent == true` |
| Nový záznam | Event | `enabled` (phase-based) |
| Príjmovní formulář | Intake | `enabled` (phase-based) |
| Tisk | Event+ | `hasEvent == true` |

