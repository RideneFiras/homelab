# Build log: 24 December 2026

All of this happened in one afternoon and evening, me at the old laptop with a
phone camera, Claude Code on another laptop doing the rest.

| Step | What happened |
|---|---|
| Plan | Considered a VPS, then decided the old IdeaPad was the fun option. Picked Debian 13 netinst over Ubuntu Server and Pop!_OS for RAM. |
| USB | The 32 GB stick previously used for a Pop!_OS install. Claude checked it was the only removable disk, downloaded Debian 13.8 netinst, verified SHA-256 against Debian's list, wrote it raw from an elevated PowerShell, verified the first 64 MB. ~4 minutes. |
| Boot | F12 menu → `EFI USB Device`. |
| Installer | Sent photos of each tricky screen. "Force UEFI?" → Yes. Mirror: no Tunisia, so France / deb.debian.org. |
| Oops #1 | On *Software selection* I unticked the desktop correctly, then pressed **Enter** on "SSH server" instead of Space, which continued without SSH. |
| Oops #2 | Left the USB in, and the laptop rebooted into the installer again. |
| Oops #3 | USB out, and the laptop tried **network boot** (PXE). UEFI install vs. BIOS-first firmware. Fixed from the boot menu / BIOS boot order. |
| First login | `homelab login:` 🎉 Typed `opessh-server` (typo) → "Unable to locate package". |
| Bootstrap | Instead of three long commands: one `wget … \| sudo sh` line that pulled a script from the PC on the LAN. No password ever left the server. |
| Specs | Claude logged in over SSH: i3-4010U, 3.7 GB RAM, 500 GB SSHD, BIOS dated 2014. |
| Hardening | SSH keys-only, ufw, fail2ban, auto updates, lid/sleep disabled, screen blank, battery conservation mode. ~2 minutes, fully remote. |
| Docker + n8n | Docker 29 from the official repo, n8n via Compose on 127.0.0.1:5678. HTTP 200 on the first try. ~1 GB RAM total. |
| Tailscale | Installed; waiting for the one-time login. |
| Domain | Found that `firasridene.tech` is still on the registrar's DNS (pointing at GitHub Pages), so Cloudflare Tunnel needs a nameserver move first. |
| Repo | This. Written by Claude, scrubbed of keys, addresses and serials before publishing. |
