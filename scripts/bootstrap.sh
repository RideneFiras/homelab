#!/bin/sh
# First-contact script, run ONCE on the freshly installed server (as root, via sudo).
# It installs the SSH server, authorizes one public key, and gives the user
# temporary passwordless sudo so the rest of the setup can run remotely.
#
# Serve this file from your PC on the LAN (e.g. `python -m http.server 8765`),
# after filling in USER_NAME and PUBKEY, then on the server type:
#     wget -qO- <PC-IP>:8765/bootstrap.sh | sudo sh
#
# Remove /etc/sudoers.d/90-setup when setup is finished.
set -e
USER_NAME="youruser"
PUBKEY="ssh-ed25519 AAAA...replace-with-your-public-key... you@pc"

apt-get install -y openssh-server curl >/dev/null
install -d -m 700 -o "$USER_NAME" -g "$USER_NAME" "/home/$USER_NAME/.ssh"
grep -qF "$PUBKEY" "/home/$USER_NAME/.ssh/authorized_keys" 2>/dev/null || echo "$PUBKEY" >> "/home/$USER_NAME/.ssh/authorized_keys"
chown "$USER_NAME:$USER_NAME" "/home/$USER_NAME/.ssh/authorized_keys"
chmod 600 "/home/$USER_NAME/.ssh/authorized_keys"
echo "$USER_NAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/90-setup
chmod 440 /etc/sudoers.d/90-setup
systemctl enable --now ssh
echo; echo ">>> ALL DONE <<<"
