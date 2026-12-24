# homelab: a 2013 laptop turned into a home server

![Debian 13](https://img.shields.io/badge/Debian-13_trixie-A81D33?logo=debian&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-29-2496ED?logo=docker&logoColor=white)
![n8n](https://img.shields.io/badge/n8n-self--hosted-EA4B71?logo=n8n&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-private_access-242424?logo=tailscale&logoColor=white)
![Built with Claude Code](https://img.shields.io/badge/built_with-Claude_Code-D97757?logo=anthropic&logoColor=white)

I could have rented a €5 VPS and been done in ten minutes. Instead I took an old
**Lenovo IdeaPad Flex 14** that was gathering dust as an Android TV box, wiped it,
and turned it into a small always-on server for my automations.

It's an experiment. The goal is to learn what a server actually needs (boot,
networking, security, remote access, and staying alive with the lid closed)
instead of getting all of that pre-made.

**The whole setup was done together with [Claude Code](https://claude.com/claude-code).**
Claude wrote the USB stick from Windows, walked me through the installer screen by
screen (from photos of the screen), then took over over SSH and configured
everything else. This repo documents what we did, including the mistakes.

---

## The hardware

| | |
|---|---|
| Machine | Lenovo IdeaPad Flex 14 (2013–2014, BIOS from Feb 2014) |
| CPU | Intel Core i3-4010U, 2 cores / 4 threads @ 1.7 GHz |
| RAM | 4 GB DDR3L (3.7 GB usable) |
| Disk | 500 GB Seagate SSHD (hard drive + 8 GB flash cache) |
| Network | Realtek Fast Ethernet (100 Mbit/s), cable to the router |
| Before | Android TV |
| Cost | €0. It was already in a drawer. |

With Debian and n8n running it uses **~1 GB of RAM**, so there is room for more.

## What runs on it

```mermaid
flowchart LR
    subgraph laptop["IdeaPad Flex 14 · Debian 13 (no desktop)"]
        direction TB
        n8n["n8n<br/>(Docker, 127.0.0.1:5678)"]
        ts["Tailscale"]
        fw["ufw + fail2ban"]
    end
    phone["📱 iPhone"] -- tailnet --> ts
    pc["💻 Laptops"] -- tailnet --> ts
    cf["☁️ Cloudflare\nn8n.firasridene.tech"] -- "tunnel (outbound only)" --> n8n
    web["🌐 Anyone, webhooks"] --> cf
    router["Home router"] -- Ethernet --- laptop
```

| Piece | Why |
|---|---|
| **Debian 13**, no desktop | Smallest, most boring and stable base. Idles at ~150 MB RAM. |
| **Docker + Compose** | Every service lives in its own container; easy to add or remove. |
| **n8n** | Self-hosted workflow automation (my main reason for the server). |
| **Cloudflare Tunnel** | n8n at a public HTTPS address on my domain, no router ports opened. |
| **Tailscale** | Private admin access from anywhere (SSH). |
| **Watchdogs** | Network watchdog (resets the Ethernet) + hardware watchdog (reboots on a freeze). |
| **Uptime alerts + status page** | A Cloudflare Worker checks the server every 5 min, emails my phone if it's down, and serves a public status page with 90 days of history. See [`monitor/`](monitor/). |
| **Dashboard** | [Homepage](homepage/), private over Tailscale: server stats, containers, status, GitHub. |
| **ufw + fail2ban** | Default-deny firewall; SSH only from the LAN or Tailscale. |
| **unattended-upgrades** | Security updates install themselves. |

## How it was built

1. **[Making the installer USB on Windows](docs/01-usb-and-install.md)**: download and verify Debian, write it raw to the stick, then the installer choices (and my wrong key presses).
2. **[Getting in over SSH without typing a password anywhere](docs/02-bootstrap.md)**: one command typed on the server, everything else remote.
3. **[Turning a laptop into a server](docs/03-server-setup.md)**: lid switch, sleep, screen blanking, battery conservation mode, firewall, updates.
4. **[Docker and n8n](docs/04-docker-n8n.md)**
5. **[Remote access](docs/05-remote-access.md)**: Tailscale now, Cloudflare Tunnel on my own domain later.
6. **[Build log](docs/journal.md)**: what happened, in order, including what went wrong.

## Next experiment: a VPN that's hard to block

A small private VPN on the same laptop, for a friend who lives somewhere apps like
Instagram are blocked and commercial VPNs keep getting blocked too. It uses
protocols built to not look like a VPN (AmneziaWG, with VLESS + Reality as a
backup), one key per person, and a bandwidth cap so it never slows the home
internet. Plan, requirements and progress: **[`vpn/`](vpn/)**.

All the scripts are in [`scripts/`](scripts/) and [`n8n/`](n8n/). They are
sanitized: usernames, keys and addresses are parameters, not hard-coded.

## Laptop vs. VPS: honest comparison

| | This laptop | Cheap VPS |
|---|---|---|
| Monthly cost | ~€1 of electricity | €4–6 |
| CPU / RAM | 2c/4t, 4 GB | 1–2 vCPU, 1–4 GB |
| Disk | 500 GB | 20–80 GB |
| Built-in battery backup | ✅ (it's a laptop) | n/a |
| Upload speed | Limited by home internet | 100+ Mbit/s |
| Uptime | My house's power and internet | 99.9% |
| Public IP | ❌ (needs a tunnel) | ✅ |
| Fun | ✅✅ | meh |

For anything critical, a VPS wins. For learning and personal automations, the laptop is great.

## Working with Claude

What Claude Code did in this project:

- Wrote the Debian image to the USB stick from Windows with a PowerShell script that refuses to touch any disk except the expected USB stick, then verified it.
- Read photos of the installer screen and told me what to pick (and how to recover when I pressed Enter instead of Space).
- Diagnosed the boot problem: the installer ran in UEFI mode but the firmware tried BIOS boot first, then fell back to network boot.
- Replaced "type three long commands" with one short bootstrap command, so I never had to send it a password.
- Did all the server configuration over SSH: hardening, Docker, n8n, Tailscale.
- Wrote this repo, and checked it for anything private before publishing.

What I did: held the laptop, pressed keys, took photos, made the decisions.

## Roadmap

- [x] Debian 13, hardened, always on
- [x] Docker + n8n
- [x] Tailscale: private SSH from anywhere
- [x] Move `firasridene.tech` DNS to Cloudflare → `n8n.firasridene.tech` via Cloudflare Tunnel
- [ ] Hard-to-block VPN for a friend ([`vpn/`](vpn/))
- [x] Email on the domain via Cloudflare Email Routing + Gmail
- [ ] Automatic backups of the n8n data volume
- [x] Self-healing network + hardware watchdog
- [x] Down/up email alerts from outside the house ([`monitor/`](monitor/))
- [ ] Maybe a file sync service
- [x] Private dashboard: CPU, RAM, temperature, containers ([`homepage/`](homepage/))
- [x] Public status page with 90 days of history
- [x] Pin image versions (n8n, Homepage)

## License

MIT. Use anything here for your own old laptop.
