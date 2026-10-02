# Post-v1 TODO: Rozšíření schématu kontaktů na zákonné zástupce (Otec / Matka & Záložní kontakt)

**Cílová verze:** Post-v1 (Low Priority ke zvážení)  
**Kategorie:** Database Schema / Drift Model / Clinical Safety  
**Původ:** Klinický UX audit – Mise B (Nález F3), 2026-10-02

---

## 1. Klinický kontext a zjištěný problém (Nález F3)

* **Zdroj:** Klinický UX audit táborového zdravotníka (Vyhláška č. 106/2001 Sb., Zákon č. 258/2000 Sb.), viz [`clinical_ux_audit_report.md`](../reports/clinical_ux_audit/clinical_ux_audit_report.md).
* **Současný stav v DB:** V tabulce `Participants` (viz `lib/database/drift_database/tables.dart`) existují pouze generická pole `parentName`, `parentPhoneNumber`, `parentEmail`.
* **Klinický dopad na ošetřovnu:**
  - Zdravotník při akutním úrazu, alergické reakci či předávání dítěte posádce RZP neví, zda uvedený telefon patří matce, otci nebo jinému příbuznému.
  - V systému zcela chybí možnost zaevidovat druhý záložní kontakt pro případ, kdy je primární telefon nedostupný (např. rodič v zaměstnání bez signálu, na cestě).

---

## 2. Návrh řešení pro budoucí schéma (Post-v1)

### Varianta A: Přímočaré rozšíření tabulky `Participants` (Doporučeno pro jednoduchost)
Doplnění volitelných (nullable) sloupců do existující tabulky `Participants`:
* `parentName`: Jméno zákonného zástupce 1
* `parentPhoneNumber`: Telefon 1
* `parentRole`: Typ zástupce 1 (např. Matka / Otec / Pěstoun)
* `parentName2` (nullable): Jméno zákonného zástupce 2
* `parentPhoneNumber2` (nullable): Telefon 2
* `parentRole2` (nullable): Typ zástupce 2

### Varianta B: Samostatná tabulka kontaktů (1:N relace)
* Vytvoření tabulky `ParentContacts` (`id`, `participantFK`, `name`, `phoneNumber`, `role`, `isPrimary`, `note`).
* Čistější normalizace pro neomezený počet kontaktů, ale vyžaduje složitější joiny a formulářové komponenty.

---

## 3. Priorita a stav

* **Priorita:** **Nízká (Low priority)** – čistě námět ke zvážení po stabilizaci a vydání V1.
* **Důvod odložení:** Změna vyžaduje zásah do Drift schématu (`tables.dart`), regeneraci kódu a migraci. Pro V1 postačuje stávající jedno pole.
