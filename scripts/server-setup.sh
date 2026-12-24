#!/bin/bash
# Turn a fresh Debian 13 laptop into an always-on, locked-down server.
# Run as root:  ssh you@server 'sudo bash -s' < server-setup.sh
set -e
export DEBIAN_FRONTEND=noninteractive
LAN_CIDR="${LAN_CIDR:-192.168.0.0/16}"

# --- SSH: keys only, no root login ---------------------------------------
cat > /etc/ssh/sshd_config.d/10-hardening.conf <<C
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
C
sshd -t && systemctl reload ssh

# --- Never sleep, even with the lid closed -------------------------------
mkdir -p /etc/systemd/logind.conf.d
cat > /etc/systemd/logind.conf.d/10-server.conf <<C
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
IdleAction=ignore
C
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
systemctl restart systemd-logind

# --- Blank the built-in screen after 60 s --------------------------------
sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet consoleblank=60"/' /etc/default/grub
update-grub

# --- Lenovo battery conservation mode (holds charge around 60%) ----------
CM=$(ls /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode 2>/dev/null | head -1 || true)
if [ -n "$CM" ]; then
  echo 1 > "$CM"
  echo "w $CM - - - - 1" > /etc/tmpfiles.d/battery-conservation.conf
fi

# --- Updates and basic tools ---------------------------------------------
apt-get update -qq
apt-get install -y -qq unattended-upgrades apt-listchanges ufw fail2ban htop ca-certificates gnupg lm-sensors
echo 'unattended-upgrades unattended-upgrades/enable_auto_updates boolean true' | debconf-set-selections
dpkg-reconfigure -f noninteractive unattended-upgrades

# --- Firewall: deny everything in, SSH from the LAN only -----------------
ufw --force reset
ufw default deny incoming
ufw default allow outgoing
ufw allow from "$LAN_CIDR" to any port 22 proto tcp
ufw --force enable
ufw status verbose
