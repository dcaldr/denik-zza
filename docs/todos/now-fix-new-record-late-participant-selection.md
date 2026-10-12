# Architektonická & UX specifikace: Řešení odloženého výběru a záměny účastníka v NewRecordPage

> **Cílový stav:** Tento dokument slouží jako ucelené zadání (kontext, reasoning, klinická rizika a přesná implementační specifikace) pro zadání implementace.
> **Související soubory:**
> * Obrazovka a layout: [`lib/screens2/new_record/new_record_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/new_record_page.dart)
> * Vstupní pole: [`lib/screens2/new_record/widgets/new_record_title_row.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/widgets/new_record_title_row.dart), [`lib/screens2/new_record/widgets/new_record_description_area.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/widgets/new_record_description_area.dart)
> * Dialogy: [`lib/screens2/new_record/dialogs/new_record_page_dialogs.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/dialogs/new_record_page_dialogs.dart)
> * Failing Widget Test (RED): [`test/screens2/new_record/new_record_late_selection_test.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/test/screens2/new_record/new_record_late_selection_test.dart)

---

## 1. Klinický a doménový kontext (Táborová marodka)

V táborové praxi existují dva základní toky práce s ošetřovnou:

1. **Standardní tok (95 % případů):**
   Zdravotník otevře formulář a zcela přirozeně a automaticky začne výběrem jména účastníka (`Jméno -> Záznam`). Tento tok funguje spolehlivě a je metodicky nejlepší.

2. **Akutní / Odložený tok (5 % případů, ale vysoké riziko frustrace a ztráty dat):**
   Zdravotník na marodce právě ošetřil dítě s akutním úrazem (např. pád ze stromu, tržná rána, popálenina). V hlavě má čerstvé medicínské parametry:
   * *Teplota:* 37.1 °C
   * *Diagnóza:* Tržná rána na předloktí 4 cm
   * *Postup:* Vymytí Betadine, sterilní krytí, 2 mašličky
   Sedne k počítači a chce tyto údaje okamžitě zaznamenat, než je zapomene. Jméno dítěte si přesně nepamatuje (ví jen oddíl nebo křestní jméno) a dohledává ho až po sepsání detailů ošetření.

3. **Problém spletení jména / lidské záměny:**
   Zdravotník vybere *Honzu Nováka*, rozepíše 5 řádků detailního postupu ošetření a v půlce si uvědomí: *„Aha, to nebyl Honza, to byl Matěj Dvořák!“*. 
   V současném kódu systém zdravotníka potrestá: jakmile přepne na Matěje, stávající kód mu **celý text bez možnosti záchrany smaže**.

---

## 2. Co všechno aplikace o vybraném účastníkovi zobrazuje (Proč záleží na pořadí)

Výběr účastníka v `NewRecordPage` není jen formální přiřazení cizího klíče `id_pacient`. Jakmile je účastník vybrán, načítají a zobrazují se zásadní klinické kontexty:

1. **Zdravotní omezení a alergie (`NewRecordHealthInfo`):**
   * Červené a oranžové varovné odznaky: alergie na léky (např. *Ibuprofen*, *Penicilin*), pyly, potraviny, astma, epilepsie apod.
2. **Trvalá medikace:**
   * Seznam léků, které dítě na táboře trvale bere (např. antihistaminika, inzulín).
3. **Předchozí táborová historie ošetření (`NewRecordHistorySection`):**
   * Kompletní chronologický přehled všech předchozích návštěv dítěte na marodce během aktuální akce (např. *Včera stížnost na bolest břicha, předevčírem naražené zápěstí*).
   * **Klinický význam:** Zdravotník okamžitě vidí, zda nejde o recidivu, zhoršující se stav nebo kolizi s dříve podanými léky.

> **Z toho plyne klíčový požadavek:** 
> Pokud zdravotník napíše ošetření dříve, než vybere pacienta, vystavuje se riziku, že předepsal/zapsal postup bez znalosti alergií a historie. Systém ho sice nesmí šikanovat blokováním zápisu, ale **musí ho aktivně upozornit v momentě, kdy pacienta přiřadí**.

---

## 3. Technická kořenová příčina v současném kódu

V [`lib/screens2/new_record/new_record_page.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/new_record_page.dart#L135-L165) dochází k nekonzistentnímu chování:

```dart
void _onParticipantSelected(MemoryOsoba participant) async {
  // 1. Ochranný dialog hlídá POUZE situaci, kdy už účastník předtím vybrán byl:
  if (_selectedParticipant != null && _hasUnsavedChanges) {
    final confirmed = await NewRecordPageDialogs.confirmParticipantChange(context);
    if (confirmed != true) return;
  }

  setState(() {
    _selectedParticipant = participant;
    _refreshCounter++;

    // 2. CHYBA: Bezpodmínečné promazání formuláře!
    // Pokud _selectedParticipant == null, dialog nevyskočí a text se tiše smaže!
    _titleController.clear();
    _temperatureController.clear();
    _descriptionController.clear();
    ...
```

Navíc ve formulářových polích ([`NewRecordTitleRow`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/widgets/new_record_title_row.dart#L126) a [`NewRecordDescriptionArea`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/lib/screens2/new_record/widgets/new_record_description_area.dart#L116)) je nastavena vlastnost:
```dart
enabled: isParticipantSelected
```
To znamená, že dokud není vybrán pacient, do polí nelze psát. A kdyby se tam text jakkoliv dostal (např. předvyplněním nebo povolením), `_onParticipantSelected` ho smaže.

---

## 4. Cílová specifikace řešení (Zadání pro implementaci)

### A. Povolení psaní před výběrem účastníka
1. V `NewRecordTitleRow` a `NewRecordDescriptionArea` nastavit textová pole jako **vždy editovatelná** (`enabled: true`), bez ohledu na to, zda je `isParticipantSelected` pravdivé.
2. Tlačítko **Uložit** zůstává **striktně neaktivní / zakázané**, dokud není účastník vybrán (`onSave: _selectedParticipant == null ? null : _saveRecord`).
3. Vedle nebo pod tlačítkem Uložit je jasná nápověda: *„Pro uložení záznamu nejprve vyberte účastníka nahoře.“*

### B. Prvotní výběr účastníka (`nikdo` $\rightarrow$ `Účastník A`)
Když je formulář rozepsán a zdravotník poprvé vybere účastníka:
1. Rozepsaný text (`_titleController`, `_temperatureController`, `_descriptionController`) se **NESMÍ smazat** – automaticky se ponechá a přiřadí k nově vybranému účastníkovi.
2. **Klinická bezpečnostní reakce na alergie a historii:**
   Jakmile se načtou data účastníka (`_loadParticipantHealthData`):
   * Pokud má účastník jakákoliv omezení/alergie/léky, horní panel `NewRecordHealthInfo` se výrazně rozsvítí.
   * Pokud byl formulář rozepsán *před* výběrem a účastník má alergie nebo předchozí záznamy, zobrazí se varovný SnackBar / banner:
     *„⚠️ Účastník má evidované alergie nebo předchozí záznamy. Zkontrolujte prosím rozepsané ošetření.“*

### C. Změna účastníka (`Účastník A` $\rightarrow$ `Účastník B` s neuloženými změnami)
Pokud je formulář rozepsán (`_hasUnsavedChanges == true`) a uživatel vybere jiného účastníka, stávající tupý dialog se nahradí **akčním dialogem se 3 možnostmi**:

```text
┌────────────────────────────────────────────────────────────────────────┐
│ Změna účastníka: [Honza Novák] ➔ [Matěj Dvořák]                       │
│ Ve formuláři máte rozepsané ošetření. Jak chcete pokračovat?          │
├────────────────────────────────────────────────────────────────────────┤
│ [🔄 Přenést ošetření na nového účastníka (oprava překliku)]            │
│    -> Ponechá text i teplotu a přiřadí je Matějovi                     │
│                                                                        │
│ [🗑️ Zahodit změny a začít pro nového načisto]                          │
│    -> Smaže formulář a otevře čistý formulář pro Matěje                │
│                                                                        │
│ [❌ Zrušit / Zpět k původnímu účastníkovi]                             │
│    -> Zavře dialog, zůstává Honza a nic se nemění                      │
└────────────────────────────────────────────────────────────────────────┘
```

Technická realizace dialogu:
* Metoda v `NewRecordPageDialogs.showParticipantSwitchOptions(context, oldPerson, newPerson)`.
* Vrací enum `ParticipantSwitchAction { transfer, discardAndStartNew, cancel }`.
* Obsluha v `_onParticipantSelected`:
  * `transfer`: `_selectedParticipant = participant;` (bez volání `clear()`).
  * `discardAndStartNew`: `_selectedParticipant = participant; _titleController.clear(); ...`.
  * `cancel`: `return;` (výběr se neprovede, autocomplete se vrátí k původnímu).

### D. Zvážení vizuálního vedení (Nudge) v prázdném formuláři
Návrhy pro implementaci k vizuálnímu navržení/vygenerování několika variant (aby šlo posoudit reálný vzhled):
* **Varianta 1 (Nativní vizuální hierarchie / Focus):** Žádný overlay. Zvýrazněný rámeček / doporučující placeholder v poli Autocomplete: *„Vyberte účastníka (doporučeno pro kontrolu alergií a historie)“*.
* **Varianta 2 (Subtilní informační pruh):** Jemný banner nad formulářem: *„Doporučujeme začít výběrem účastníka pro zobrazení alergií.“* (automaticky zmizí při zahájení psaní).
* **Varianta 3 (Non-blocking vodoznak / vizuální overlay):** Vygenerovat vizuální mockup overlaye pro posouzení.

---

## 5. Akceptační kritéria a ověření

1. **Widget Test Case 3:**
   Test [`test/screens2/new_record/new_record_late_selection_test.dart`](file:///d:/dev/my_flutter_projects/our-awesome-semestral/test/screens2/new_record/new_record_late_selection_test.dart) po implementaci projde **zeleně (GREEN)**.
2. **Nový test pro 3 volby přepnutí:**
   Doplnit test ověřující akce:
   - *Transfer:* Změna z A na B přenese text.
   - *Discard:* Změna z A na B text smaže.
   - *Cancel:* Zrušení dialogu ponechá účastníka A i text.
3. **Statická analýza:**
   `flutter analyze` bez varování a chyb.
