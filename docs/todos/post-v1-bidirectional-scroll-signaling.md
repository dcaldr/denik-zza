# Post-v1 TODO: Univerzální obousměrná indikace scrollování (Scroll Signaling v2)

**Cílová verze:** Post-v1  
**Kategorie:** UI / UX / Design System & Responsive Layout  
**Původ:** UX audit tabulkového přehledu CSV (`table_overview_screen.dart`), propojení se systémem `docs/ui-system/scroll-signaling.md` a uplatnění responsive zásad ze skillu `flutter-build-responsive-layout`.

---

## 1. Současný stav (v1)

Aplikace má definovaný designový princip proti tzv. *„Illusion of Completeness“* (`docs/ui-system/scroll-signaling.md`), který uživateli signalizuje, že seznam má další obsah:
* Komponenta `ZzaScrollable` (`lib/screens2/widgets/zza_scrollable.dart`) dnes funguje na 4 místech:
  * `RestrictionsWidget` (omezení pacienta)
  * `IntakeMainContent` (záznam úrazu)
  * `RecordListWidget` (seznam záznamů)
  * `ParticipantRegistrationForm` (registrace)

### Problémy současného řešení:
1. **Pouze vertikální osa**: `ZzaScrollable` podporuje výhradně svislý směr (nahoru/dolů).
2. **Pevná vazba na controller**: Vyžaduje ruční předání instance `ScrollController`, což znemožňuje jednoduché obalení tabulek nebo vnořených scrollů.
3. **Absence v CSV tabulce**: Tabulka v `table_overview_screen.dart` obsahuje 14 sloupců. Má sice obousměrné `Scrollbar`y, ale pravá hrana čistě ořezává text bez jakéhokoliv stínu nebo šipky. Uživatel na menším displeji snadno přehlédne, že tabulka pokračuje doprava.
4. **Křehká reaktivita**: Přepočet stavu scrollu spoléhá na `addPostFrameCallback` v metodě `build()`, místo čistého reaktivního navázání na layout constraints.

---

## 2. Návrh štíhlé implementace (Žádná zpětná kompatibilita, čistý refaktor)

V duchu pravidel projektu nebudeme vytvářet žádné přechodové můstky ani backward-compatibility wrappery pro interní kód. Provedeme čistý jednorázový refaktor:

### A. Autodetekce přes `NotificationListener<ScrollNotification>`
* Úplně **odstranit** parametr `ScrollController controller` ze `ZzaScrollable`.
* Widget obalí `child` do `NotificationListener<ScrollNotification>` a čte stav z `notification.metrics`:
  * `Axis.horizontal`: `pixels > 5` (vlevo), `pixels < maxScrollExtent - 5` (vpravo).
  * `Axis.vertical`: `pixels > 5` (nahoře), `pixels < maxScrollExtent - 5` (dole).
* Notifikace nekonzumuje (`return false;`), aby nativní `Scrollbar`y fungovaly nedotčené.

### B. Responsive & Reactive Adaptation (`LayoutBuilder` & `AppBreakpoints`):
* Podle standardu ze skillu `flutter-build-responsive-layout` využít `LayoutBuilder` pro reaktivní měření prostoru:
  * **Kompaktní režim** (`constraints.maxWidth < AppBreakpoints.mobile` nebo `isCompactHeight`):
    * Užší fade gradient (16–24 px) a menší šipky (16 dp) s vyšší transparencí, aby na malém displeji nezakrývaly text.
    * Zvláště důležité na dotykových zařízeních (`AppBreakpoints.useTouchMode(context)`), kde scrollbar po chvíli mizí.
  * **Desktop / tablet režim** (`constraints.maxWidth >= AppBreakpoints.desktop`):
    * Širší gradient (32–48 px) a výraznější šipky (20–24 dp).
* Změna velikosti okna (resize na Windows nebo rotace tabletu) okamžitě a reaktivně přepočítá viditelnost indikátorů bez nutnosti post-frame callbacků.

### C. Přímý refaktor 4 existujících míst (Deletion over Addition):
* Na všech 4 místech (`RestrictionsWidget`, `IntakeMainContent`, `RecordListWidget`, `ParticipantRegistrationForm`) se pouze smaže řádek `controller: ...` předávaný do `ZzaScrollable`.

### D. Podpora pro CSV tabulku (`table_overview_screen.dart`):
* **Horizontální směr (vlevo / vpravo)**: Gradient se šipkami (`Icons.keyboard_arrow_left` / `Icons.keyboard_arrow_right`) přes celou výšku tabulky včetně záhlaví.
* **Vertikální směr u Sticky Headeru**: Místo gradientu přes text záhlaví dostane lepkavá hlavička při vertikálním posunu dynamický stín (`BoxShadow` / `scrolledUnderElevation`), indikující zasouvání řádků pod hlavičku.

---

## 3. Akční kroky pro realizaci (Post-v1):

1. Přepsat `ZzaScrollable` na `NotificationListener` s `LayoutBuilder` a odstranit parametr `controller`.
2. Smazat předávání controlleru na 4 stávajících místech.
3. Nasadit `ZzaScrollable(axis: Axis.both)` na tabulku v `table_overview_screen.dart`.
4. Upravit a rozšířit existující widget testy (`restrictions_widget_scroll_test.dart` a testy pro CSV přehled) včetně responzivních breakpointů.
