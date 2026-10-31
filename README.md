# Universal Linux System Updater & Upgrade Manager

Ein schlankes, modulares und dual-boot-sicheres Update-System für moderne Linux-Distributionen (Fedora, Ubuntu/Debian, Arch Linux, openSUSE) mit nativer Flatpak- und Snap-Unterstützung, intelligenter Neustart-Prüfung und vollständiger Sprachunabhängigkeit (Deutsch/Englisch).

---

## Projektübersicht

Dieses Projekt automatisiert und vereinheitlicht die regelmäßige Aktualisierung von Linux-Systemen und Desktop-Applikationen. Es verhindert störende Hintergrundblockaden, schützt Dual-Boot-Konfigurationen (insbesondere mit Windows BitLocker) bei Versions-Upgrades und bietet ein konsistentes, sicheres Terminal-Interface.

### Kompatibilitäts-Matrix

| Distribution | Nativer Paketmanager | Desktop-Apps | Neustart-Erkennung | Upgrade-Prüfung |
| :--- | :--- | :--- | :--- | :--- |
| **Fedora / RHEL** | DNF5 / DNF4 | Flatpak & Snap | `dnf5 --disablerepo='*' needs-restarting -r` | Bodhi API (z. B. F44 ➔ F45) |
| **Ubuntu / Debian / Mint** | APT (`apt-get`) | Flatpak & Snap | `/run/reboot-required` & `needrestart` | `do-release-upgrade` (siehe Guide) |
| **Arch Linux / Manjaro** | Pacman | Flatpak & Snap | `/usr/lib/modules/$(uname -r)` | Rolling Release (kontinuierlich) |
| **openSUSE** | Zypper | Flatpak & Snap | `zypper needs-rebooting` | Distribution-Upgrade (Leap/Tumbleweed) |

---

### Projektstruktur

```text
system-updater/
├── README.md                              # Projektdokumentation & Architektur
├── install.sh                             # Installations-, Deinstallations- & Status-Skript
├── bin/
│   ├── check-updates.sh                  # Hintergrundprüfung, Benachrichtigung & GUI-Trigger
│   └── update-system                     # Universeller 1-Klick-Terminal-Befehl für Updates
├── systemd/
│   ├── check-updates.service             # Systemd User Service (oneshot)
│   └── check-updates.timer               # Systemd User Timer (täglich 18:00 Uhr mit Nachholfunktion)
└── docs/
    ├── Fedora_Versions_Upgrade_Anleitung.md  # Dual-Boot-spezifische Anleitung für Hauptversions-Upgrades
    └── ANPASSUNG_ANDERES_LINUX_SYSTEM.md     # Leitfaden für andere Distros & Single-Boot
```

---

## Kernkomponenten und Funktionsweise

### 1. `bin/update-system` (Universeller 1-Klick-Terminal-Befehl)
Der zentrale Befehl im Terminal, um das gesamte System mit einem einzigen Aufruf sicher und übersichtlich zu aktualisieren:
```bash
update-system
```
**Features & Highlights:**
- **Automatische Paketmanager-Erkennung:** Erkennt dynamisch, ob DNF5, DNF, APT, Pacman oder Zypper installiert ist, und führt anschließend Flatpak- und Snap-Updates aus.
- **Konsistentes Modul-Design:** Jeder Schritt wird visuell sauber formatiert (`╭── [ Modul ] ... ╰── Erledigt`).
- **Intelligente Neustart-Prüfung (0s Wartezeit bei aktuellem System):**
  - Erkennt automatisch, ob tatsächlich Pakete aktualisiert wurden.
  - Sind alle Pakete bereits auf dem neuesten Stand, wird der zeitintensive Prozess-Scan **komplett übersprungen** – das Skript endet sofort ohne Pause.
  - Wurden Kern- oder Systemkomponenten aktualisiert, startet die sichtbare Prüfung (`╭── [ Systemstatus: Neustart-Prüfung ]`) mit dem passenden Werkzeug der Distribution (`needs-restarting`, `/run/reboot-required`, `needrestart`, `zypper` oder Kernel-Modul-Abgleich).
- **Failsafe & Signal-Handling:** Fängt Abbrüche (`Ctrl+C` / `SIGINT`, `SIGTERM`, `SIGHUP`) sauber ab, räumt temporäre Logdateien rückstandslos auf und fasst fehlgeschlagene Schritte übersichtlich zusammen.

### 2. `bin/check-updates.sh` (Automatische Hintergrundprüfung)
Wird täglich durch den Systemd-User-Timer aufgerufen und führt eine geräuschlose Prüfung im Hintergrund durch:
1. **Standby- & WLAN-Puffer:** Wartet nach dem Aufklappen des Laptops bzw. Aufwachen aus dem Deep-Sleep bis zu 20 Sekunden auf eine aktive Verbindung, um Fehlalarme ohne Internetverbindung still abzufangen (`exit 0`).
2. **Paket-Prüfung:** Zählt native Systemupdates (DNF5, DNF, APT, Pacman, Zypper) sprachneutral mit `LC_ALL=C`.
3. **Flatpak-Prüfung ohne False Positives:** Verwendet `echo "n" | LC_ALL=C flatpak update 2>&1` mit Zeilenzählung statt fehleranfälligem `remote-ls`.
4. **Snap-Prüfung:** Erkennt ausstehende Snap-Aktualisierungen.
5. **Universal-Terminal-Erkennung:** Öffnet bei Bedarf automatisch das installierte Terminal (Ptyxis, GNOME Terminal, Ghostty, Konsole, XFCE Terminal, xterm).
6. **Desktop-Benachrichtigung (`notify-send`):**
   - Interaktive Buttons *„Jetzt aktualisieren“* und *„Später“* mit 5-Minuten-Timeout gegen Festfrieren im Desktop-Tray.
   - **Terminal-Failsafe:** Bei Klick auf *„Jetzt aktualisieren“* schließt sich das Terminal nach erfolgreichem Update nach 5 Sekunden automatisch. Tritt jedoch ein Fehler auf oder bricht das Update ab, bleibt das Terminalfenster geöffnet (`read Enter`), damit Fehlermeldungen nicht verloren gehen.
7. **Fedora Versions-Upgrade Check (Bodhi API):**
   - Prüft wöchentlich gegen die Bodhi API (`bodhi.fedoraproject.org`), ob ein neues Fedora-Hauptversion-Release (z. B. Fedora 45 bei installiertem Fedora 44) als `current` freigegeben ist.
   - Bietet einen Direkt-Button *„Anleitung öffnen“*, der die passende Schritt-für-Schritt-Anleitung anzeigt. Auf Nicht-Fedora-Systemen wird dieser Block automatisch übersprungen.

### 3. Systemd User Timer & Service
- **Timer (`check-updates.timer`):** Startet standardmäßig täglich um 18:00 Uhr (`OnCalendar=*-*-* 18:00:00`).
- **Lastspitzen-Schutz (`RandomizedDelaySec=5min`):** Verhindert gleichzeitige Anfragen an Update-Server.
- **Nachholfunktion (`Persistent=true`):** War das System zur geplanten Zeit ausgeschaltet oder im Standby, wird die Prüfung beim nächsten Start automatisch nachgeholt.
- **Benutzerunabhängig:** Läuft im User-Space (`systemctl --user`), nutzt `%h` anstelle absoluter Pfade und hat direkten Zugriff auf Desktop-Benachrichtigungen.

---

## Installation & Verwaltung

```bash
# Projekt installieren und Systemd-Timer aktivieren:
./install.sh install

# Status prüfen (Timer, nächster Lauf, Binaries):
./install.sh status

# Deinstallieren (entfernt Binaries und Systemd-Units):
./install.sh uninstall
```

---

## Dual-Boot & Windows BitLocker Absicherung

Auf Dual-Boot-Systemen (insbesondere mit Windows BitLocker) besteht bei Hauptversions-Upgrades die Gefahr, dass ein automatischer Neustart direkt in Windows bootet und das Upgrade abbricht:
- **Lösung:** Das Skript dokumentiert und unterstützt den einmaligen UEFI-Bootaufruf mit `efibootmgr`:
  ```bash
  sudo efibootmgr -n <Linux-Boot-ID> && sudo dnf system-upgrade reboot
  ```
- Dadurch bootet das Gerät genau einmal in Linux, schließt das Distributions-Upgrade ab und behält danach die reguläre Bootreihenfolge für Windows unangetastet bei.
- Detaillierte Schritt-für-Schritt-Anleitungen befinden sich in:
  - [`docs/Fedora_Versions_Upgrade_Anleitung.md`](docs/Fedora_Versions_Upgrade_Anleitung.md)
  - [`docs/ANPASSUNG_ANDERES_LINUX_SYSTEM.md`](docs/ANPASSUNG_ANDERES_LINUX_SYSTEM.md)

---

## Firmware- & BIOS-Updates (`fwupd`)

Das Skript aktualisiert Betriebssystempakete und Desktop-Anwendungen. Hardware-nahe Firmware (UEFI, Controller, SSDs) wird wie folgt gehandhabt:
- **Im Dual-Boot (Windows + Linux):** Werden Windows Update oder OEM-Tools (Lenovo Vantage, Dell Command, HP Support Assistant) genutzt, flashen diese Firmware-Updates direkt auf die Chips. Linux profitiert beim nächsten Start automatisch davon.
- **Manuelle Prüfung unter Linux:**
  ```bash
  fwupdmgr refresh && fwupdmgr get-updates
  ```
  *(Falls Aktualisierungen vorliegen: `fwupdmgr update` immer mit angeschlossenem Netzteil ausführen).*

---

## Haftungsausschluss & Verifikations-Pflicht für KI-Agenten

> [!NOTE]
> Dieses Projekt wird „wie es ist“ (as-is) ohne Gewährleistung bereitgestellt. Es gibt keine Garantie, dass alle Funktionen auf jeder beliebigen Linux-Distribution oder individuellen Desktop-Konfiguration out-of-the-box identisch funktionieren (beispielsweise erfordern einige Distributionen Root-Rechte zum Aktualisieren von Paketlisten, minimale Window-Manager benötigen separate Notification-Daemons).
>
> **Wichtig für automatisierte Deployments / KI-Assistenten:**  
> Bei der Einrichtung auf einem neuen System muss die Funktionalität immer aktiv getestet und verifiziert werden (`./install.sh status`, Testlauf von `check-updates.sh`, Terminal-Verifikation). Siehe [Leitfaden für Agenten](docs/ANPASSUNG_ANDERES_LINUX_SYSTEM.md#8-checkliste--verifikations-pflicht-für-ki-agenten-agent-instructions).
