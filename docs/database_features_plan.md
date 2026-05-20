# Database Schema Changes Plan 2026-05-20

> [!IMPORTANT]
> **Codebase Reality Check & KISS Principle:** 
> We keep changes before release strictly limited to existing tables where delaying them would cause major schema refactoring. Any new tables or runtime configurations are postponed until their features are implemented.

---

## Do Now (Pre-Tracking Schema Modifications)

These are the only changes we make to the existing database schema before locking it for tracking. They modify existing tables to support upcoming offline storage.

### 1. Soft Deletion Support
To support archiving and soft-deletions of medical records and participants without deleting historical data:
* **Modify `Participants` Table:**
  * Add: `BoolColumn get isDeleted => boolean().withDefault(const Constant(false))()`
* **Modify `Records` Table:**
  * Add: `BoolColumn get isDeleted => boolean().withDefault(const Constant(false))()`
  * *Why now:* Standardizing soft-delete flags on core tables now prevents us from having to run data-backfill migrations on populated tables later.

### 2. Mobile Sync Tracking & PC Persistence (For Offline Appending)
To support offline record logging and manual sync to the PC:
* **Modify `Records` Table:**
  * Add: `BoolColumn get isSynced => boolean().withDefault(const Constant(false))()`
  * *Why now:* Mobile devices need a persistent way to track which local records have already been pushed to the coordinator PC, preventing duplicate uploads during sync retries.
  * *ID Collision Resolution Flow (No UUID needed):* 
    1. Mobile device receives the database copy from the PC.
    2. Mobile device appends records offline using a local ID offset starting at `13000` (e.g., `13001`, `13002...`) to avoid conflicting with PC-generated IDs.
    3. Mobile uploads its records (with the temporary `id >= 13000` and `isSynced = false`) to the PC.
    4. The PC inserts the records, generating true, sequential, PC-side IDs.
    5. The PC syncs the records back to the mobile device in their final format. The mobile device replaces the temporary `id >= 13000` rows with the finalized PC-assigned ID rows.
  * *Multi-Phone Collision Resolution:*
    * Because each mobile device manages its temporary IDs locally (independent of other devices) and uploads them within its own isolated sync session, there are **no primary key collisions** on the PC.
    * When Phone A uploads a temporary record with ID `13000`, the PC saves it as a new sequential ID (e.g., `50`) and tells Phone A to update `13000 -> 50` locally.
    * When Phone B uploads its own temporary record with ID `13000`, the PC saves it as a new sequential ID (e.g., `51`) and tells Phone B to update `13000 -> 51` locally.
    * The PC then broadcasts the updated records to all connected phones, so Phone B safely receives Phone A's record (with ID `50`), which does not conflict with Phone B's local `13000+` range.
* **Modify `ZzaActions` (Events) Table:**
  * Add: `TextColumn get syncConnectionName => text().nullable()()`
  * *Why now:* We must store the sync connection/session name in the database so it survives PC restarts, allowing mobile clients to reconnect automatically without losing connection settings.
  * Add: `BoolColumn get enableBirthdayReminders => boolean().withDefault(const Constant(true))()` (Configured per event, default is ON).
  * Add: `IntColumn get recordPrintMode => integer().withDefault(const Constant(1))()`
    * *Why now:* Allows configuring printing mode settings per event. 
    * *Options:* `1` = Per Participant (Default), `2` = Per Event (Chronological consolidated logs).

---

## Can Wait (Post-Tracking Additions)

These features can wait until their active development begins. They either require creating completely new tables (which is a trivial, safe migration later) or require zero schema changes.

### 3. Relational Tags System (Replacing Camp Units)
* **Can Wait Because:** Adding new tables is a low-risk migration.
* **Future Migration:** When the tags feature is built, the migration script will:
  1. Create the `Tags` and `ParticipantTags` tables.
  2. Read the legacy `campUnit` from `Participants`, insert them as unique tags, and create the join mappings.
  3. Drop the `campUnit` column from `Participants`.
  * *Benefit of waiting:* Keeps the current code compiling and working without breaking the existing `campUnit` logic before release.

### 4. Tag Synonyms Table
* **Can Wait Because:** It is a brand-new table referencing `Tags`.
* **Future Migration:** Create `TagSynonyms` table when the synonym mapping UI is built.

### 5. Audit Journal Table
* **Can Wait Because:** It is a brand-new table.
* **Future Migration:** Create `AuditLogs` table when the audit logging and state recovery screen is built.

### 6. Calendar & Scheduled Follow-up Reminders
* **Can Wait Because:** It is a brand-new table.
* **Future Migration:** Create `ScheduledReminders` table when the calendar/reminders screen is built.

### 7. Sync Device Identifier Column (Optional)
* **Can Wait Because:** Adding a single nullable column to an existing table is a trivial SQLite `ALTER TABLE ADD COLUMN` migration.
* **Future Migration:** Add `TextColumn get syncDeviceIdentifier => text().nullable()()` to the `Records` table when the phone device tracking feature is implemented.
