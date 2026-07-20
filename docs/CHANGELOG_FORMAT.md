# Changelog Formát - Česká adaptace

Formát přehledu změn pro Deník ZZA, založený na [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Soubor

- Název: `CHANGELOG.md` (kořen repozitáře)
- Slouží jako jediný zdroj pravdy — GitHub ho zobrazuje na stránce repozitáře
  a aplikace ho načítá jako Flutter asset pro zobrazení dialogu „Co je nového".

## Formát sekce

```
## [verze] - YYYY-MM-DD
### Kategorie
- Popis změny
```

## Kategorie

| English    | Czech          | Popis                                      |
|------------|----------------|---------------------------------------------|
| Added      | Přidáno        | Nové funkce                                 |
| Changed    | Změněno        | Změny v existující funkcionalitě            |
| Deprecated | Zastaralo      | Brzy odebrané funkce                        |
| Removed    | Odebráno       | Odebrané funkce                             |
| Fixed      | Opraveno       | Opravené chyby                              |
| Security   | Zabezpečení    | Bezpečnostní opravy                         |

## Pravidla

1. Nejnovější verze vždy nahoře (sestupné řazení)
2. Datum ve formátu ISO 8601: `YYYY-MM-DD`
3. Každá verze má svou sekci `## [verze] - datum`
4. Změny se zapisují jako `- popis` pod příslušnou kategorií
5. Sekce `## [Nepublikované]` (volitelné) — změny čekající na vydání
6. Text changelogu je v češtině

## Příklad

```markdown
# Přehled změn

Všechny významné změny v tomto projektu jsou dokumentovány v tomto souboru.

## [Nepublikované]

### Opraveno
- Opraven pád při tisku prázdného záznamu

## [1.0.0] - 2026-08-15
### Přidáno
- Přehled změn pro uživatele
- Podpora více jazyků

### Změněno
- Vylepšený layout formuláře pro nový záznam

### Opraveno
- Opravena synchronizace při offline režimu

## [0.99.0] - 2026-07-19
### Přidáno
- Počáteční verze aplikace Deník ZZA
```

## Parser (pro aplikaci)

Aplikace parse `CHANGELOG.md` v runtime:
1. Rozdělí podle `## [` hlaviček
2. Extrahuje verzi a datum
3. Filtruje verze mezi `lastSeenVersion` a aktuální verzi
4. Renderuje přes `flutter_markdown_plus`

## Odkazy

- [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/)
- [Semantic Versioning](https://semver.org/)
