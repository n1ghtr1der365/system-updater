# Fedora System Updater & Upgrade Manager

Ein schlankes, intelligentes und dual-boot-sicheres Update-System für Fedora Linux (Workstation) mit nativer Flatpak-Unterstützung und Sprachunabhängigkeit (Deutsch/Englisch).

---

## Projektübersicht

Dieses Projekt automatisiert die regelmäßige Aktualisierung von Fedora Linux (RPM / DNF5) und Flatpak-Applikationen, ohne störende Hintergrundblockaden zu verursachen oder Dual-Boot-Systeme (insbesondere mit BitLocker auf Windows) bei Hauptversionsupgrades zu gefährden.

### Projektstruktur

```text
system-updater/
├── README.md                              # Projektdokumentation & Architektur
├── install.sh                             # Installations-, Deinstallations- & Status-Skript
├── bin/
│   ├── check-updates.sh                  # Hauptskript: Prüfung, Benachrichtigung & GUI-Trigger
│   └── update-system                     # 1-Klick-Terminal-Befehl für manuelle Updates
├── systemd/
│   ├── check-updates.service             # Systemd User Service (oneshot)
│   └── check-updates.timer               # Systemd User Timer (täglich 18:00 Uhr mit Nachholfunktion)
└── docs/
    ├── Fedora_Versions_Upgrade_Anleitung.md  # Dual-Boot spezifische Anleitung für Hauptversions-Upgrades
    └── ANPASSUNG_ANDERES_LINUX_SYSTEM.md     # Leitfaden für andere Distros (Ubuntu, Arch, etc.) & Single-Boot
```

---

## Komponenten und Funktionsweise

### 1. `check-updates.sh` (Automatische Hintergrundprüfung)
Wird täglich durch den Systemd-User-Timer aufgerufen und führt folgende Schritte aus:
1. **Netzwerk-Check:** Wartet nach dem Aufwachen aus dem Standby/Deep-Sleep bis zu 20 Sekunden auf eine aktive WLAN-Verbindung. Ist kein Internet da, bricht das Skript still ab (`exit 0`), ohne Fehlermeldungen zu werfen.
2. **DNF5 / RPM-Prüfung:** Prüft via `dnf5 check-upgrade --refresh` auf native Pakete. Nutzt den Standard-Exit-Code 100 von DNF, um verfügbare Updates zu erkennen, und zählt diese sprachneutral mit `LC_ALL=C`.
3. **Flatpak-Prüfung:** Prüft installierte Desktop-Apps sprachneutral über `echo "n" | LC_ALL=C flatpak update` und filtert temporäre Locks oder Verbindungsfehler zuverlässig heraus.
4. **Terminal-Erkennung:** Unterstützt out-of-the-box Ptyxis, GNOME Terminal, Ghostty, Konsole, XFCE Terminal und xterm.
5. **Interaktive Benachrichtigung & Failsafes:** Sendet eine Desktop-Meldung via `notify-send` (abgesichert mit 5-Minuten-Timeout gegen Hänger im GNOME-Tray) mit den Buttons *„Jetzt aktualisieren“* und *„Später“*.
   - Bei Klick auf *„Jetzt aktualisieren“* wird `update-system` in einem geschützten Terminal mit Live-Fortschritt und Passwort-Eingabe geöffnet.
   - **Failsafe:** Bei Erfolg schließt sich das Fenster nach 5 Sekunden automatisch (inkl. Hinweis, falls ein Neustart wegen Kernel-/System-Updates empfohlen wird). Tritt jedoch ein Fehler auf oder bricht das Update ab, bleibt das Terminalfenster dauerhaft geöffnet (`read Enter`) und meldet den Fehlercode rot hervorhebend, damit nichts verloren geht.
6. **Fedora Versions-Upgrade Check (Bodhi API):**
   - Prüft maximal einmal alle 7 Tage gegen die offizielle Fedora Bodhi API (`bodhi.fedoraproject.org`), ob eine neuere Hauptversion (z. B. Fedora 45 bei aktuellem Fedora 44) als `current` freigegeben ist.
   - Bietet einen Aktionsbutton *„Anleitung öffnen“*, der die Dual-Boot-Schritt-für-Schritt-Anleitung (sprachunabhängig via `xdg-user-dir DOCUMENTS`) anzeigt.

### 2. `update-system` (Manueller CLI-Befehl)
Ein praktischer Helper-Befehl im Terminal, um jederzeit ohne Nachdenken das gesamte System (DNF5 + Flatpak + Snap) mit einem einzigen Befehl zu aktualisieren. Schlägt ein einzelner Paketmanager fehl, laufen die übrigen (z. B. Flatpak) trotzdem durch und der Fehler wird am Ende zusammengefasst. Zudem prüft das Skript via `needs-restarting -r`, ob nach Kernel- oder Core-Updates ein Neustart erforderlich ist:
```bash
update-system
```

### 3. Systemd User Timer & Service
- **Timer (`check-updates.timer`):** Startet täglich um 18:00 Uhr.
- **Randomized Delay (`RandomizedDelaySec=5min`):** Verhindert Lastspitzen auf Update-Servern.
- **Persistent (`Persistent=true`):** War das Notebook um 18:00 Uhr zugeklappt oder ausgeschaltet, wird die Prüfung sofort nach dem nächsten Aufwachen nachgeholt.
- Läuft als User-Service (`systemctl --user`), wodurch direkter Zugriff auf DBus, Benachrichtigungen und Wayland/X11-Sitzungen gewährleistet ist. Verwendet `%h` für maximale Benutzerunabhängigkeit.

---

## Besonderheiten & Dual-Boot / BitLocker Absicherung

- **Resilient nach Standby:** Verhindert Fehlalarme beim Aufklappen des Laptops durch die intelligente Ping-Warteschleife.
- **Zuverlässige Flatpak-Erkennung:** Verwendet `echo "n" | LC_ALL=C flatpak update` statt `flatpak remote-ls --updates`. Dies verhindert False Positives (Metadaten-Ref-Bumps trotz identischer App-Versionen) und garantiert Sprachunabhängigkeit.
- **Keine Hintergrund-Blockaden:** Updates werden nie heimlich im Hintergrund ohne Root-Passwort eingespielt. Der Nutzer behält die Kontrolle, sieht im Ptyxis-Terminal genau was passiert und kann sein Passwort sicher eingeben.
- **Bodhi-API Direktabfrage:** Statt unzuverlässiger Heuristiken fragt ein Python-Einzeiler direkt den Release-Status von Fedora ab.
- **Dual-Boot mit Windows BitLocker:**
  - Auf Geräten mit BitLocker startet das UEFI standardmäßig in den Windows Boot Manager (`Boot0000`).
  - Ein normales `dnf system-upgrade reboot` würde in Windows neustarten und das Upgrade abbrechen.
  - Die integrierte Anleitung erklärt die Lösung mit `sudo efibootmgr -n 0001`, wodurch der Laptop *einmalig* in Fedora bootet, das Upgrade ausführt und danach die Bootreihenfolge für Windows unangetastet lässt.

---

## Installation & Verwaltung

```bash
# Projekt installieren und Timer aktivieren:
./install.sh install

# Status prüfen (Timer & letzter Lauf):
./install.sh status

# Deinstallieren:
./uninstall.sh
# (oder: ./install.sh uninstall)
```

---

## Portierung auf andere Distributionen & Rechner

Siehe ausführliche Anleitung in [`docs/ANPASSUNG_ANDERES_LINUX_SYSTEM.md`](docs/ANPASSUNG_ANDERES_LINUX_SYSTEM.md):
- Single-Boot vs. Dual-Boot Anpassungen (`efibootmgr`)
- Ubuntu / Debian (`apt` & `do-release-upgrade`)
- Arch Linux (`pacman`)
- openSUSE (`zypper`)
- Andere Terminal-Emulatoren und Desktop-Umgebungen
- **Checkliste für KI-Agenten & Assistenten:** Wichtige Fallstricke (Boot-IDs, Flatpak-Filter) für automatisierte Setups auf Fremdrechnern

---

## Ergänzung: Firmware- & BIOS-Updates (Hardware & Dual-Boot)

Das Skript kümmert sich vollautomatisch um Betriebssystem-Pakete (DNF5/RPM) sowie Desktop-Apps (Flatpak & Snap). Für hardwarenahe Firmware (UEFI/BIOS, SSDs, Kamera, Controller) gilt:

- **Im Dual-Boot Setup (Windows + Linux):**  
  Wenn du ab und zu in Windows bootest, übernimmt **Windows Update** bzw. das herstellereigene Update-Tool (z. B. Lenovo Vantage, Dell Command Update, HP Support Assistant) die BIOS- und Firmware-Aktualisierungen bereits vollautomatisch. Da die Firmware direkt in die Hardware-Chips geschrieben wird, ist sie betriebssystemübergreifend aktiv (Linux profitiert sofort davon).
- **Prüfung unter Linux (optional, alle paar Monate):**  
  Solltest du längere Zeit rein auf Linux unterwegs sein, kannst du verfügbare Firmware-Updates manuell prüfen:
  ```bash
  fwupdmgr refresh && fwupdmgr get-updates
  ```
  *(Falls ein Update vorliegt: `fwupdmgr update` – immer mit angeschlossenem Netzteil ausführen!)*

---

## Haftungsausschluss & Verifikations-Hinweis (Disclaimer)

> [!NOTE]
> Dieses Projekt wird „wie es ist“ (as-is) ohne Gewährleistung bereitgestellt. Es gibt keine Garantie, dass alle Funktionen auf jeder beliebigen Linux-Distribution oder Desktop-Konfiguration out-of-the-box identisch funktionieren (beispielsweise erfordert die APT-Cache-Aktualisierung auf Debian/Ubuntu Root-Rechte, Minimal-Window-Manager benötigen oft manuelle Notification-Daemons).
> 
> **Wichtig für automatisierte Deployments / KI-Assistenten:**  
> Bei der Einrichtung auf einem neuen Rechner oder einer neuen Distribution muss die Funktionalität immer aktiv getestet und verifiziert werden (`./install.sh status`, Testlauf von `check-updates.sh`, Terminal-Verifikation). Siehe [Leitfaden für Agenten](docs/ANPASSUNG_ANDERES_LINUX_SYSTEM.md#8-checkliste--verifikations-pflicht-für-ki-agenten-agent-instructions).

