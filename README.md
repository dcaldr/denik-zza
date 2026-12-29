# Deník ZZA

Elektronický zápisník ošetřovny a zdravotnický deník pro dětské tábory a vícedenní zotavovací akce s podporou průběžného dotisku na stávající papírové listy.

Aplikace slouží jako přehledný nástroj pro každodenní zapisování událostí, ošetření a podaných léčiv. Nejde o diagnostický ani rozhodovací nástroj – jejím cílem je zpřehlednit evidenci a usnadnit průběžný přesun záznamů na papír do šanonu ošetřovny.

[Stažení](#stažení-a-instalace) · [Ochrana soukromí](https://dcaldr.github.io/denik-zza/privacy.html) · [Hlášení chyb](https://github.com/dcaldr/denik-zza/issues)

![Zápis nového ošetření na ošetřovně](docs/images/01_hero_novy_zaznam.png)

<sub>Poznámka: Screenshoty v této dokumentaci obsahují pouze smyšlená ukázková data – nepředstavují doporučené zdravotnické postupy ani návod k ošetřování.</sub>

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
- [Omezení odpovědnosti](#omezení-odpovědnosti)
- [Zpětná vazba a dočasná pravidla užití](#zpětná-vazba-a-dočasná-pravidla-užití)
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
- **Zápis ošetření**: Do záznamu lze poznamenat například čas, tělesnou teplotu, popis obtíží a okolností úrazu, provedený zákrok či podané léčivo. Aplikace funguje jako přehledný záznamník – nenabízí ani nenahrazuje lékařské vyhodnocení.

![Alergická záchranná brzda při zápisu ošetření](docs/images/05_alergicka_brzda.png)

### 4. Přesun na papír (Tiskové centrum & Šanon)
Propojení elektronické evidence s fyzickým šanonem:
- **Průběžný dotisk (Append Print)**: Aby nebylo nutné po každém drobném ošetření tisknout celou kartu znovu, systém podporuje přítisk na stávající list papíru. Tiskárna přidá nový záznam na volné místo na původním listu daného účastníka, čímž šetří papír a brání bobtnání šanonu.
- **Kalibrace podavače tiskárny**: Průvodce ověří chování konkrétního modelu tiskárny (zda ukládá listy lícem nahoru či dolů), aby dotisk plynule navazoval na předchozí záznamy.
- **Záchranný dialog**: V případě zaseknutí papíru v tiskárně lze dotisk snadno zopakovat bez ztráty rozpracovaných dat.
- **Kompletace dokumentace**: Přehled tiskové fronty a hromadný tisk pro finální uzavření deníku a kontrolu krajské hygienické stanice (KHS).

![Tiskové centrum a možnosti tisku](docs/images/04_tisk_centrum.png)

![Náhled tištěné karty účastníka](docs/images/06_nahled_tisku.png)

![Ukázka vygenerované A4 karty v PDF](docs/images/07_ukazka_pdf_karta.png)

---

## Proč kombinace elektronické evidence a papíru?

V polních podmínkách tábora nelze spoléhat výhradně na elektroniku. Zařízení se může vybít, poškodit nebo při noční službě polít čajem, a v takové situaci nesmí zdravotník zůstat bez důležitých informací. Na druhou stranu klasický ručně psaný sešit bývá nepřehledný a při akutním nočním ošetření zabere vyhledání alergií či kontaktů na rodiče zbytečně mnoho času.

Aplikace proto staví na průběžném převodu elektronických záznamů na papír:
- **Přehlednost v počítači**: Rychlé vyhledávání, čitelný záznam ošetření a okamžitá kontrola zdravotních omezení.
- **Dopisování na stávající list (Append Print)**: Nový záznam lze přitisknout na volné místo již vytištěné karty místo opakovaného tisku celé historie. Šetří se tím papír, šanon zůstává přehledný a dokumentace se snadno udržuje aktuální.
- **Bezpečí na papíře**: Dokumentace zůstává fyzicky založená v deskách ošetřovny připravená pro výpadek proudu, selhání techniky i kontrolu.
- **Kdy aplikace není vhodná**: Deník ZZA není vhodný pro tábory a akce bez stabilního přístupu k elektřině. Spolehlivé fungování vyžaduje pravidelné dobíjení zařízení a možnost průběžně tisknout dokumentaci na papír.

---

## Bezpečnost, soukromí & Offline (GDPR)

Zdravotnický deník pracuje s citlivými údaji účastníků (např. rodná čísla, alergie, chronická zdravotní omezení, kontakty na zákonné zástupce). Níže je pouze stručný přehled – **autoritativním dokumentem** jsou **[Zásady ochrany soukromí](https://dcaldr.github.io/denik-zza/privacy.html)**:

- **Lokální a offline provoz**: V aktuální verzi je aplikace navržena pro provoz bez nutnosti připojení k internetu, zakládání účtů či nastavování externích serverů.
- **Bez sledovacích nástrojů**: V aktuální verzi aplikace neobsahuje analytické, reklamní ani sledovací knihovny třetích stran.
- **Možná budoucí synchronizace mezi zařízeními**: V budoucích verzích může potenciálně vzniknout volitelná synchronizace mezi zařízeními. Pokud bude přidána, bude ve výchozím stavu vypnutá (opt-in) a aktivována vždy pouze ručně uživatelem.
- **Správa dat a kontrola**: Data jsou uložena lokálně v SQLite databázi (Drift) v zařízení uživatele. Správcem osobních údajů je výhradně pořadatel akce; vývojář aplikace k datům nemá přístup.
- **Zálohy a systémové prostředí**: Za případné automatické zálohy na úrovni operačního systému (např. cloudová záloha celého zařízení přes účet Google na Androidu) či zabezpečení exportovaných PDF souborů odpovídá nastavení a správa konkrétního zařízení.
- **Tiskový spooler a fyzické papírové výstupy**: Při tisku a generování dokumentů dochází k předání dat tiskovému spooleru operačního systému a vyrovnávací paměti tiskárny, které fungují mimo dosah aplikace. Za fyzické zabezpečení vytištěných papírových listů, šanonu ošetřovny i bezpečné nakládání s tiskovými výstupy odpovídá pořadatel akce.

Podrobný přehled je dostupný v dokumentu **[Zásady ochrany soukromí](https://dcaldr.github.io/denik-zza/privacy.html)**.

---

## Omezení odpovědnosti

- Aplikace je pomocný evidenční nástroj (zápisník) navržený s ohledem na praxi vedení zdravotnického deníku podle zákona č. 258/2000 Sb. (§ 11) a vyhlášky č. 106/2001 Sb. Nejedná se o certifikovaný zdravotnický prostředek. Přístup kontrolních orgánů (KHS) ke zvolené formě evidence nelze předjímat; čistě digitální vedení deníku proto není doporučeno a za formu dokumentace odpovídá pořadatel akce.
- Software je poskytován **„tak, jak je“ a bez jakékoliv záruky** funkčnosti, bezchybnosti či vhodnosti pro konkrétní účel.
- Používání aplikace nenahrazuje odborný úsudek zdravotníka ani zákonné povinnosti pořadatele zotavovací akce.
- Před zahájením akce je doporučeno ověřit funkčnost aplikace i kalibraci tisku na cílovém zařízení a průběžně udržovat papírovou dokumentaci / zálohu.
- Chování lokálně uložených dat při odinstalaci aplikace závisí na operačním systému, způsobu instalace a případných třetích stranách; odstranění všech dat nelze automaticky garantovat.

---

## Zpětná vazba a dočasná pravidla užití

- **Hlášení chyb a přispívání**: Chyby a náměty lze hlásit v záložce **[Issues](https://github.com/dcaldr/denik-zza/issues)** tohoto repozitáře (`dcaldr/denik-zza`). Sdílení odkazu na tento repozitář i zasílání Pull Requestů jsou vítány (o jejich přijetí rozhoduje autor projektu).
- **Licence (dočasný stav)**: Projekt směřuje k *source-available* licenci; finální podmínky budou doplněny v samostatném souboru `LICENSE`. Do té doby platí následující pravidla:
  - **Povoleno**:
    - použití hotových vydaných verzí na táborech a zotavovacích akcích po seznámení se s limitacemi projektu (vč. omezení ohledně elektřiny a papírové dokumentace),
    - úpravy (modifikace) zdrojového kódu pro vlastní potřebu (pokud jde o opravu chyby (bugfix), novou funkcionalitu či obecnější vylepšení, **prosím** o zvážení zaslání Pull Requestu ke zlepšení tohoto repozitáře `dcaldr/denik-zza`),
    - sdílení odkazu na tento oficiální repozitář i na jeho oficiálně vydané binárky ([Releases](https://github.com/dcaldr/denik-zza/releases)).
  - **Bez výslovného souhlasu není dovoleno**: prodej nezměněné (čisté) verze aplikace, její nabízení formou služby (SaaS), ani používání názvu projektu způsobem, který by vyvolával dojem oficiálního spojení nebo nejistotu ohledně původu verze.
  - **Individuální domluva**: Začlenění nebo úprava projektu v rámci jiné (placené i neplacené) aplikace, která bude jasně odlišená a nepůjde jen o přebalený „wrapper“, je možné projednat na základě žádosti a individuálního posouzení.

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

# Spuštění aplikace na Androidu (připojené zařízení nebo spuštěný emulátor)
flutter run -d android

# Spuštění E2E testu (Jurský Park Canary)
make bench-e2e-windows
make bench-e2e-android
```

### Projektový Make systém
Projekt obsahuje `Makefile` pro spouštění kontrol, E2E scénářů, generování ikon i sestavování balíčků:

```bash
make help               # Přehled všech dostupných cílů
make check              # Analýza kódu (fatal-warnings) + kontrola Drift schématu + testy
make check-available    # Výpis dostupných build nástrojů a cílů v prostředí
make icons              # Přegenerování aplikačních ikon

make bench-e2e-windows  # E2E scénář (Jurský Park Canary) na Windows
make bench-e2e-android  # E2E scénář na Androidu
make bench-e2e-linux    # E2E scénář na Linuxu

make windows-all        # Windows balíčky (windows-inno, windows-msix, windows-zip)
make android-all        # Android balíčky (android-apk, android-aab)
make linux-all          # Linux balíček přes WSL (linux-wsl)
make web                # Webový build

make release            # Sestavení dostupných produkčních balíčků + manifest
make release-test       # Testovací release bez produkčních certifikátů (clean + release)
make manifest           # Aktualizace manifestu vydání
make clean              # Vyčištění build/state výstupů
```

### Podpisy a certifikáty (release)
Produkční certifikáty a klíče **nepatří do gitu** (soubory `*.pfx` a klíče jsou ignorované v `.gitignore`):

- **Windows MSIX**: `make release` hledá certifikát na cestě `windows/msix_cert.pfx` (případně přes `$env:MSIX_CERT_PATH`). Heslo si vyžádá přes prompt nebo z `$env:MSIX_CERT_PASSWORD`. Bez certifikátu balení skončí chybou.
- **Android (APK / AAB)**: Pro produkční podpis je potřeba `android/upload-keystore.jks` (nebo `android/app/upload-keystore.jks`). Bez něj se balíček podepíše jen debug klíčem (`TEST_ONLY`) a Google Play takový AAB nepřijme.
- **Testovací build bez klíčů**: `make release-test` nepotřebuje produkční klíče ani certifikáty – nastaví `ALLOW_DEBUG_SIGNING=1` a `MSIX_ALLOW_TEST_CERT=1` a vytvoří testovací výstupy označené jako `TEST_ONLY_` (nejsou určeny k vydání).

### Automatizace v repozitáři (GitHub CI & Workflows)
- [`.github/workflows/db-schema-guard.yml`](.github/workflows/db-schema-guard.yml) – **Automatický strážce schématu databáze**: Kontroluje v každém Pull Requestu integritu Drift databáze, zabraňuje nechtěným změnám schématu bez navýšení `schemaVersion` a ověřuje přítomnost migračních snapshotů.
- [`.github/workflows/pages.yml`](.github/workflows/pages.yml) – **Deploy webu**: Publikuje dokumentaci a prezentační stránku ze složky `site/` na GitHub Pages.
