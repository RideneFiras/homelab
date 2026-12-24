# 2. Getting in over SSH, with one command

A fresh server only trusts someone sitting at its keyboard. The usual routine is
to type several long commands by hand, or to send the password to whoever does the
setup. Neither is great when the "whoever" is an AI agent on another laptop.

What we did instead:

1. On the PC, generate a dedicated key pair:
   ```bash
   ssh-keygen -t ed25519 -N "" -C "pc->homelab" -f ~/.ssh/homelab
   ```
2. Put the public key into [`scripts/bootstrap.sh`](../scripts/bootstrap.sh)
   and serve that folder on the LAN for a few minutes:
   ```bash
   python -m http.server 8765 --bind <PC-IP>
   ```
3. On the server's own keyboard, type **one** line:
   ```bash
   wget -qO- <PC-IP>:8765/bootstrap.sh | sudo sh
   ```
4. Stop the little web server. From now on:
   ```bash
   ssh -i ~/.ssh/homelab youruser@<server-ip>
   ```

The script installs the SSH server, authorizes that one key, and adds temporary
passwordless `sudo` so the remaining setup can run unattended. Delete
`/etc/sudoers.d/90-setup` when you're done.

> ⚠️ Piping a script from the network into `sudo sh` is only OK here because
> it comes from your own PC, on your own LAN, and you've read it first.
> Don't do this with scripts from the internet you haven't read.

## Does SSH only work on the same network?

No. SSH works across the internet. The limit is the home router: the server only has a
private address (`192.168.x.x`), and the router drops unsolicited traffic from
outside. To reach it from anywhere you need port forwarding (not recommended:
bots scan port 22 all day), a VPN like **Tailscale**, or a tunnel.
See [05-remote-access](05-remote-access.md).
