# Nedostavil se, pozdní příchody a předčasné odchody

Tento dokument slouží jako podklad a hrubá idea pro budoucí řešení nestandardních stavů docházky účastníků (nedostavení se na akci, pozdní příjezdy a předčasné odjezdy).

---

## 1. Základní myšlenka a stavy
Potřeba systematicky evidovat a řešit:
* **Nedostavil se** (účastník vůbec nedorazil na tábor).
* **Pozdní příchod** (účastník dorazil později než při hromadném příjezdu/filtru).
* **Předčasný odchod** (účastník odjíždí z tábora dříve).

---

## 2. Možnosti v UI (Návrhy k rozpracování)

### A. Seznam účastníků
* Možnost přepínače na seznamu účastníků, kterým by se aktivovalo rozšířené UI (např. 3 akční tlačítka pro jednotlivé stavy).

### B. Příjmový formulář
* Přidat někam nahoru malá tlačítka pro označení těchto stavů (pro „nedostavil se“ a „pozdní příchod“, s výjimkou odchodu).
* Důvod umístění nahoru: stávající akce příchodu jsou dole na konci formuláře, což je pro tyto specifické stavy daleko.

### C. Další místa v aplikaci
* Rozmyslet další vhodná místa v aplikaci, kde by mělo smysl tyto stavy nastavovat a spravovat (např. detail účastníka apod.).

---

## 3. Vazba na záznamy
* **Předčasný odchod** by měl v systému automaticky generovat záznam (záznam o odjezdu / ukončení pobytu účastníka).
