# Fedora Major-Version Upgrade Guide (Dual-Boot Safe)

When dual-booting Fedora Linux alongside Windows (especially with **BitLocker** enabled), Windows Boot Manager is often kept as the default UEFI boot entry. During a normal `dnf system-upgrade reboot`, the machine may reboot straight into Windows instead of Fedora's offline upgrade environment, aborting the upgrade.

Using `efibootmgr -n <BOOT_ID>` sets UEFI `BootNext` for **a single reboot only**: Fedora boots once to complete the upgrade, and your default Windows boot order remains untouched afterward.

> **Single-boot Linux users:** Skip the `efibootmgr` step and run `sudo dnf system-upgrade reboot` directly.

---

## Step-by-Step Upgrade (e.g., Fedora N → N+1)

### 1. Fully update your current Fedora release
```bash
update-system
```
*(If a kernel update was installed, reboot once before starting the major upgrade.)*

---

### 2. Download the next Fedora release
Replace `<TARGET_RELEASE>` with the release number you are upgrading to (for example `43`, `44`, or `45`):
```bash
sudo dnf system-upgrade download --releasever=<TARGET_RELEASE>
```
- Downloads all packages in the background while you continue working.
- Confirm prompts as needed.

---

### 3. Trigger a one-time UEFI boot into Fedora
First, check your current UEFI boot entries (BIOS or Windows updates can occasionally renumber them):
```bash
sudo efibootmgr
```
Example output:
```text
BootCurrent: 0001
BootOrder: 0000,0001
Boot0000* Windows Boot Manager
Boot0001* Fedora
```
Using your Fedora entry's 4-digit ID (e.g. `0001`), set `BootNext` and reboot into the upgrade:
```bash
sudo efibootmgr -n <FEDORA_BOOT_ID> && sudo dnf system-upgrade reboot
```

What happens next:
1. `efibootmgr -n` instructs UEFI to boot Fedora **once** on the next restart.
2. The system reboots directly into Fedora's offline upgrade screen (typically 10–25 minutes).
3. Once complete, the machine restarts normally with your default boot order intact.

---

### 4. Clean up after booting into the new release
```bash
sudo dnf system-upgrade clean
```
