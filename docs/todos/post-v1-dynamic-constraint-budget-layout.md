# Post-v1 TODO: Odstranění magických čísel a přechod na čistý flexibilní layout v celé aplikaci

**Cílová verze:** Post-v1  
**Kategorie:** UI / Architecture / Responsive Design  
**Původ:** Diagnostika ořezávání historie úrazů na obrazovce `NewRecordPage` (snímek `15b_new_record_history_expanded.png`), kde magické výškové číslo `compactHeight = 700.0` falešně přepínalo standardní 720p Windows okno do kompaktního celostránkového scrollu a mačkalo historii do jednořádkového průzoru.

---

## 1. Současný stav a kořenový problém (v1)

V aplikaci vznikla závislost na magických výškových číslech displeje:
1. **`AppBreakpoints.compactHeight = 700.0`**:
   - Původní předpoklad byl, že výchozí 720p desktop okno (`1280x720`) nespadne do kompaktního režimu (`720 > 700`).
   - Jenže v reálném běhu odečte záhlaví okna Windows (~32 px), rámečky (~16 px) a `AppBar` (56 px) dohromady cca 100 px. Vnitřní výška pro tělo `Scaffold.body` na standardním 720p okně je proto **jen cca 580–620 px**.
   - Protože `620 <= 700.0`, vyhodnotilo se standardní desktopové okno jako „kompaktní mobilní zařízení“.
2. **Řetězová reakce a boj s pixely**:
   - V `NewRecordPage` vedl stav `isCompact == true` k aktivaci celostránkového scrollu (`shouldUsePageScroll`).
   - Aby se zabránilo přetečení, historie úrazů byla zaříznuta do `SizedBox` na výšku přesně 1 položky (`minHistoryHeight`).
   - Při rozbalení akordeonu detailu záznamu se položka nevešla do 56 px a `Scrollable.ensureVisible` ji vycentroval mimo viditelnou plochu.
   - Vznikl paradox: na obrazovce s 300 px volného místa byla historie uvězněna v 56 px štěrbině se scrollovacími šipkami.

---

## 2. Pilotní řešení v `NewRecordPage` (v1 release)

Pro release v1 jsme problém v `NewRecordPage` vyřešili čistým oddělením bez jakéhokoliv počítání výškových pixelů:
* **Mobil (`isNarrow = width < 600`)**:
  - Celostránkový scroll (`SingleChildScrollView`).
  - Všechny sekce (Hlavička $\rightarrow$ Historie $\rightarrow$ Formulář $\rightarrow$ Tlačítka) jdou přirozeně pod sebe.
  - Historie je inline (`NeverScrollableScrollPhysics`), uživatel scrolluje celou stránkou přirozeně palcem.
* **Desktop / Tablet (`width >= 600`)**:
  - Tlačítka jsou ukotvena v `bottomNavigationBar`.
  - Tělo je `Column` bez celostránkového scrollu.
  - Sekce historie je obalena do **`Expanded`**.
  - Historie automaticky a přirozeně dostane 100 % volného prostoru mezi hlavičkou a formulářem (cca 260 px na 720p, cca 580 px na 1080p).
  - Vnitřní seznam virtualizovaně scrolluje (`ClampingScrollPhysics` + indikátory `ZzaScrollable`).
  - Žádné magické výšky (`700`, `540`, `350`), žádné umělé poměry (`peekRatio = 0.35`).

---

## 3. Akční kroky pro celoaplikační refaktor (Post-v1)

Po vydání v1 je potřeba stejný princip aplikovat na zbytek aplikace:
1. **Audit a odstranění `compactHeight` v `app_breakpoints.dart`**:
   - Prověřit zbývající použití v `participant_registration_form.dart` a `intake_desktop_view.dart`.
   - Nahradit rozhodování podle výšky buď `Expanded` ve flexu, nebo `SingleChildScrollView` s přirozeným tokem.
2. **Odstranění duplicitních výškových mezer v `app_spacing.dart`**:
   - `getFormRowGap` a `getFormFieldPadding` mají stále `height <= 700.0`. Sjednotit na čisté šířkové breakpointy nebo sémantickou hustotu (`VisualDensity`).
3. **Pravidlo pro responzivní design Deníku ZZA**:
   - Rozhodovat o layoutu výhradně podle `constraints` (šířka: mobil vs. tablet/desktop).
   - Na desktopu dávat proměnlivým seznamům prostor přes `Expanded`/`Flexible`, nikoliv přes fixní pixely.
