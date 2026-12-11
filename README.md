# system-updater

[![License: MIT](https://img.shields.io/badge/license-MIT-2563eb?style=flat-square)](LICENSE)
[![Platform: Linux](https://img.shields.io/badge/platform-Linux-059669?style=flat-square)](#compatibility-matrix)

A lightweight, modular, dual-boot-safe Linux update toolkit for **Fedora, Ubuntu/Debian, Arch Linux, and openSUSE** — combining a clean one-command terminal updater (`update-system`), a `systemd` user timer with interactive desktop notifications, Flatpak & Snap support, and smart reboot detection.

```text
==========================================
  Starting System & Application Update
==========================================

╭── [ DNF5: Upgrading system packages ]
│  Updating and loading repositories...
│  Nothing to do.
╰── Done

╭── [ Flatpak: Updating applications ]
│  Looking for updates...
│  1. [✓] org.mozilla.firefox   stable   u   flathub
╰── Done

╭── [ System Status: Reboot Check ]
│  Checking whether updated kernel or core services require a reboot...
│  All services are running up to date.
╰── Done

==========================================
  ✔ Complete! System is up to date.
==========================================
```

---

## Highlights

- **One-Command Unified Updater (`update-system`):** Auto-detects `dnf5`, `dnf`, `apt-get`, `pacman`, or `zypper`, then updates **Flatpak** and **Snap** in a single structured terminal view.
- **Zero-Wait Smart Reboot Check:** Skips slow process/service scans when no packages were actually upgraded; otherwise uses your distro's native reboot detector.
- **Unobtrusive Background Checks (`systemd` User Timer):** Runs daily in user space with standby/Wi-Fi grace period, jitter (`RandomizedDelaySec=5min`), and missed-run catch-up (`Persistent=true`).
- **Interactive Desktop Notifications:** Sends actionable `notify-send` alerts (*Update now* / *Later*) with a 5-minute timeout. If an update fails or is interrupted, the terminal stays open so errors are never lost.
- **Locale-Safe Parsing:** Forces `LC_ALL=C` when parsing package manager output, avoids `flatpak remote-ls` false positives, and supports `NO_COLOR`.
- **Dual-Boot & BitLocker Friendly:** Includes weekly Fedora major-release checks (Bodhi API) paired with a one-time UEFI `efibootmgr -n` upgrade guide so Windows boot order and BitLocker stay untouched.

---

## Compatibility Matrix

| Distribution | Native Package Manager | Desktop Apps | Reboot Detection | Major Release Check |
| :--- | :--- | :--- | :--- | :--- |
| **Fedora / RHEL** | `dnf5` / `dnf` | Flatpak & Snap | `dnf5 --disablerepo='*' needs-restarting -r` | Bodhi API (weekly) |
| **Ubuntu / Debian / Mint** | `apt-get` / `apt` | Flatpak & Snap | `/run/reboot-required` & `needrestart` | `do-release-upgrade` |
| **Arch Linux / Manjaro** | `pacman` (`checkupdates`) | Flatpak & Snap | `/usr/lib/modules/$(uname -r)` | Rolling release |
| **openSUSE** | `zypper` | Flatpak & Snap | `zypper needs-rebooting` | Distro upgrade |

---

## Quick Start

```bash
git clone https://github.com/n1ghtr1der365/system-updater.git
cd system-updater
./install.sh install
```

### Management Commands

```bash
# Run a full system & app update anytime
update-system

# Check timer schedule and last background service run
./install.sh status

# Disable timer and remove all installed scripts, units, docs, and cache
./uninstall.sh
```

> **Requirements:** `bash`, `systemd` (user session), `libnotify` (`notify-send`). On Arch Linux, install `pacman-contrib` for non-root background checks (`checkupdates`).

---

## Project Structure

```text
system-updater/
├── install.sh                         # Installer, uninstaller, and status CLI
├── uninstall.sh                       # Convenience wrapper for ./install.sh uninstall
├── bin/
│   ├── update-system                  # Interactive one-command terminal updater
│   └── check-updates.sh               # Background checker & desktop notifications
├── systemd/
│   ├── check-updates.service          # User-level oneshot service (%h-relative)
│   └── check-updates.timer            # Daily 18:00 timer with jitter & catch-up
└── docs/
    ├── fedora-dual-boot-upgrade.md    # BitLocker-safe UEFI Fedora upgrade guide
    └── distro-adaptation.md           # Distro notes, timer & terminal customization
```

---

## Dual-Boot & Firmware Notes

- **Dual-Boot Major Upgrades (Windows + BitLocker):** Standard `dnf system-upgrade reboot` can boot back into Windows if Windows Boot Manager is first in UEFI order. Use `sudo efibootmgr -n <FEDORA_BOOT_ID> && sudo dnf system-upgrade reboot` to boot Fedora once without altering your default boot order. See [`docs/fedora-dual-boot-upgrade.md`](docs/fedora-dual-boot-upgrade.md).
- **Hardware Firmware (`fwupd`):** OS and app packages are handled by `update-system`. For UEFI/BIOS and peripheral firmware on Linux, run `fwupdmgr refresh && fwupdmgr get-updates` (and `fwupdmgr update` on AC power).

---

## License

Released under the [MIT License](LICENSE). Copyright © 2026 **n1ghtr1der**.
