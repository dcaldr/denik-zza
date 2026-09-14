# Post-v1 TODO: Vizuální grafika / animace pro vkládání papíru do tiskárny (QoL)

**Cílová verze:** Post-v1  
**Kategorie:** UI / UX / QoL Enhancement  
**Původ:** Audit tiskového toku a zpětná vazba uživatelů (2026-09-14)

---

## 1. Současný stav (v1)

Pro vkládání papíru při dostisku (`AppendInstructionDialog`) a v průvodci prvním tiskem (`FirstPrintStepReinsertPaper`) aplikace používá čisté textové rozhraní s odrážkami a vysvětlujícími tooltípy:
* Pořadí listů (odshora dolů) s nápovědou pro zásobník.
* Orientace listu (potiskem nahoru, horní stranou textu napřed do podavače).

Přestože jsou texty jednoznačné a přesné, někteří uživatelé preferují vizuální vnímání a hůře si představují prostorovou orientaci listu v různých typech podavačů tiskáren (horní gravitační podavač vs. dolní kazetový šuplík).

---

## 2. Navrhované vylepšení pro Post-v1

Vytvořit lehkou, názornou vektorovou grafiku nebo animaci (např. Lottie, Rive, nebo vlastní CustomPainter / SVG diagram):

### A. Vizuální prvky:
1. **Schéma podavače tiskárny:**
   - Znázornění vstupu tiskárny a směru posuvu papíru (šipka směru podávání).
2. **Orientace listu papíru:**
   - Viditelná grafická reprezentace listu papíru:
     - Text na horní straně (čitelné záhlaví).
     - Rohové značení nebo zvýrazněný horní okraj listu směřující do tiskárny.
3. **Vrstvení listů (balíček papíru):**
   - Schéma vrstvení pro situace, kdy se doplňuje existující list + čistý papír (list 1 nahoře, čistý papír pod ním).

### B. Místa integrace:
* `lib/print_ops2/widgets/append_instruction_dialog.dart`:
  - Volitelná rozbalovací sekce „Zobrazit schéma vložení“ nebo miniaturní ikona otevírající grafický náhled.
* `lib/print_ops2/widgets/first_print/step_reinsert_paper.dart`:
  - Vložený vizuální blok v kroku ukázky vkládání papíru.
