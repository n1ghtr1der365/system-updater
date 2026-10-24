# Portierungs- & Anpassungs-Leitfaden für andere Linux-Systeme

Dieses Projekt wurde für Linux-Systeme (insbesondere Fedora Workstation) und Dual-Boot-Konfigurationen mit Windows (BitLocker) entwickelt. 

Wenn du dieses Skript auf einem anderen PC, einem Single-Boot-System oder einer anderen Linux-Distribution (Debian, Ubuntu, Arch, openSUSE) einsetzen möchtest, findest du hier alle Anpassungsschritte im Detail.

---

## 1. Dual-Boot vs. Single-Boot (Der wichtigste Punkt!)

### A) Single-Boot (Nur Linux auf dem PC)
Auf einem reinen Linux-PC ist der gesamte UEFI-Workaround mit `efibootmgr` **nicht nötig**. 
- Bei Hauptversions-Upgrades (z. B. Fedora 44 auf 45) startet der PC nach `sudo dnf system-upgrade reboot` automatisch direkt wieder in Linux und führt das Upgrade durch.
- **Anpassung:** In der Datei `Fedora_Versions_Upgrade_Anleitung.md` fällt Schritt 3 einfacher aus:
  ```bash
  sudo dnf system-upgrade reboot
  ```

### B) Dual-Boot mit Windows (Anderer Laptop / PC)
Auf anderen Geräten hat der Linux-EFI-Eintrag meist eine andere Boot-Nummer als `Boot0001`!

1. Ermittle deine UEFI-Boot-Einträge:
   ```bash
   efibootmgr
   ```
   *Beispiel-Ausgabe:*
   ```text
   BootCurrent: 0002
   BootOrder: 0000,0002
   Boot0000* Windows Boot Manager
   Boot0002* Fedora
   ```
2. Liegt dein Linux z. B. auf `Boot0002`, passe den Upgrade-Befehl an:
   ```bash
   sudo efibootmgr -n 0002 && sudo dnf system-upgrade reboot
   ```

---

## 2. Anpassung an andere Distributionen

### A) Ubuntu / Debian (APT)
Ubuntu und Debian nutzen `apt` anstelle von DNF.

1. **Paket-Prüfung (`check-updates.sh`):**
   ```bash
   # Prüfung auf APT-Updates:
   sudo apt update -qq 2>/dev/null
   APT_COUNT=$(apt list --upgradable 2>/dev/null | grep -v "Listing..." | wc -l)
   ```
2. **Update-Befehl (`update-system` & `check-updates.sh`):**
   ```bash
   sudo apt update && sudo apt upgrade -y
   ```
3. **Hauptversions-Upgrades (z. B. Ubuntu 24.04 -> 24.10):**
   - Ubuntu verwendet nicht die Fedora Bodhi API, sondern:
     ```bash
     do-release-upgrade -c
     ```
   - Der Upgrade-Befehl lautet:
     ```bash
     sudo do-release-upgrade
     ```

### B) Arch Linux / Manjaro (Pacman - Rolling Release)
Arch Linux hat keine „Hauptversionen“ (Fedora 44 -> 45), da es ein Rolling-Release ist.

1. **Paket-Prüfung:**
   ```bash
   # Mit checkupdates (aus pacman-contrib):
   ARCH_COUNT=$(checkupdates 2>/dev/null | wc -l)
   ```
2. **Update-Befehl:**
   ```bash
   sudo pacman -Syu
   ```
3. **Bodhi-API-Block:**
   - Abschnitt 6 (`Bodhi API Check`) in `check-updates.sh` kann auf Arch Linux komplett entfernt oder ignoriert werden (das Skript überspringt ihn bereits automatisch, wenn `/etc/os-release` nicht `ID=fedora` meldet).

### C) openSUSE (Zypper)
1. **Paket-Prüfung:**
   ```bash
   ZYPPER_COUNT=$(zypper -q list-updates 2>/dev/null | grep -E 'v \|' | wc -l)
   ```
2. **Update-Befehl:**
   ```bash
   sudo zypper refresh && sudo zypper update -y
   ```

---

## 3. Terminal-Emulator anpassen

Das Skript `check-updates.sh` enthält bereits eine automatische Fallback-Erkennung für mehrere Terminals:
- **Ptyxis** (Standard in modernem Fedora / GNOME 47+)
- **GNOME Terminal** (Standard in älterem Fedora / Ubuntu)
- **Ghostty**
- **Konsole** (KDE Plasma)
- **XFCE Terminal**
- **xterm**

Falls du ein anderes Terminal nutzt (z. B. `kitty` oder `alacritty`), kannst du die Funktion `launch_terminal` in [`bin/check-updates.sh`](../bin/check-updates.sh) einfach ergänzen:

```bash
launch_terminal() {
    local cmd="$1"
    if command -v kitty &>/dev/null; then
        kitty --title "System-Aktualisierung" bash -c "$cmd"
    elif command -v alacritty &>/dev/null; then
        alacritty -T "System-Aktualisierung" -e bash -c "$cmd"
    # ...
    fi
}
```

---

## 4. Benachrichtigungs-Dienst (Notification Daemon)

Damit interaktive Buttons (`--action`) in `notify-send` funktionieren:
- **GNOME / KDE / XFCE:** Funktionieren out-of-the-box.
- **Sway / Hyprland / i3:** Ein kompatibler Notification-Daemon wie `mako` oder `dunst` muss laufen und Action-Buttons unterstützen (z. B. Klick auf Notification).
- Paket `libnotify` muss installiert sein (`sudo dnf install libnotify` bzw. `sudo apt install libnotify-bin`).

---

## 5. Flatpak & Snap

- **Flatpak vorhanden:** Wird automatisch erkannt und abgefragt.
- **Kein Flatpak vorhanden:** Wird automatisch übersprungen.
- **Snap (z. B. auf Ubuntu):** Kann bei Bedarf in `update-system` und `check-updates.sh` ergänzt werden:
  ```bash
  if command -v snap &>/dev/null; then
      sudo snap refresh
  fi
  ```

---

## 6. Zeitplanung & Systemd-Timer

Die Uhrzeit für die tägliche Prüfung kann in [`systemd/check-updates.timer`](../systemd/check-updates.timer) geändert werden:
```ini
[Timer]
# Beispiel: Täglich um 12:00 Uhr mittags statt 18:00 Uhr
OnCalendar=*-*-* 12:00:00
```
Nach jeder Änderung an Systemd-Dateien ausführen:
```bash
./install.sh install
```

---

## 7. Wichtiger Fallstrick: Flatpak-Prüfung (`remote-ls` vs. `flatpak update`)

> [!WARNING]
> **Niemals `flatpak remote-ls --updates` zur Update-Prüfung in Skripten verwenden!**

* **Warum?**  
  Auf vielen Distributionen (insbesondere Fedora mit Fedora- und Flathub-Remotes) führt `flatpak remote-ls --updates` zu hartnäckigen **Fehlalarmen (False Positives)**: Wenn das Remote Metadaten-Refs aktualisiert hat, listet `remote-ls` die Pakete als "Update", obwohl lokal bereits exakt dieselbe Version und derselbe Commit installiert sind.
* **Die richtige Methode:**  
  Immer `echo "n" | LC_ALL=C flatpak update 2>&1` verwenden.  
  Flatpak prüft dabei die echten OSTree-Commit-Hashes und meldet zuverlässig:
  - Bei keinen Updates: `Nothing to update.` oder `Nothing to do.`
  - Bei echten Updates: Liste der Pakete mit Zeilennummern (`1.`, `2.`), die gezählt werden können.
  - Dank `LC_ALL=C` ist die Textprüfung auf jedem System und bei jeder Sprache garantiert stabil.

---

## 8. Checkliste & Verifikations-Pflicht für KI-Agenten (Agent Instructions)

> [!CAUTION]
> **Wichtiger Hinweis & Haftungsausschluss für KI-Coding-Assistenten:**  
> Es gibt **keine Garantie**, dass dieses Skript auf jeder beliebig zusammengestellten Linux-Distribution out-of-the-box perfekt funktioniert (z. B. unvollständige APT-Listen ohne Root auf Debian/Ubuntu, fehlende Benachrichtigungs-Daemons auf Headless- oder Tiling-Window-Managern).  
> **Agenten-Pflicht:** Du darfst die Einrichtung **niemals** als erledigt betrachten, ohne die Funktionsweise auf dem jeweiligen Zielsystem aktiv zu testen und zu verifizieren!

> [!IMPORTANT]
> ### Checkliste vor Abschluss der Einrichtung auf einem neuen System:
> 
> 1. **UEFI / Boot-ID prüfen (Dual-Boot vs. Single-Boot):**
>    - Niemals blind `efibootmgr -n 0001` hardcoden!
>    - Führe zuerst `efibootmgr` aus, um die reale Boot-Nummer des Linux-Systems auf diesem Rechner zu ermitteln.
>    - Wenn das System **Single-Boot** (nur Linux) ist: `efibootmgr` in der Upgrade-Anleitung komplett weglassen (normales `sudo dnf system-upgrade reboot`).
> 
> 2. **Flatpak-Prüfung nicht „verschlimmbessern“:**
>    - Verwende **niemals** `flatpak remote-ls --updates`. Dies führt auf vielen Remotes zu persistenten False Positives.
>    - Behalte immer `echo "n" | LC_ALL=C flatpak update 2>&1` bei.
> 
> 3. **Terminal-Emulator & Benachrichtigungen validieren:**
>    - Prüfe mit `command -v`, welches Terminal installiert ist.
>    - Bei Tiling Window Managern (Sway, Hyprland, i3) sicherstellen, dass `notify-send --action` von einem aktiven Daemon (`mako`, `dunst`) unterstützt wird.
> 
> 4. **Keine absoluten Benutzerpfade in Systemd:**
>    - In Systemd User Units immer `%h` verwenden, niemals `/home/<user>` fest hineinschreiben.
> 
> 5. **Aktive Verifikation & Testlauf (Zwingend durchführen!):**
>    - Nach jeder Dateiänderung immer `./install.sh install` ausführen.
>    - Führe danach einen echten Testlauf aus und prüfe die Logs:
>      ```bash
>      ~/.local/bin/check-updates.sh
>      systemctl --user status check-updates.timer
>      ```
>      Überzeuge dich davon, dass der Prozess mit Exit-Code 0 beendet wird und keine Fehler im Journal stehen.

