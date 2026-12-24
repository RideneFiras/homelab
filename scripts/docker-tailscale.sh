#!/bin/bash
# Install Docker (official repo) and Tailscale on Debian 13 (trixie).
# Run as root:  ssh you@server 'sudo bash -s' < docker-tailscale.sh
set -e
export DEBIAN_FRONTEND=noninteractive
USER_NAME="${USER_NAME:-$SUDO_USER}"
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")

# Docker
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $CODENAME stable" \
  > /etc/apt/sources.list.d/docker.list

# Tailscale
curl -fsSL "https://pkgs.tailscale.com/stable/debian/$CODENAME.noarmor.gpg" -o /usr/share/keyrings/tailscale-archive-keyring.gpg
curl -fsSL "https://pkgs.tailscale.com/stable/debian/$CODENAME.tailscale-keyring.list" -o /etc/apt/sources.list.d/tailscale.list

apt-get update -qq
apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin tailscale
[ -n "$USER_NAME" ] && usermod -aG docker "$USER_NAME"

# Keep container logs small so the disk never fills up
cat > /etc/docker/daemon.json <<C
{ "log-driver": "json-file", "log-opts": { "max-size": "10m", "max-file": "3" } }
C
systemctl restart docker

# Allow everything arriving over the private Tailscale network
ufw allow in on tailscale0

echo "Next: run 'sudo tailscale up --hostname=homelab' and open the login link it prints."
