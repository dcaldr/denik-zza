# Post-v1 TODO: Úrovně jemnosti animací a chytrá potvrzovací tlačítka pro destruktivní akce

**Cílová verze:** Post-v1  
**Kategorie:** UI / UX / Micro-interactions / Safety  
**Původ:** Audit simulátoru a plánování před v1 (2026-09-28)

---

## 1. Úrovně jemnosti animací (Micro-interactions)

Při práci táborového zdravotníka v terénu a na slunci nesmí rozhraní zdržovat pomalými či rušivými přechody, ale zároveň musí srozumitelně komunikovat, co se stalo.

### A. Automatické doplnění polí (Auto-fill)
* **Kde:** Automatické odvození data narození a pohlaví z rodného čísla, doplnění kontaktu z našeptávače.
* **Chování:** Mírně výraznější, ale stále velmi jemná animace (např. krátký fade-in nebo decentní barevný záblesk pozadí pole na ~200–300 ms).
* **Účel:** Upozornit periferní vidění zdravotníka, že systém pole sám vyplnil a jaké hodnoty dosadil.

### B. Složená / skrytá informace
* **Kde:** Rozbalení a sbalení čipů alergií/léků v hlavičce úrazu (`NewRecordHealthChipWrap`), přepínání sekcí formuláře.
* **Chování:** Zcela nenápadná, ultra-jemná animace (`AnimatedSize` / `AnimatedSwitcher` s lehkou křivkou `Curves.easeOut`, ~150 ms).
* **Účel:** Tato akce se opakuje 20× denně – animace nesmí působit jako „efekt“, ale pouze jako přirozený tok obsahu bez skákání layoutu.

---

## 2. Chytrá potvrzovací tlačítka pro destruktivní akce (Press-and-Hold UX)

### Problém
V polních podmínkách hrozí nechtěný překlik na smazání, zrušení nebo nevratné operace. Běžné vyskakovací dialogy (popupy) na každý krok zdržují a vytvářejí únavu z potvrzování („dialog blindness“).

### Navržené řešení
Kombinovaný mechanismus držení tlačítka (Press-and-Hold) s fallbackem na potvrzovací popup:

1. **Podržení tlačítka (Power-user / Rychlá volba):**
   * Zdravotník tlačítko stiskne a podrží po stanovenou dobu (např. 1,0–1,5 s; přesná hodnota se doladí při implementaci).
   * Během držení může tlačítko zobrazovat lineární indikátor průběhu (fill / progress bar).
   * **Úspěšné potvrzení:** Pokud je na konci doby prst/kurzor stále uvnitř hranic tlačítka, akce se okamžitě **přijme a vykoná**.
   * **Storno posunem:** Pokud uživatel během držení sjede prstem/myší mimo tlačítko, držení se zruší a **nestane se nic**.

2. **Krátký stisk (Běžná volba s ochranou):**
   * Pokud uživatel tlačítko stiskne kratší dobu než limit a uvolní ho uvnitř:
     - Zobrazí se standardní **potvrzovací popup dialog**.
     - V dialogu je malá nevýrazná poznámka: *„Tip: Podržením tlačítka potvrdíte akci rovnou bez tohoto dotazu.“*
   * Tím se začátečník i uživatel v nejistotě bezpečně ochrání, zatímco zkušený uživatel může jednat bleskově bez popupů.
