# 3. Making a laptop behave like a server

Everything here is in [`scripts/server-setup.sh`](../scripts/server-setup.sh).

## Things a laptop does that a server must not

| Laptop habit | Fix |
|---|---|
| Sleeps when the lid closes | `HandleLidSwitch*=ignore` in a `logind.conf.d` drop-in |
| Suspends when idle | Mask `sleep/suspend/hibernate/hybrid-sleep.target` |
| Screen stays on forever on the login prompt | `consoleblank=60` kernel parameter (screen off after 60 s) |
| Battery sits at 100% plugged in 24/7 → swells and dies | Lenovo **conservation mode** (`ideapad_acpi`), which holds it around 60% |

The battery is a nice bonus over a VPS: it acts as a small built-in UPS
for short power cuts.

## Security baseline

- **SSH**: keys only, no passwords, no root login.
- **ufw**: deny all incoming; allow SSH only from the LAN and the Tailscale interface.
- **fail2ban**: bans IPs that keep failing to log in.
- **unattended-upgrades**: security updates install by themselves.
- **Services bind to `127.0.0.1`**: nothing is reachable directly on the network,
  only through Tailscale or a tunnel.

> Note: Docker publishes ports by writing its own iptables rules, which bypass ufw.
> That is why the n8n port is bound to `127.0.0.1` in `compose.yml` and not `0.0.0.0`.

## Result

```
Lenovo Ideapad Flex 14 · Intel Core i3-4010U · 3.7 GiB RAM · 465.8 GB SSHD · UEFI
Debian GNU/Linux 13 (trixie) · kernel 6.12
RAM used with n8n running: ~1.0 GiB
```
