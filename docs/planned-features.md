# Planned Features Roadmap 2026-05-20

This document outlines the planned future features for Deník ZZA. It serves as a high-level requirements guide for developers.

---

## Main Features

### 1. Audit Logging & Journaling
* **Asynchronous Execution:** All logging processes run in the background (non-blocking) to ensure the user interface remains responsive.
* **Human and Machine Readable:** Logs are saved in formats that are easily read by paramedics for manual audits and parsed by systems for automated analysis.
* **Reconstructible Event History:** Captures complete details of major database state mutations to allow full reconstruction of events:
  * **New Participant:** Log creation with initial details.
  * **Edit Participant:** Log field changes, tracking both old and new values.
  * **Deletion:** Since medical records must be preserved for legal/safety reasons, the system does not perform straight deletions. Instead, it marks participants as deleted/archived in the journal.
* **State Recovery:** Provides a recovery screen using the journal to restore or audit data.

### 2. Tags System
* **Keyed Tags:** Allows users to create key-value pairings (e.g. `oddíl:1` or `chatka:5`) to structure groups, housing, and units.
* **Label Tags:** Allows simple value-less tags for flags/attributes (e.g. `Plavec`, `Bezlepková`, `Vlažná strava`).
* **Search & Filters:** Enables direct searching by tags (e.g., searching for `oddíl:1` returns all participants matching that key-value pair; searching `Plavec` filters all swimmers).
* **Tag Synonyms & Mappings (Nice-to-have):** Allows defining synonyms to group related tags (e.g., mapping `vedouci:a` to alias `oddil:1`).

### 3. Server-Client Sync (Phone ↔ PC)
* **Incident Recording:** During the camp event, paramedics use their mobile devices to write and append *new* medical records.
* **Setup Phase:** The coordinator PC pushes the connection configuration/name, the selected event, and the list of registered participants (including their historical records) to mobile devices.
* **Persistent Connection:** The PC stores the connection name in the database so that it persists across PC restarts, allowing multiple mobile devices to reconnect.
* **Connection & Multi-Phone Discovery Flow:**
  * **Input:** The coordinator inputs a simple, unique connection name (e.g., `"Tabor_ZZA_2026"`) on the PC.
  * **Automatic Discovery (mDNS/NSD):** The PC starts a sync server and advertises it on the local Wi-Fi network using the connection name as the service identifier. Mobile devices scan the Wi-Fi network, discover the service with that name, and resolve the PC's IP address automatically.
  * **Manual Fallback:** If local discovery is blocked, the PC displays its local IP address (e.g. `192.168.1.50`) next to the connection name, allowing paramedics to type the address manually into their phones.
  * **Handling Multiple Phones:** The PC server accepts concurrent connections (e.g. via HTTP/WebSockets). Each phone connects and syncs its local records independently.
* **Append-Only Sync Flow (KISS ID Resolution):**
  1. **PC-to-Mobile Push:** PC sends the event and participant database to mobile devices.
  2. **Offline Incident Logging:** Paramedics log new records on mobile. To prevent ID conflicts, the mobile database assigns temporary IDs starting at a high offset (e.g., `13000+`).
  3. **Mobile-to-PC Push:** Mobile uploads new records to the PC.
  4. **PC Resolution:** PC processes the records, inserts them into its database, and assigns canonical, sequential PC-side IDs.
  5. **Mobile Database Sync:** The PC sends back the records in their final format. The mobile app replaces its temporary records (ID >= 13000) with the actual PC-assigned IDs.
* **Multi-Phone Collision Safety:** 
  * Because each mobile device manages its temporary IDs locally (independent of other devices) and uploads them within its own isolated sync session, there are **no primary key collisions** on the PC.
  * When Phone A uploads a temporary record with ID `13000`, the PC saves it as a new sequential ID (e.g., `50`) and tells Phone A to update `13000 -> 50`.
  * When Phone B uploads its own temporary record with ID `13000`, the PC saves it as a new sequential ID (e.g., `51`) and tells Phone B to update `13000 -> 51`.
  * The PC then broadcasts the updated records to all connected phones, so Phone B safely receives Phone A's record (with ID `50`), which does not conflict with Phone B's local `13000+` range.
* **Manual Sync Hook:** Mobile devices sync/push these new records back to the PC (manually enabled per event).

### 4. Mass Eligibility (Způsobilost) Upload
* **Flow:** Executed after the participant CSV upload has completed.
* **Filename Parsing:** The system accepts bulk document uploads (medical confirmations) and attempts to parse the filenames (handling snake_case, camelCase, spaces, underscores, and dashes) to isolate names and surnames.
* **Matching Algorithm:** Parses and compares name fragments with registered event participants.
* **Review & Confirmation Interface:** Displays a table matching files to participants before final association, categorizing relations:
  * **1:1 Matches (Perfect):** Exactly one file matches exactly one participant.
  * **0:1 Matches (No File):** Participant has no matching file (acceptable).
  * **1:0 Matches (Orphan File):** A file is uploaded but doesn't match any registered participant (Problem/Requires manual assignment).
  * **2+:1 Matches (Ambiguous):** A file matches multiple participants, such as siblings with the same surname (Problem/Requires selection).

### 5. Extended Export & Printing Options
* **Human-Readable Formats:** Export files directly to XLSX (Excel tables), PDFs, and more types of printing layouts.
* **Per-Event Record Printing:** In addition to printing medical records *per person*, the system supports bulk exporting and printing of all medical logs *per event* (all incident logs of the camp event compiled chronologically).

### 6. Per-Event and Global Settings
* **Global Settings:** User and device preferences (e.g., interface density, default printing formats, and theme layouts).
* **Per-Event Settings:** Event-specific toggles, feature rules (e.g., event-specific printing modes), and custom paramedic contact lists.

---

## Minor Features

### 7. Calendar & Scheduled Follow-up Reminders
* **Incident Follow-ups:** Allows paramedics to schedule follow-up check-ups (e.g., re-checking temperature, checking swelling from a sting, changing bandages) directly from the **New Record** screen.
* **Medication Schedules:** General calendar reminders for participants needing regular medication.
* **High-Visibility Alerts:** Prominent visual signals when a scheduled check-up or medication window is active.

### 8. Checklist Integration
* **Keyword Guideline Checklists:** Integration of keyword-triggered checklists based on common injury/illness response guidelines to assist paramedics in standardizing treatments.

### 9. Birthday Reminders & Export
* **Per-Event Setting:** Optional feature, configured per event (default is ON).
* **New Record Badge:** Displays a birthday badge or indicator on the **New Record** creation screen for a participant if today is their birthday.
* **Dashboard Indicator:** Highlights active birthdays on the central dashboard.
* **Birthday Overview & Export:** Provides a view to list and export/print all participant birthdays occurring within the date range of the event.
