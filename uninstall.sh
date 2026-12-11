#!/usr/bin/env bash
# Uninstall wrapper for system-updater
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "${SCRIPT_DIR}/install.sh" uninstall "$@"
