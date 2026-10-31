#!/usr/bin/env bash
# Installation / Setup Skript für den Universal Linux System-Updater
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"
SHARE_DOCS_DIR="${HOME}/.local/share/system-updater/docs"
DOCS_DIR="$(xdg-user-dir DOCUMENTS 2>/dev/null || true)"
if [ -z "$DOCS_DIR" ] || [ "$DOCS_DIR" = "$HOME" ]; then
    if [ -d "${HOME}/Dokumente" ]; then
        DOCS_DIR="${HOME}/Dokumente"
    else
        DOCS_DIR="${HOME}/Documents"
    fi
fi

usage() {
    echo "Verwendung: $0 [install|uninstall|status]"
    echo "  install    - Installiert Skripte & Systemd-Timer und aktiviert ihn"
    echo "  uninstall  - Deaktiviert Timer und entfernt Symlinks/Dateien"
    echo "  status     - Zeigt aktuellen Timer- und Service-Status an"
    exit 1
}

do_install() {
    echo "==> Erstelle Zielverzeichnisse falls nötig..."
    mkdir -p "${BIN_DIR}" "${SYSTEMD_USER_DIR}" "${SHARE_DOCS_DIR}"

    echo "==> Installiere Skripte nach ${BIN_DIR}..."
    command install -m 755 "${SCRIPT_DIR}/bin/check-updates.sh" "${BIN_DIR}/check-updates.sh"
    command install -m 755 "${SCRIPT_DIR}/bin/update-system" "${BIN_DIR}/update-system"

    # Falls fish vorhanden ist, ~/.local/bin zum PATH hinzufügen
    if command -v fish >/dev/null 2>&1; then
        fish -c "fish_add_path -U '${BIN_DIR}'" 2>/dev/null || true
    fi

    echo "==> Installiere Dokumentation nach ${SHARE_DOCS_DIR}..."
    command install -m 644 "${SCRIPT_DIR}/docs/"*.md "${SHARE_DOCS_DIR}/"

    echo "==> Installiere Systemd User Units..."
    command install -m 644 "${SCRIPT_DIR}/systemd/check-updates.service" "${SYSTEMD_USER_DIR}/check-updates.service"
    command install -m 644 "${SCRIPT_DIR}/systemd/check-updates.timer" "${SYSTEMD_USER_DIR}/check-updates.timer"

    echo "==> Lade Systemd neu und aktiviere Timer..."
    systemctl --user daemon-reload
    systemctl --user enable --now check-updates.timer

    echo ""
    echo "==> Erfolgreich installiert und aktiviert!"
    echo "    Timer-Status:"
    systemctl --user list-timers check-updates.timer
}

do_uninstall() {
    echo "==> Deaktiviere Systemd-Timer..."
    systemctl --user disable --now check-updates.timer 2>/dev/null || true
    systemctl --user stop check-updates.service 2>/dev/null || true

    echo "==> Entferne Systemd-Dateien..."
    rm -f "${SYSTEMD_USER_DIR}/check-updates.service" "${SYSTEMD_USER_DIR}/check-updates.timer"
    systemctl --user daemon-reload

    echo "==> Entferne Skripte aus ~/.local/bin..."
    rm -f "${BIN_DIR}/check-updates.sh" "${BIN_DIR}/update-system"

    echo "==> Entferne installierte Dokumentation..."
    rm -rf "${HOME}/.local/share/system-updater"
    rm -f "${DOCS_DIR}/Fedora_Versions_Upgrade_Anleitung.md" "${DOCS_DIR}/ANPASSUNG_ANDERES_LINUX_SYSTEM.md"

    echo "==> Entferne Cache-Dateien..."
    rm -f "${HOME}/.cache/fedora-upgrade-last-notified"

    echo "==> Deinstallation abgeschlossen."
}

show_status() {
    echo "=== Timer-Status ==="
    systemctl --user list-timers check-updates.timer || true
    echo ""
    echo "=== Letzter Service-Lauf ==="
    systemctl --user status check-updates.service --no-pager || true
}

ACTION="${1:-install}"

case "$ACTION" in
    install)
        do_install
        ;;
    uninstall)
        do_uninstall
        ;;
    status)
        show_status
        ;;
    *)
        usage
        ;;
esac
