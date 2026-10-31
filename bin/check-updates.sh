#!/usr/bin/env bash
# Update-Prüfung & Interaktive Benachrichtigung (Sprachunabhängig: DE/EN)
# Unterstützt Fedora, Debian/Ubuntu, Arch Linux, openSUSE + Flatpak & Snap

set -euo pipefail

# 1. Netzwerkverbindung prüfen (nach Deep Sleep bis zu 20s auf WLAN warten)
ONLINE=0
for _ in {1..10}; do
    if ping -c 1 -W 2 1.1.1.1 &>/dev/null; then
        ONLINE=1
        break
    fi
    sleep 2
done

if [ "$ONLINE" -eq 0 ]; then
    exit 0
fi

# 2. Paketmanager ermitteln (DNF5, DNF, APT, Pacman, Zypper)
DNF_BIN=""
PKG_TYPE="System"
SYS_AVAILABLE=0
SYS_COUNT=0

if command -v dnf5 &>/dev/null; then
    DNF_BIN="dnf5"
    PKG_TYPE="RPM"
elif command -v dnf &>/dev/null; then
    DNF_BIN="dnf"
    PKG_TYPE="RPM"
elif command -v apt-get &>/dev/null; then
    PKG_TYPE="DEB"
elif command -v pacman &>/dev/null; then
    PKG_TYPE="Arch"
elif command -v zypper &>/dev/null; then
    PKG_TYPE="RPM"
fi

if [ -n "$DNF_BIN" ]; then
    # DNF Exit-Code 100 bedeutet: Updates vorhanden (in einem einzigen Durchlauf prüfen & zählen)
    set +e
    DNF_OUTPUT=$(LC_ALL=C "$DNF_BIN" check-upgrade -q --refresh 2>/dev/null)
    EXIT_CODE=$?
    set -e

    if [ "$EXIT_CODE" -eq 100 ]; then
        SYS_AVAILABLE=1
        SYS_COUNT=$(echo "$DNF_OUTPUT" | sed '/^Obsoleting/,$d' | grep -E '^[a-zA-Z0-9._+-]+\.[a-z0-9_]+' | wc -l || true)
        if [ "${SYS_COUNT:-0}" -eq 0 ]; then
            SYS_COUNT=1
        fi
    fi
elif [ "$PKG_TYPE" = "DEB" ]; then
    # HINWEIS zu Debian/Ubuntu (APT):
    # 'apt-get -s upgrade' simuliert ein Upgrade sprachunabhängig ohne Root-Rechte,
    # liest jedoch nur den lokalen Cache. Es findet neue Updates nur dann, wenn
    # Paketlisten zuvor (z.B. durch unattended-upgrades oder apt-daily) aktualisiert wurden,
    # da 'apt update' zwingend Root-Rechte verlangt.
    APT_UPGRADABLE=$(LC_ALL=C apt-get -s upgrade 2>/dev/null | grep -oP '^\d+(?= upgraded)' || echo 0)
    if [ "${APT_UPGRADABLE:-0}" -gt 0 ]; then
        SYS_AVAILABLE=1
        SYS_COUNT="${APT_UPGRADABLE}"
    fi
elif [ "$PKG_TYPE" = "Arch" ] && command -v checkupdates &>/dev/null; then
    ARCH_COUNT=$(checkupdates 2>/dev/null | wc -l || true)
    if [ "${ARCH_COUNT:-0}" -gt 0 ]; then
        SYS_AVAILABLE=1
        SYS_COUNT="${ARCH_COUNT}"
    fi
elif [ "$PKG_TYPE" = "RPM" ] && command -v zypper &>/dev/null; then
    ZYPPER_COUNT=$(zypper -q list-updates 2>/dev/null | grep -E 'v \|' | wc -l || true)
    if [ "${ZYPPER_COUNT:-0}" -gt 0 ]; then
        SYS_AVAILABLE=1
        SYS_COUNT="${ZYPPER_COUNT}"
    fi
fi

# 3. Prüfen auf Flatpak Updates (sprachneutral via LC_ALL=C)
# HINWEIS: Niemals 'flatpak remote-ls --updates' verwenden!
# Auf Fedora/Flathub führt remote-ls zu False Positives (Metadaten-Ref-Bumps trotz identischer App-Version).
# 'echo n | LC_ALL=C flatpak update' prüft die echten Commit-Hashes und ist immun gegen Fehlalarme.
FLATPAK_AVAILABLE=0
FLATPAK_COUNT=0
if command -v flatpak &>/dev/null; then
    FLATPAK_OUTPUT=$(echo "n" | LC_ALL=C flatpak update 2>&1 || true)
    if ! echo "$FLATPAK_OUTPUT" | grep -iqE "nothing to (update|do)"; then
        # Nur als Update werten, wenn tatsächlich nummerierte Paket-Zeilen existieren (verhindert Fehlalarme bei Fehlern/Locks)
        NUM_UPDATES=$(echo "$FLATPAK_OUTPUT" | grep -E '^[[:space:]]*[0-9]+\.' | wc -l || true)
        if [ "${NUM_UPDATES:-0}" -gt 0 ]; then
            FLATPAK_AVAILABLE=1
            FLATPAK_COUNT="$NUM_UPDATES"
        fi
    fi
fi

# 4. Terminal-Launcher Helper (unterstützt Ptyxis, GNOME Terminal, Ghostty, Konsole, etc.)
launch_terminal() {
    local cmd="$1"
    if command -v ptyxis &>/dev/null; then
        ptyxis --title="System-Aktualisierung" -- bash -c "$cmd"
    elif command -v gnome-terminal &>/dev/null; then
        gnome-terminal --title="System-Aktualisierung" -- bash -c "$cmd"
    elif command -v ghostty &>/dev/null; then
        ghostty --title="System-Aktualisierung" -e bash -c "$cmd"
    elif command -v konsole &>/dev/null; then
        konsole --title="System-Aktualisierung" -e bash -c "$cmd"
    elif command -v xfce4-terminal &>/dev/null; then
        xfce4-terminal --title="System-Aktualisierung" -x bash -c "$cmd"
    elif command -v xterm &>/dev/null; then
        xterm -title "System-Aktualisierung" -e bash -c "$cmd"
    fi
}

# 5. Wenn reguläre Updates verfügbar sind: Interaktive Benachrichtigung
if [ "$SYS_AVAILABLE" -eq 1 ] || [ "$FLATPAK_AVAILABLE" -eq 1 ]; then
    if [ "$SYS_AVAILABLE" -eq 1 ] && [ "$FLATPAK_AVAILABLE" -eq 1 ]; then
        MSG="Es sind ${SYS_COUNT} System- (${PKG_TYPE}) und ${FLATPAK_COUNT} App-Aktualisierungen (Flatpak) verfügbar."
    elif [ "$SYS_AVAILABLE" -eq 1 ]; then
        MSG="Es sind ${SYS_COUNT} System-Aktualisierungen (${PKG_TYPE}) verfügbar."
    else
        MSG="Es sind ${FLATPAK_COUNT} Aktualisierungen für deine installierten Apps (Flatpak) verfügbar."
    fi

    ACTION=$(timeout 300 notify-send \
        --app-name="System-Aktualisierung" \
        --icon="system-software-update" \
        --urgency="normal" \
        --expire-time=300000 \
        --wait \
        --action="update=Jetzt aktualisieren" \
        --action="later=Später" \
        "Aktualisierungen verfügbar" \
        "${MSG}" 2>/dev/null || true)

    if [ "${ACTION:-}" = "update" ]; then
        # Führe update-system in einem geschützten Terminal aus
        EXEC_SCRIPT="
            UPDATE_BIN=\"\${HOME}/.local/bin/update-system\"
            if [ ! -x \"\$UPDATE_BIN\" ]; then
                UPDATE_BIN=\"update-system\"
            fi

            if \"\$UPDATE_BIN\"; then
                REBOOT_HINT=0
                if command -v dnf5 &>/dev/null; then
                    DNF_NR_OUT=\$(LC_ALL=C dnf5 --disablerepo='*' needs-restarting -r 2>/dev/null) || REBOOT_HINT=1
                elif command -v dnf &>/dev/null; then
                    DNF_NR_OUT=\$(LC_ALL=C dnf --disablerepo='*' needs-restarting -r 2>/dev/null) || { [ -n \"\${DNF_NR_OUT:-}\" ] && REBOOT_HINT=1; }
                elif [ -f /var/run/reboot-required ] || [ -f /run/reboot-required ]; then
                    REBOOT_HINT=1
                fi

                if [ \"\$REBOOT_HINT\" -eq 1 ]; then
                    notify-send --app-name='System-Aktualisierung' --icon='system-reboot' 'Aktualisierung abgeschlossen (Neustart empfohlen)' 'Dein System ist auf dem neuesten Stand. Bitte starte den Rechner bei Gelegenheit neu.' 2>/dev/null || true
                else
                    notify-send --app-name='System-Aktualisierung' --icon='software-update-available' 'Aktualisierung abgeschlossen' 'Dein System ist jetzt auf dem neuesten Stand.' 2>/dev/null || true
                fi
                echo ''
                echo 'Fenster schließt automatisch in 5 Sekunden...'
                sleep 5
            else
                EXIT_CODE=\$?
                notify-send --app-name='System-Aktualisierung' --icon='dialog-error' --urgency=critical 'Aktualisierung nicht abgeschlossen' 'Das Update wurde abgebrochen oder es trat ein Fehler auf.' 2>/dev/null || true
                echo ''
                echo -e '\e[1;31m==========================================\e[0m'
                echo -e '\e[1;31m  Achtung: Update fehlgeschlagen oder abgebrochen! (Code: '\$EXIT_CODE')\e[0m'
                echo -e '\e[1;31m==========================================\e[0m'
                echo ''
                read -r -p 'Drücke Enter, um dieses Fenster zu schließen...' _
            fi
        "
        launch_terminal "$EXEC_SCRIPT"
    fi
fi

# 6. Prüfen auf neue Fedora-Hauptversion (z. B. Fedora 45) - maximal 1x alle 7 Tage
IS_FEDORA=0
CURRENT_VER=""
if [ -f /etc/os-release ]; then
    CURRENT_ID=$(grep -oP '(?<=^ID=).*' /etc/os-release | tr -d '"' || true)
    if [ "$CURRENT_ID" = "fedora" ]; then
        IS_FEDORA=1
        CURRENT_VER=$(grep -oP '(?<=^VERSION_ID=).*' /etc/os-release | tr -d '"' | grep -oE '^[0-9]+' || echo 44)
    fi
fi

if [ "$IS_FEDORA" -eq 1 ]; then
    UPGRADE_NOTIFIED_FILE="${HOME}/.cache/fedora-upgrade-last-notified"
    DAYS_SINCE_NOTIFY=999
    if [ -f "$UPGRADE_NOTIFIED_FILE" ]; then
        DAYS_SINCE_NOTIFY=$(( ($(date +%s) - $(stat -c %Y "$UPGRADE_NOTIFIED_FILE")) / 86400 ))
    fi

    if [ "$DAYS_SINCE_NOTIFY" -ge 7 ]; then
        NEW_RELEASE=$(python3 -c "
import urllib.request, json
try:
    req = urllib.request.urlopen('https://bodhi.fedoraproject.org/releases/?state=current', timeout=3)
    data = json.loads(req.read().decode())
    releases = [int(r['version']) for r in data.get('releases', []) if r.get('id_prefix') == 'FEDORA' and r.get('version', '').isdigit()]
    max_ver = max(releases) if releases else 0
    if max_ver > int('${CURRENT_VER}'):
        print(max_ver)
except Exception:
    pass
" 2>/dev/null || true)

        if [ -n "$NEW_RELEASE" ]; then
            mkdir -p "${HOME}/.cache"
            touch "$UPGRADE_NOTIFIED_FILE"
            ACTION_VER=$(timeout 300 notify-send \
                --app-name="System-Aktualisierung" \
                --icon="software-update-available" \
                --urgency="normal" \
                --expire-time=300000 \
                --wait \
                --action="guide=Anleitung öffnen" \
                --action="later=Später" \
                "Neues Fedora ${NEW_RELEASE} verfügbar!" \
                "Eine neue Version (Fedora ${NEW_RELEASE}) ist da. Klicke hier für die Schritt-für-Schritt-Anleitung für deinen Dual-Boot." 2>/dev/null || true)

            if [ "${ACTION_VER:-}" = "guide" ]; then
                DOCS_DIR="$(xdg-user-dir DOCUMENTS 2>/dev/null || true)"
                if [ -z "$DOCS_DIR" ] || [ "$DOCS_DIR" = "$HOME" ]; then
                    if [ -d "${HOME}/Dokumente" ]; then
                        DOCS_DIR="${HOME}/Dokumente"
                    else
                        DOCS_DIR="${HOME}/Documents"
                    fi
                fi
                DOC_FILE="${HOME}/.local/share/system-updater/docs/Fedora_Versions_Upgrade_Anleitung.md"
                if [ ! -f "$DOC_FILE" ]; then
                    DOC_FILE="${DOCS_DIR}/Fedora_Versions_Upgrade_Anleitung.md"
                fi
                if [ ! -f "$DOC_FILE" ]; then
                    DOC_FILE="${DOCS_DIR}/Programmier-Projekte/system-updater/docs/Fedora_Versions_Upgrade_Anleitung.md"
                fi
                if [ ! -f "$DOC_FILE" ]; then
                    DOC_FILE="${DOCS_DIR}/Projekte/system-updater/docs/Fedora_Versions_Upgrade_Anleitung.md"
                fi
                if [ -f "$DOC_FILE" ]; then
                    xdg-open "$DOC_FILE" >/dev/null 2>&1 || gnome-text-editor "$DOC_FILE" >/dev/null 2>&1 || true
                fi
            fi
        fi
    fi
fi
