#!/usr/bin/env bash
# Installation and management script for system-updater
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
SYSTEMD_USER_DIR="${HOME}/.config/systemd/user"
SHARE_DOCS_DIR="${HOME}/.local/share/system-updater/docs"

usage() {
    echo "Usage: $0 [install|uninstall|status]"
    echo "  install    - Install scripts, docs, and enable the systemd user timer"
    echo "  uninstall  - Disable timer and remove installed scripts, units, and cache"
    echo "  status     - Show current timer and service status"
    exit 1
}

do_install() {
    echo "==> Creating target directories..."
    mkdir -p "${BIN_DIR}" "${SYSTEMD_USER_DIR}" "${SHARE_DOCS_DIR}"

    echo "==> Installing scripts to ${BIN_DIR}..."
    command install -m 755 "${SCRIPT_DIR}/bin/check-updates.sh" "${BIN_DIR}/check-updates.sh"
    command install -m 755 "${SCRIPT_DIR}/bin/update-system" "${BIN_DIR}/update-system"

    # Add ~/.local/bin to fish PATH if fish is installed
    if command -v fish >/dev/null 2>&1; then
        fish -c "fish_add_path -U '${BIN_DIR}'" 2>/dev/null || true
    fi

    echo "==> Installing documentation to ${SHARE_DOCS_DIR}..."
    command install -m 644 "${SCRIPT_DIR}/docs/"*.md "${SHARE_DOCS_DIR}/"

    echo "==> Installing systemd user units..."
    command install -m 644 "${SCRIPT_DIR}/systemd/check-updates.service" "${SYSTEMD_USER_DIR}/check-updates.service"
    command install -m 644 "${SCRIPT_DIR}/systemd/check-updates.timer" "${SYSTEMD_USER_DIR}/check-updates.timer"

    echo "==> Reloading systemd and enabling timer..."
    systemctl --user daemon-reload
    systemctl --user enable --now check-updates.timer

    echo ""
    echo "==> Installation complete!"
    if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
        echo "    Note: '${BIN_DIR}' is not in your PATH. Add 'export PATH=\"\$HOME/.local/bin:\$PATH\"' to your shell profile."
    fi
    echo "    Timer status:"
    systemctl --user list-timers check-updates.timer
}

do_uninstall() {
    echo "==> Disabling systemd timer..."
    systemctl --user disable --now check-updates.timer 2>/dev/null || true
    systemctl --user stop check-updates.service 2>/dev/null || true

    echo "==> Removing systemd units..."
    rm -f "${SYSTEMD_USER_DIR}/check-updates.service" "${SYSTEMD_USER_DIR}/check-updates.timer"
    systemctl --user daemon-reload

    echo "==> Removing scripts from ${BIN_DIR}..."
    rm -f "${BIN_DIR}/check-updates.sh" "${BIN_DIR}/update-system"

    echo "==> Removing installed documentation..."
    rm -rf "${HOME}/.local/share/system-updater"

    echo "==> Removing cache files..."
    rm -f "${HOME}/.cache/fedora-upgrade-last-notified"

    echo "==> Uninstall complete."
}

show_status() {
    echo "=== Timer Status ==="
    systemctl --user list-timers check-updates.timer || true
    echo ""
    echo "=== Last Service Run ==="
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
