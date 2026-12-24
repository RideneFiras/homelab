# 1. Installer USB and the Debian install

## Which OS

The laptop has 4 GB of RAM and a 2013 dual-core CPU, so no desktop. Options:

| | Idle RAM | Notes |
|---|---|---|
| **Debian 13 netinst** ✅ | ~150 MB | Minimal, stable, huge docs. Chosen. |
| Ubuntu Server 24.04 | ~300 MB | Fine too, a bit heavier, snaps. |
| Pop!_OS / any desktop distro | 1 GB+ | Wastes a quarter of the RAM on a screen nobody looks at. |

The netinst image is ~760 MB and downloads the rest during installation,
so the installed system is always up to date.

## Writing the USB from Windows (no Rufus)

1. Download `debian-13.x.x-amd64-netinst.iso` and the `SHA256SUMS` file from
   `cdimage.debian.org/debian-cd/current/amd64/iso-cd/`.
2. Check the hash matches (`sha256sum` in Git Bash, or `Get-FileHash` in PowerShell).
3. Run [`scripts/write-usb.ps1`](../scripts/write-usb.ps1) from an **elevated** PowerShell.

Raw-writing a disk is the kind of operation where one wrong number wipes your
main drive, so the script only proceeds if **exactly one** disk matches the USB
bus, the expected model name, a size range, *and* is not the boot/system disk.
Then it writes in whole 512-byte sectors and verifies the first 64 MB.

## Booting the installer

- **F12** (or Fn+F12, or the tiny *Novo* button) opens the boot menu.
- The menu showed `ATA HDD`, `USB HDD`, `Network boot` and `EFI USB Device`.
  **`EFI USB Device`** = the stick in UEFI mode. Pick that one.

## Installer answers

| Screen | Answer |
|---|---|
| Install type | **Install** (text). Lighter than "Graphical install". |
| Network interface | Realtek Ethernet if a cable is plugged in, otherwise the Intel wireless |
| Hostname / domain | `homelab` / *(empty)* |
| Root password | *(empty)*: the first user gets `sudo` instead |
| "Force UEFI installation?" | **Yes**. The warning is about the old Android TV install, which was being erased anyway. |
| Partitioning | Guided, use entire disk, all files in one partition |
| Mirror country | No Debian mirror in Tunisia, so **France → deb.debian.org** |
| Software selection | Untick *Debian desktop environment* and *GNOME*. Tick *SSH server* and *standard system utilities*. |

### Mistakes I made (so you don't)

- **Pressing Enter instead of Space** on the software-selection screen.
  Enter means "Continue", so the install went ahead without the SSH server.
  No harm: `sudo apt install openssh-server` after the first boot fixes it.
- **Leaving the USB plugged in** after "Installation complete". The laptop rebooted
  straight back into the installer menu (in *BIOS mode* this time). Unplug first.
- **"No bootable device" → network boot (PXE)**: the system was installed in UEFI
  mode, but this 2014 firmware tried legacy BIOS boot first, found nothing, and
  fell back to booting from the network. Picking the UEFI entry in the F12 menu
  (and putting UEFI first in the BIOS *Boot* tab) fixed it.
- A typo: `opessh-server`. Debian answers *Unable to locate package*. Read it twice.
