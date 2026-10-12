# Post-v1 TODO: Mobilní ergonomie příjmového formuláře a filtry v hromadném tisku (Audit F5, F6)

**Cílová verze:** Post-v1  
**Kategorie:** UI / Mobile Ergonomics / Batch Print  
**Původ:** Klinicko-provozní UX audit na Android emulátoru (`2026-10-11_0947_android_multi_person_lifecycle`, zjištění F5 a F6)

---

## 1. F5: Vertikální délka příjmového formuláře na mobilu (`IntakeFormImproved`)
* **Obrazovka:** `lib/screens2/intake_form_improved.dart`
* **Problém:** Na mobilním displeji u autobusu vyžaduje formulář dlouhé scrollování dolů pro potvrzení checkboxů bezinfekčnosti a zdravotní způsobilosti.
* **Návrh řešení (Post-v1):**
  - Přesunout checkboxy odevzdaných dokumentů (bezinfekčnost, způsobilost) výše do úvodní části formuláře, případně je umístit do plovoucího/ukotveného spodního pruhu vedle tlačítka *„Uložit a přišel“*.

---

## 2. F6: Stavový filtr a odznáčky v hromadném tisku (`AggregatedPrintPage`)
* **Obrazovka:** `lib/print_ops2/aggregated_print_page.dart`
* **Problém:** V seznamu osob pro hromadný dávkový tisk vypadají všechny položky identicky (pouze jméno a ID). Chybí přehled, kdo čeká na tisk a kdo již má vše vytištěné.
* **Návrh řešení (Post-v1):**
  - Přidat stavový indikátor ke každému účastníkovi (např. *„1 záznam k tisku“* / *„Vše vytištěno“*).
  - Přidat rychlý filtr: *„Zobrazit pouze osoby s nevytištěnými záznamy“*.
