# Anleitung: Fedora Versions-Upgrade im Dual-Boot Setup

Diese Anleitung ist speziell auf dein System angepasst:
* **Setup:** Dual-Boot System (Windows + Fedora Linux)
* **Standard-Bootloader:** Windows Boot Manager (`Boot0000`) – wegen BitLocker
* **Fedora EFI-Eintrag:** `Boot0001`

---

## Warum dieser Ablauf wichtig ist

Bei einem normalen Upgrade will Fedora neustarten, um die neuen Pakete vor dem Systemstart zu installieren. Weil der Rechner aber standardmäßig in Windows startet, würde das Upgrade abbrechen. 

Mit dem Befehl `efibootmgr -n 0001` sagen wir dem UEFI:  
> *„Nur für den nächsten einzigen Neustart bootet das System in Fedora. Danach gilt wieder Windows als Standard.“*

So läuft das Upgrade sauber durch, ohne BitLocker oder deinen Bootloader zu verstellen.

---

## Schritt-für-Schritt-Anleitung (z. B. für Fedora 45)

### 1. Aktuelles System auf den neuesten Stand bringen
Bevor du die Hauptversion wechselst, sollte Fedora 44 komplett aktuell sein:
```bash
update-system
```
*(Falls ein Kernel-Update dabei war, starte den Rechner vorher einmal kurz normal neu).*

---

### 2. Die neue Version herunterladen (im laufenden Betrieb)
Ersetze `45` durch die gewünschte Zielversion:
```bash
sudo dnf system-upgrade download --releasever=45
```
* Dieser Schritt lädt alle neuen Pakete im Hintergrund herunter.
* Du kannst währenddessen ganz normal weiterarbeiten.
* Bestätige eventuelle Abfragen mit `j` bzw. Enter.

---

### 3. Das Upgrade starten (Der entscheidende Dual-Boot-Schritt)
Prüfe zur Sicherheit kurz deine aktuelle UEFI-Boot-Nummer (falls ein BIOS- oder Windows-Update die Reihenfolge neu nummeriert hat):
```bash
sudo efibootmgr
```
*(Steht neben `Fedora` wie gewohnt `Boot0001`, nutze `0001` – andernfalls passe die vierstellige Nummer entsprechend an).*

Sobald der Download vollständig abgeschlossen ist, führe folgenden kombinierten Befehl aus:

```bash
sudo efibootmgr -n 0001 && sudo dnf system-upgrade reboot
```

* **Was jetzt passiert:**
  1. `efibootmgr -n 0001` setzt den einmaligen Start auf Fedora.
  2. Der Rechner startet neu und bootet **direkt in den Fedora-Upgrade-Bildschirm**.
  3. Du siehst einen Fortschrittsbalken (dauert meist 10–25 Minuten je nach SSD/Internet).
  4. Nach Abschluss startet der Rechner neu und bootet wieder ganz regulär in Windows (oder per Boot-Menü in dein neues Fedora).

---

### 4. Nachbereitung (im neuen System)
Sobald du das erste Mal in die neue Fedora-Version gebootet hast, kannst du die temporären Upgrade-Dateien aufräumen:
```bash
sudo dnf system-upgrade clean
```

Fertig! Dein System läuft nun auf der neuen Hauptversion.
