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

## Lessons from the first night

**Closing the lid killed the Ethernet.** The lid switch was ignored and sleep was
masked, so the laptop stayed on. But the log showed:

```
19:40:01 systemd-logind: Lid closed.
19:40:03 r8169 enp1s0: Link is Down
19:54:30 systemd-logind: Lid opened.      (link never came back)
```

The Realtek r8169 chip dropped the link and never recovered. Two fixes:

- `pcie_aspm=off` on the kernel command line: no PCIe power saving for the NIC.
- A **network watchdog** (systemd timer, every minute): if the router doesn't
  answer pings, bounce `enp1s0` and restart networking.
  See [`scripts/net-watchdog.sh`](../scripts/net-watchdog.sh).

**After a reboot it tried to boot from the network.** The 2014 firmware didn't keep
the Debian UEFI entry first. Fixed with `grub-install --force-extra-removable`
(a copy at `EFI/BOOT/BOOTX64.EFI`, the path firmware falls back to) and
`efibootmgr -o` to put `debian` first.

**The tunnel started before the network.** At boot, `cloudflared` ran before DHCP
finished, failed its DNS check and hung. A systemd drop-in now waits for DNS and
retries forever:

```ini
[Service]
TimeoutStartSec=180
ExecStartPre=/bin/sh -c 'for i in $(seq 1 60); do getent hosts api.cloudflare.com >/dev/null && exit 0; sleep 2; done; exit 0'
Restart=always
RestartSec=10
```

Result: a full reboot → n8n reachable on its public URL again in about 3 minutes, untouched.

## When nobody is home: what recovers by itself

| Failure | What handles it |
|---|---|
| Ethernet link drops (lid, cable glitch) | **net-watchdog**: pings the router every minute, resets the port if it stops answering |
| Whole system freezes | **Hardware watchdog**: the chipset's `iTCO_wdt` timer reboots the machine if systemd stops petting it for 30 s (`RuntimeWatchdogSec=30s` in `/etc/systemd/system.conf.d/watchdog.conf`; `RebootWatchdogSec=10min` forces a reboot that hangs) |
| Reboot / power blip | Boot order fixed, every service starts by itself, tunnel waits for the network |
| Short power cut | The laptop battery is a built-in UPS |
| Internet down at the ISP, long power cut, router frozen | Nothing on the server can fix these, but **[`monitor/`](../monitor/)** emails me when the server stops answering and again when it's back |
