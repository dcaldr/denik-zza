# Post-v1 TODO: Ukládání dat mimo prostor aplikace a zálohování (Android & Desktop)

**Cílová verze:** Post-v1  
**Kategorie:** Data Persistence / File Storage / Safety  
**Platformy:** Android (prioritně), Windows / Desktop  

---

## 1. Současný stav a kontext

* V současné verzi jsou data aplikace (lokální databáze SQLite a související soubory) ukládána ve výchozím aplikačním úložišti (např. na Androidu v privátním adresáři aplikace `app_flutter/` či `databases/`).
* **Riziko ztráty dat:** Při odinstalování aplikace ze zařízení operační systém (zejména Android) automaticky smaže celý privátní sandbox aplikace. Pokud uživatel aplikaci odinstaluje (např. při reinstalaci, řešení problémů nebo omylem), přijde o veškerá data ošetřovny a účastníků, pokud si předtím nevytiskl papírové sestavy.

---

## 2. Požadavky a možnosti řešení (Post-v1)

### A. Možnost změny úložiště mimo prostor aplikace (External / Documents Storage)
* Umožnit uživateli (zejména na Androidu přes Storage Access Framework / DocumentFile nebo výběr složky v Documents) zvolit umístění databáze a pracovních souborů mimo privátní prostor aplikace.
* Při odinstalaci aplikace tak databáze zůstane zachována v uživatelském úložišti a po nové instalaci stačí složku znovu namapovat.

### B. Manuální a automatická zálohovací funkce (Backup & Restore)
* **Export zálohy:** Tlačítko v nastavení pro okamžitý export kompletní zálohy databáze (např. `denik_zza_backup_YYYY-MM-DD.sqlite` nebo šifrovaný `.zip`) do složky *Stažené soubory* / *Dokumenty* nebo sdílení přes systémový dialog.
* **Import / Obnova:** Možnost obnovit stav databáze ze záložního souboru.
* **Pravidelná / automatická záloha:** Možnost vytvořit snapshot databáze při uzavření aplikace nebo po skončení dne akce.

---

## 3. Priorita a návaznost

* **Priorita:** Střední pro provoz po V1.
* Pro verzi 1.0 je primární ochranou dat fyzický tisk a papírový šanon, což odpovídá základní filozofii aplikace. Tato funkce výrazně zvýší digitální bezpečnost dat při dlouhodobém provozu na Android tabletech.
