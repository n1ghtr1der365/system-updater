#!/usr/bin/env bash
# Deinstallations-Skript für den System-Updater
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "${SCRIPT_DIR}/install.sh" uninstall "$@"
