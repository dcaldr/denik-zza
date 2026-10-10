# Jak přispívat do projektu Deník ZZA

Tento projekt slouží táborovým zdravotníkům v polních podmínkách a pracuje s citlivými zdravotními údaji dětí. Spolehlivost, bezpečnost dat a stabilita mají absolutní přednost před rychlým přidáváním funkcí.

---

## 🛡️ Základní principy vývoje

### 1. Defenzivní přístup (Defensive by Design)
* **Validace vstupů**: Všechny vstupy (CSV import, uživatelské formuláře, souborové operace) musí být důsledně ověřovány.
* **Ochrana dat dětí**: Žádné tiché selhání ani pád nesmí vést ke ztrátě rozepsaného ošetření nebo poškození lokální databáze.
* **Respekt k hardwarové realitě**: Počítejte s nestabilními tiskárnami (zaseknutí papíru, docházející toner, různé podavače) i možným náhlým vypnutím počítače.
* **Minimální sliby navenek**: V textech, rozhraních a chybových hláškách neslibujte chování, které závisí na třetích stranách nebo které nemůžeme 100% garantovat.
* **Offline funkčnost**: Veškerá nová i upravená logika musí být plně funkční v offline režimu bez nutnosti připojení k internetu.

---

## 📝 Konvence commit zpráv (Smart Git Messages)

Všechny commit zprávy musí používat oddělovač `:` hned za typem změny:

### Standardní Conventional Commits
- `feat:` nová funkcionalita
- `fix:` oprava chyby
- `docs:` změny pouze v dokumentaci
- `style:` formátování kódu bez vlivu na význam
- `refactor:` úprava kódu, která nepřidává funkci ani neopravuje chybu
- `perf:` optimalizace výkonu
- `test:` přidání chybějících nebo oprava existujících testů
- `chore:` úpravy build skriptů, knihoven nebo podpůrných nástrojů

### Specifické doplňky projektu
- `init:` inicializace souboru/složky bez složité logiky
- `add:` menší přídavek než plnohodnotná `feat`
- `upgrade:` aktualizace knihoven nebo závislostí
- `ref:` zkrácená forma pro refactoring
- `change:` úprava měnící stávající sdílené chování
