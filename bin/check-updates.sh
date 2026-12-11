#!/usr/bin/env bash
# Background update checker & interactive desktop notifications
# Supports Fedora, Debian/Ubuntu, Arch Linux, openSUSE + Flatpak & Snap

set -euo pipefail

# 1. Wait for network connectivity (up to 20s after resume from suspend)
check_reachability() {
    if command -v curl &>/dev/null; then
        curl -fsS --max-time 3 --head https://fedoraproject.org &>/dev/null && return 0
    fi
    ping -c 1 -W 2 1.1.1.1 &>/dev/null
}

is_online() {
    if command -v nm-online &>/dev/null; then
        nm-online -q -t 20 && return 0
        # NetworkManager may not manage the active link; do one quick reachability check
        check_reachability && return 0
        return 1
    fi
    for _ in {1..10}; do
        check_reachability && return 0
        sleep 2
    done
    return 1
}

if ! is_online; then
    exit 0
fi

# 2. Detect native package manager & check for system updates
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
    # DNF exit code 100 means updates are available
    set +e
    DNF_OUTPUT=$(LC_ALL=C "$DNF_BIN" check-upgrade -q --refresh 2>/dev/null)
    EXIT_CODE=$?
    set -e

    if [ "$EXIT_CODE" -eq 100 ]; then
        SYS_AVAILABLE=1
        SYS_COUNT=$(printf '%s\n' "$DNF_OUTPUT" | sed '/^Obsoleting/,$d' | grep -cE '^[a-zA-Z0-9._+-]+\.[a-z0-9_]+' || true)
        if [ "${SYS_COUNT:-0}" -eq 0 ]; then
            SYS_COUNT=1
        fi
    fi
elif [ "$PKG_TYPE" = "DEB" ]; then
    # Note: 'apt-get -s upgrade' simulates upgrades without root privileges by reading
    # the local APT cache (typically refreshed periodically by apt-daily / unattended-upgrades).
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
    ZYPPER_COUNT=$(LC_ALL=C zypper -q list-updates 2>/dev/null | grep -cE 'v \|' || true)
    if [ "${ZYPPER_COUNT:-0}" -gt 0 ]; then
        SYS_AVAILABLE=1
        SYS_COUNT="${ZYPPER_COUNT}"
    fi
fi

# 3. Check for Flatpak updates (locale-independent via LC_ALL=C)
# Avoid 'flatpak remote-ls --updates', which can trigger false positives on metadata-only ref bumps.
FLATPAK_AVAILABLE=0
FLATPAK_COUNT=0
if command -v flatpak &>/dev/null; then
    FLATPAK_OUTPUT=$(echo "n" | LC_ALL=C flatpak update 2>&1 || true)
    if ! printf '%s\n' "$FLATPAK_OUTPUT" | grep -iqE "nothing to (update|do)"; then
        NUM_UPDATES=$(printf '%s\n' "$FLATPAK_OUTPUT" | grep -cE '^[[:space:]]*[0-9]+\.' || true)
        if [ "${NUM_UPDATES:-0}" -gt 0 ]; then
            FLATPAK_AVAILABLE=1
            FLATPAK_COUNT="$NUM_UPDATES"
        fi
    fi
fi

# 4. Check for Snap updates (locale-independent via LC_ALL=C)
SNAP_AVAILABLE=0
SNAP_COUNT=0
if command -v snap &>/dev/null; then
    SNAP_OUTPUT=$(LC_ALL=C snap refresh --list 2>&1 || true)
    if ! printf '%s\n' "$SNAP_OUTPUT" | grep -iqE "(all snaps up to date|^error:)"; then
        # Verify the header row starts with "Name" before counting package rows
        NUM_SNAPS=$(printf '%s\n' "$SNAP_OUTPUT" | awk 'NR==1 { if ($1 != "Name") exit; next } NF>0 { count++ } END { print count+0 }')
        if [ "${NUM_SNAPS:-0}" -gt 0 ]; then
            SNAP_AVAILABLE=1
            SNAP_COUNT="$NUM_SNAPS"
        fi
    fi
fi

# 5. Terminal launcher helper
launch_terminal() {
    local cmd="$1"
    if command -v ptyxis &>/dev/null; then
        ptyxis --title="System Update" -- bash -c "$cmd"
    elif command -v gnome-terminal &>/dev/null; then
        gnome-terminal --title="System Update" -- bash -c "$cmd"
    elif command -v ghostty &>/dev/null; then
        ghostty --title="System Update" -e bash -c "$cmd"
    elif command -v konsole &>/dev/null; then
        konsole --title="System Update" -e bash -c "$cmd"
    elif command -v xfce4-terminal &>/dev/null; then
        xfce4-terminal --title="System Update" -x bash -c "$cmd"
    elif command -v xterm &>/dev/null; then
        xterm -title "System Update" -e bash -c "$cmd"
    fi
}

# 6. Send interactive desktop notification if any updates are available
if [ "$SYS_AVAILABLE" -eq 1 ] || [ "$FLATPAK_AVAILABLE" -eq 1 ] || [ "$SNAP_AVAILABLE" -eq 1 ]; then
    PARTS=()
    if [ "$SYS_AVAILABLE" -eq 1 ]; then
        PARTS+=("${SYS_COUNT} system (${PKG_TYPE})")
    fi
    if [ "$FLATPAK_AVAILABLE" -eq 1 ]; then
        PARTS+=("${FLATPAK_COUNT} Flatpak")
    fi
    if [ "$SNAP_AVAILABLE" -eq 1 ]; then
        PARTS+=("${SNAP_COUNT} Snap")
    fi

    if [ "${#PARTS[@]}" -eq 1 ]; then
        MSG="${PARTS[0]} updates available."
    elif [ "${#PARTS[@]}" -eq 2 ]; then
        MSG="${PARTS[0]} and ${PARTS[1]} updates available."
    else
        MSG="${PARTS[0]}, ${PARTS[1]}, and ${PARTS[2]} updates available."
    fi

    ACTION=$(timeout 300 notify-send \
        --app-name="System Updater" \
        --icon="system-software-update" \
        --urgency="normal" \
        --expire-time=300000 \
        --wait \
        --action="update=Update now" \
        --action="later=Later" \
        "Updates Available" \
        "${MSG}" 2>/dev/null || true)

    if [ "${ACTION:-}" = "update" ]; then
        # Run update-system inside a terminal with failsafe error retention
        EXEC_SCRIPT='
            UPDATE_BIN="${HOME}/.local/bin/update-system"
            if [ ! -x "$UPDATE_BIN" ]; then
                UPDATE_BIN="update-system"
            fi

            if "$UPDATE_BIN"; then
                REBOOT_HINT=0
                if [ -f /var/run/reboot-required ] || [ -f /run/reboot-required ]; then
                    REBOOT_HINT=1
                elif [ -d /usr/lib/modules ] && [ ! -d "/usr/lib/modules/$(uname -r)" ]; then
                    REBOOT_HINT=1
                elif command -v dnf5 &>/dev/null; then
                    LC_ALL=C dnf5 --disablerepo="*" needs-restarting -r &>/dev/null || REBOOT_HINT=1
                elif command -v dnf &>/dev/null; then
                    DNF_NR_OUT=$(LC_ALL=C dnf --disablerepo="*" needs-restarting -r 2>/dev/null) || { [ -n "${DNF_NR_OUT:-}" ] && REBOOT_HINT=1; }
                elif command -v zypper &>/dev/null; then
                    zypper needs-rebooting &>/dev/null || REBOOT_HINT=1
                fi

                if [ "$REBOOT_HINT" -eq 1 ]; then
                    notify-send --app-name="System Updater" --icon="system-reboot" "Update Complete (Reboot Recommended)" "Your system is up to date. Please reboot at your convenience." 2>/dev/null || true
                else
                    notify-send --app-name="System Updater" --icon="software-update-available" "Update Complete" "Your system is now up to date." 2>/dev/null || true
                fi
                echo ""
                echo "Closing window in 5 seconds..."
                sleep 5
            else
                EXIT_CODE=$?
                notify-send --app-name="System Updater" --icon="dialog-error" --urgency=critical "Update Incomplete" "The update was interrupted or encountered an error." 2>/dev/null || true
                echo ""
                echo -e "\e[1;31m==========================================\e[0m"
                echo -e "\e[1;31m  Warning: Update failed or was interrupted (code: ${EXIT_CODE})\e[0m"
                echo -e "\e[1;31m==========================================\e[0m"
                echo ""
                read -r -p "Press Enter to close this window..." _
            fi
        '
        launch_terminal "$EXEC_SCRIPT"
    fi
fi

# 7. Check for new Fedora major releases via Bodhi API (at most once every 7 days)
IS_FEDORA=0
CURRENT_VER=""
if [ -f /etc/os-release ]; then
    CURRENT_ID=$(grep -oP '(?<=^ID=).*' /etc/os-release | tr -d '"' || true)
    if [ "$CURRENT_ID" = "fedora" ]; then
        IS_FEDORA=1
        CURRENT_VER=$(grep -oP '(?<=^VERSION_ID=).*' /etc/os-release | tr -d '"' | grep -oE '^[0-9]+' || true)
    fi
fi

if [ "$IS_FEDORA" -eq 1 ] && [ -n "$CURRENT_VER" ] && command -v python3 &>/dev/null; then
    UPGRADE_NOTIFIED_FILE="${HOME}/.cache/fedora-upgrade-last-notified"
    DAYS_SINCE_NOTIFY=999
    if [ -f "$UPGRADE_NOTIFIED_FILE" ]; then
        DAYS_SINCE_NOTIFY=$(( ($(date +%s) - $(stat -c %Y "$UPGRADE_NOTIFIED_FILE")) / 86400 ))
    fi

    if [ "$DAYS_SINCE_NOTIFY" -ge 7 ]; then
        NEW_RELEASE=$(python3 - "$CURRENT_VER" <<'PYEOF' 2>/dev/null || true
import json
import sys
import urllib.request

try:
    current = int(sys.argv[1])
    req = urllib.request.urlopen("https://bodhi.fedoraproject.org/releases/?state=current", timeout=5)
    data = json.loads(req.read().decode())
    releases = [
        int(r["version"])
        for r in data.get("releases", [])
        if r.get("id_prefix") == "FEDORA" and str(r.get("version", "")).isdigit()
    ]
    max_ver = max(releases) if releases else 0
    if max_ver > current:
        print(max_ver)
except Exception:
    pass
PYEOF
)

        if [ -n "$NEW_RELEASE" ]; then
            mkdir -p "${HOME}/.cache"
            touch "$UPGRADE_NOTIFIED_FILE"
            ACTION_VER=$(timeout 300 notify-send \
                --app-name="System Updater" \
                --icon="software-update-available" \
                --urgency="normal" \
                --expire-time=300000 \
                --wait \
                --action="guide=Open guide" \
                --action="later=Later" \
                "Fedora ${NEW_RELEASE} Available" \
                "A new Fedora release (Fedora ${NEW_RELEASE}) is available. Open the step-by-step upgrade guide." 2>/dev/null || true)

            if [ "${ACTION_VER:-}" = "guide" ]; then
                SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
                DOC_FILE="${HOME}/.local/share/system-updater/docs/fedora-dual-boot-upgrade.md"
                if [ ! -f "$DOC_FILE" ]; then
                    DOC_FILE="${SCRIPT_DIR}/../docs/fedora-dual-boot-upgrade.md"
                fi
                if [ -f "$DOC_FILE" ]; then
                    xdg-open "$DOC_FILE" >/dev/null 2>&1 || gnome-text-editor "$DOC_FILE" >/dev/null 2>&1 || true
                fi
            fi
        fi
    fi
fi
