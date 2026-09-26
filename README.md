# Deník ZZA

Deník ZZA slouží k elektronické evidenci ošetřovny na dětských táborech a vícedenních zotavovacích akcích. Cílem projektu je usnadnit a zrychlit práci táborového zdravotníka, zpřehlednit evidenci zdravotního stavu dětí a současně zajistit spolehlivé vedení dokumentace pomocí průběžného tisku na papír.

![Zápis nového ošetření na ošetřovně](docs/images/01_hero_novy_zaznam.png)

## Hlavní pracovní postup na ošetřovně

Jádrem celé aplikace je každodenní agenda ošetřování dětí během akce:

1. **Vyhledání účastníka**: Zdravotník napíše do vyhledávacího pole první písmena jména nebo příjmení. Systém obratem nabídne odpovídající kartu a zobrazí základní kontext – věk dítěte, evidované alergie, chronická omezení a případné stálé léky.
2. **Zápis ošetření**: Ve formuláři se zaznamená čas ošetření, naměřená tělesná teplota, popis obtíží, stanovená diagnóza, provedený zákrok a podané léčivo.
3. **Uložení a dotisk**: Po uložení záznamu se nabízí okamžitý tisk na tiskárnu, případně se záznam zařadí do tiskové fronty v Tiskovém centru, odkud lze provést tisk později hromadně.

### Proč kombinace elektronické evidence a papíru?

V polních podmínkách tábora nelze spoléhat výhradně na elektroniku. Zařízení se může vybít, poškodit nebo například při noční službě polít čajem, a v takové situaci nesmí zdravotník zůstat bez důležitých informací. Na druhou stranu klasický ručně psaný sešit bývá nepřehledný a při akutním nočním ošetření zabere vyhledání alergií či kontaktu na rodiče zbytečně mnoho času.

Aplikace proto propojuje elektronický zápis s papírovým šanonem:
- **Přehlednost v počítači**: Rychlé vyhledávání, čitelný záznam ošetření a okamžitá kontrola zdravotních omezení.
- **Bezpečí na papíře**: Dokumentace zůstává fyzicky založená v deskách ošetřovny.
- **Průběžný dotisk (Append Print)**: Aby nebylo nutné tisknout celou kartu dítěte po každém drobném ošetření znovu, systém podporuje přítisk na stávající list papíru. Tiskárna přidá nový záznam na volné místo na původním listu daného účastníka, čímž se předchází plýtvání papírem i zbytečnému bobtnání šanonu.

## Podporovaná zařízení a práce s daty

Aplikace je navržena pro samostatný provoz na jednom konkrétním zařízení. Všechna data se ukládají výhradně lokálně v databázi na daném přístroji. 

**V současné verzi neprobíhá mezi zařízeními žádná síťová ani cloudová synchronizace.** Co zapíšete do jednoho počítače, zůstává uloženo pouze v něm (případná možnost offline synchronizace mezi více přístroji je zvažována pro budoucí verze).

### Hardware
- **Počítač nebo notebook s Windows (doporučené primární zařízení)**: Určeno přímo na stůl do táborové ošetřovny. Poskytuje plnohodnotnou klávesnici pro pohodlné psaní delších zpráv, dostatečně velký displej pro formuláře i tiskový náhled a přímé kabelové či síťové spojení s tiskárnou.
- **Tablet**: Alternativní možnost, vhodná například pro potřeby mobilnějšího zdravotníka nebo příjem účastníků mimo ošetřovnu.
- **Mobilní telefon**: Lze použít v nouzových situacích, avšak kvůli rozsáhlým formulářům a náhledům tiskových sestav není malý displej pro běžnou práci příliš pohodlný.

> **Připojení k internetu**: K samotnému stažení instalačního balíčku je internetové připojení zapotřebí. Pro instalaci může být také třeba. Po nainstalování funguje celá aplikace na táboře kompletně offline a žádnou síť již nevyžaduje.

## Doplňkové části aplikace

Kromě samotného deníku ošetření aplikace řeší ještě dvě navazující fáze:

### Zdravotnický filtr při příjezdu
Slouží k odbavení účastníků při nástupu na tábor:
- Rychlé dohledání účastníka přes našeptávač.
- Zaznamenání fyzické přítomnosti dítěte na akci.
- Kontrola odevzdaných dokumentů (potvrzení o bezinfekčnosti, lékařský posudek o zdravotní způsobilosti).
- Převzetí a zaevidování pravidelně užívaných léků.
- Úvodní vytištění základních listů účastníků do papírové složky před začátkem táborového programu.

![Zdravotnický filtr při příjmu účastníků](docs/images/02_prijimaci_formular.png)

### Příprava akce a import účastníků
Před začátkem tábora se v aplikaci založí samotná akce a její termín. Seznam účastníků lze zadat jednotlivě ručně, nebo hromadně načíst ze souboru CSV s možností kontroly a přiřazení jednotlivých sloupců (jména, rodná čísla, pojišťovny, kontakty na zákonné zástupce).

![Přehled akce a seznam účastníků](docs/images/03_prehled_akce.png)

### Tiskové centrum a správa dostisku
Slouží jako centrála pro papírovou dokumentaci:
- Přehled o tom, které záznamy již byly vytištěny a které na dotištění teprve čekají.
- Režim tisku jednotlivce (úplný tisk i dostisk na existující list).
- Hromadný tisk více účastníků najednou.
- Průvodce kalibrací tiskárny, který ověří chování konkrétního modelu tiskárny (např. zda ukládá listy lícem nahoru či dolů), aby dostisk vždy navázal přesně tam, kde předchozí skončil.

![Tiskové centrum a možnosti tisku](docs/images/04_tisk_centrum.png)

## Instalace a spuštění

### Pro uživatele
1. V sekci [Releases](https://github.com/dcaldr/denik-zza/releases) stáhněte instalátor pro Windows (`DenikZZA_Setup_v*.exe`) nebo balíček `.apk` pro Android.
2. Nainstalujte aplikaci do počítače nebo tabletu.
3. Po spuštění je aplikace připravena k provozu bez nutnosti dalšího nastavování.

### Pro vývojáře
Požadavky: Flutter SDK (`>=3.2.3`), Dart.

Spuštění aplikace ve vývojovém režimu:
```bash
flutter pub get
flutter run -d windows
```

Spuštění testů:
```bash
# Běžné jednotkové a widget testy
flutter test

# Integrační workflow testy
flutter test -d windows integration_test/tests/workflows/
```
