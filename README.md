# Deník ZZA

Elektronická evidence ošetřovny a zdravotnický deník pro dětské tábory a vícedenní zotavovací akce s podporou průběžného tisku.

Cílem projektu je usnadnit a zrychlit práci táborového zdravotníka, zpřehlednit evidenci zdravotního stavu dětí a současně zajistit spolehlivé vedení dokumentace pomocí průběžného tisku na papír.

![Zápis nového ošetření na ošetřovně](docs/images/01_hero_novy_zaznam.png)

---

## Stažení a instalace

Hlavní a nejjednodušší způsob instalace je (zatím) podívat se do záložky **[Releases](https://github.com/dcaldr/denik-zza/releases)** a stáhnout hotový balíček pro vaše zařízení:

* **Počítač nebo notebook – Windows / Linux (Doporučené hlavní zařízení – o dost lepší)**:
  - Ideální na stůl do táborové ošetřovny. Poskytuje plnohodnotnou klávesnici pro pohodlné a rychlé psaní zpráv, velký displej pro přehledné formuláře i tiskové náhledy a spolehlivé kabelové či síťové spojení s tiskárnou.
  - **Windows**: K dispozici je klasický instalátor `DenikZZA_Setup_v*.exe`, balíček `.msix` nebo přenosný (portable) archiv `.zip` bez nutnosti instalace.
  - **Linux**: K dispozici je 64bitový archiv `.tar.gz` (přenosný balíček pro Linux x86_64).
* **Tablet – Android (Mobilnější alternativa – horší ergonomie)**:
  - Vhodný především pro mobilitu (např. odbavení dětí při příchodu u autobusu či v terénu). Pro delší zápisy zpráv na ošetřovně a tisk je však dotyková klávesnice a menší obrazovka méně pohodlná.
  - Stáhněte balíček `.apk` a nainstalujte jej do zařízení.
* **Mobilní telefon (Pouze nouzovka)**:
  - Lze použít v mimořádných situacích, avšak kvůli rozsáhlým formulářům a tiskovým náhledům není malý displej pro běžnou práci vhodný.

Po instalaci je aplikace okamžitě připravena k provozu – funguje kompletně offline a nevyžaduje registraci, zakládání účtů ani nastavování serverů.

---

## Obsah

- [Stažení a instalace](#stažení-a-instalace)
- [Životní cyklus tábora (4 fáze)](#životní-cyklus-tábora-4-fáze)
  - [1. Příprava akce (soupiska & CSV v základu)](#1-příprava-akce-soupiska--csv-v-základu)
  - [2. Příchod dětí](#2-příchod-dětí)
  - [3. Záznam úrazu a ošetření](#3-záznam-úrazu-a-ošetření)
  - [4. Přesun na papír (Tiskové centrum & Šanon)](#4-přesun-na-papír-tiskové-centrum--šanon)
- [Proč kombinace elektronické evidence a papíru?](#proč-kombinace-elektronické-evidence-a-papíru)
- [Bezpečnost, soukromí & Offline (GDPR)](#bezpečnost-soukromí--offline-gdpr)
- [Pro vývojáře](#pro-vývojáře)

---

## Životní cyklus tábora (4 fáze)

Aplikace věrně kopíruje skutečný průběh zotavovací akce a provede zdravotníka celým táborem ve čtyřech logických fázích:

### 1. Příprava akce (soupiska & CSV v základu)
Před začátkem tábora se v aplikaci založí samotná akce a její termín:
- **Import z CSV přímo v základní verzi**: Žádné zdlouhavé ruční přepisování desítek dětí před odjezdem. Soupisku jednoduše načtete ze standardní tabulky (Google Tabulky, Excel).
- **Chytré párování sloupců**: Průvodce importem zvládne běžné formáty zápisu, odhalí duplicity a spáruje jména, rodná čísla, zdravotní pojišťovny i kontakty na zákonné zástupce.
- Možnost kdykoliv ručně doplnit či upravit jednotlivé účastníky.

![Přehled akce a seznam účastníků](docs/images/03_prehled_akce.png)

### 2. Příchod dětí
Odbavení dětí při nástupu na akci (u autobusu, na nádraží nebo přímo při příjezdu do tábora):
- **Bleskové dohledání**: Našeptávač podle prvních písmen jména či příjmení.
- **Vstupní kontrola**: Zaznamenání fyzické přítomnosti, kontrola odevzdaných dokumentů (potvrzení o bezinfekčnosti, posudek o zdravotní způsobilosti).
- **Příjem léků**: Převzetí a zaevidování pravidelně užívaných léků a jejich dávkování.
- **Rychlý zápis náhradníka**: Možnost přidat neohlášené dítě přímo ve vstupním formuláři bez nutnosti opouštět příjem.

![Zdravotnický filtr při příjmu účastníků](docs/images/02_prijimaci_formular.png)

### 3. Záznam úrazu a ošetření
Každodenní agenda a řešení zdravotních potíží během táborového běhu:
- **Okamžitý kontext dítěte**: Po vyhledání systém ihned zobrazí věk, chronická omezení a stálé léky.
- **Alergická záchranná brzda**: Výrazné vizuální varování před evidovanými alergiemi ihned při otevření karty, ještě před volbou léčiva.
- **Zápis ošetření**: Čas, tělesná teplota, popis obtíží a okolností úrazu, provedený zákrok a podané léčivo (v souladu s vyhláškou č. 106/2001 Sb. – zdravotník ZZA eviduje popis obtíží a zákrok, nestanovuje lékařskou diagnózu).

![Alergická záchranná brzda při zápisu ošetření](docs/images/05_alergicka_brzda.png)

### 4. Přesun na papír (Tiskové centrum & Šanon)
Propojení elektronické evidence s fyzickým šanonem:
- **Průběžný dotisk (Append Print)**: Aby nebylo nutné po každém drobném ošetření tisknout celou kartu znovu, systém podporuje přítisk na stávající list papíru. Tiskárna přidá nový záznam na volné místo na původním listu daného účastníka, čímž šetří papír a brání bobtnání šanonu.
- **Kalibrace podavače tiskárny**: Průvodce ověří chování konkrétního modelu tiskárny (zda ukládá listy lícem nahoru či dolů), aby dotisk plynule navazoval na předchozí záznamy.
- **Záchranný dialog**: V případě zaseknutí papíru v tiskárně lze dotisk snadno zopakovat bez ztráty rozpracovaných dat.
- **Kompletace dokumentace**: Přehled tiskové fronty a hromadný tisk pro finální uzavření deníku a kontrolu krajské hygienické stanice (KHS).

![Tiskové centrum a možnosti tisku](docs/images/04_tisk_centrum.png)

---

## Proč kombinace elektronické evidence a papíru?

V polních podmínkách tábora nelze spoléhat výhradně na elektroniku. Zařízení se může vybít, poškodit nebo při noční službě polít čajem, a v takové situaci nesmí zdravotník zůstat bez důležitých informací. Na druhou stranu klasický ručně psaný sešit bývá nepřehledný a při akutním nočním ošetření zabere vyhledání alergií či kontaktů na rodiče zbytečně mnoho času.

Aplikace proto propojuje elektronický zápis s papírovým šanonem:
- **Přehlednost v počítači**: Rychlé vyhledávání, čitelný záznam ošetření a okamžitá kontrola zdravotních omezení.
- **Bezpečí na papíře**: Dokumentace zůstává fyzicky založená v deskách ošetřovny připravená pro výpadek proudu i hygienickou kontrolu.

---

## Bezpečnost, soukromí & Offline (GDPR)

Zdravotnický deník pracuje s nejcitlivějšími údaji dětí (rodná čísla, alergie, chronická zdravotní omezení, kontakty na zákonné zástupce):

- **100% Offline provoz**: Žádný cloud, žádný externí server. Během tábora aplikace nevyžaduje připojení k internetu ani žádné externí síťové služby.
- **Nulová telemetrie (Zero-Telemetry)**: Žádný Google Analytics, Sentry ani jiné sledovací knihovny. Aplikace sama neodesílá žádná data ze zařízení.
- **Plná kontrola nad daty**: Všechna data jsou uložena výhradně v lokální SQLite databázi (Drift) v zařízení. Správcem osobních údajů je výhradně provozovatel akce.
- **Zálohy a systémové prostředí**: Za případné automatické zálohy na úrovni operačního systému (např. cloudová záloha celého zařízení přes účet Google na Androidu) či zabezpečení exportovaných PDF souborů odpovídá nastavení a správa konkrétního zařízení.
- **Tiskový spooler a fyzické papírové výstupy**: Při tisku a generování dokumentů dochází k předání dat tiskovému spooleru operačního systému a vyrovnávací paměti tiskárny, které fungují mimo dosah aplikace. Za fyzické zabezpečení vytištěných papírových listů, šanonu ošetřovny i bezpečné nakládání s tiskovými výstupy odpovídá provozovatel akce.

---

## Pro vývojáře

Aplikace je postavena na frameworku **Flutter** (3.44.8+, s požadavkem Dart SDK `sdk: '>=3.2.3 <4.0.0'` v `pubspec.yaml`), relační databázi **SQLite / Drift** a vlastním tiskovém enginu.

Před přispíváním do repozitáře si prosím přečtěte pravidla v **[CONTRIBUTING.md](CONTRIBUTING.md)** a historii verzí v **[CHANGELOG.md](CHANGELOG.md)**.

### Rychlý rozjezd
```bash
# Instalace závislostí
flutter pub get

# Vygenerování Drift databázových tříd (povinné po naklonování)
dart run build_runner build --delete-conflicting-outputs

# Spuštění aplikace na Windows
flutter run -d windows
```

### Projektový Make systém
Projekt obsahuje `Makefile` pro rychlé spouštění kontrolních a sestavovacích úloh:

```bash
make check              # Analýza kódu (fatal-warnings) + kontrola Drift schématu + testy
make bench-e2e-windows  # Spuštění kompletního E2E scénáře (Jurský Park Canary)
make windows-inno       # Sestavení Windows Inno Setup instalátoru (.exe)
make android-apk        # Sestavení instalačního APK pro Android
```

### Automatizace v repozitáři (GitHub CI & Workflows)
- [`.github/workflows/db-schema-guard.yml`](.github/workflows/db-schema-guard.yml) – **Automatický strážce schématu databáze**: Kontroluje v každém Pull Requestu integritu Drift databáze, zabraňuje nechtěným změnám schématu bez navýšení `schemaVersion` a ověřuje přítomnost migračních snapshotů.
- [`.github/workflows/pages.yml`](.github/workflows/pages.yml) – **Deploy webu**: Publikuje dokumentaci a prezentační stránku ze složky `site/` na GitHub Pages.
