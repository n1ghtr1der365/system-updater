# Distribution & Setup Adaptation Guide

`system-updater` auto-detects the installed package manager (`dnf5`, `dnf`, `apt-get`, `pacman`, `zypper`), Flatpak, Snap, and terminal emulator out of the box. This guide covers distro-specific nuances and optional customizations.

---

## 1. Distribution Notes

### Fedora / RHEL (`dnf5` / `dnf`)
- Works out of the box with zero extra configuration.
- Background checks use `dnf check-upgrade -q --refresh`.
- Reboot detection uses `dnf5 --disablerepo='*' needs-restarting -r` (local-only, no network delay).
- Major release notifications query the official [Fedora Bodhi API](https://bodhi.fedoraproject.org) at most once every 7 days.

### Ubuntu / Debian / Linux Mint (`apt-get`)
- `update-system` runs `sudo apt-get update && sudo apt-get upgrade -y`.
- `check-updates.sh` simulates upgrades without root via `apt-get -s upgrade`, which relies on the local APT cache (normally refreshed periodically by `apt-daily.timer` / `unattended-upgrades`).
- Reboot detection checks `/run/reboot-required` and falls back to `needrestart` if installed.
- For major release upgrades, use Ubuntu's built-in `do-release-upgrade`.

### Arch Linux / Manjaro (`pacman`)
- `update-system` runs `sudo pacman -Syu --noconfirm`.
- Background checks require `checkupdates` from `pacman-contrib`:
  ```bash
  sudo pacman -S pacman-contrib
  ```
- Reboot detection checks whether the running kernel's module directory (`/usr/lib/modules/$(uname -r)`) was replaced during the upgrade.
- Major release checks are skipped automatically on non-Fedora systems.

### openSUSE (`zypper`)
- `update-system` runs `sudo zypper refresh && sudo zypper update -y`.
- Background checks use `zypper -q list-updates`.
- Reboot detection uses `zypper needs-rebooting`.

---

## 2. Customizing the Timer Schedule

By default, `systemd/check-updates.timer` runs daily at **18:00** with up to **5 minutes** of random jitter and `Persistent=true` catch-up after sleep/power-off.

To change the schedule, edit `~/.config/systemd/user/check-updates.timer` (or `systemd/check-updates.timer` before running `./install.sh`) and reload:
```bash
systemctl --user daemon-reload
systemctl --user restart check-updates.timer
```

---

## 3. Supported Terminal Emulators

When clicking **Update now** on a desktop notification, `check-updates.sh` launches the first available terminal from:
`ptyxis`, `gnome-terminal`, `ghostty`, `konsole`, `xfce4-terminal`, `xterm`.

To use a different terminal (such as `alacritty`, `kitty`, or `wezterm`), add a branch in `launch_terminal()` inside `bin/check-updates.sh`.
