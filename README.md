![Old laptop, home server: running my automations 24/7](docs/img/banner.png)

# homelab: a 2013 laptop turned into a home server

![Debian 13](https://img.shields.io/badge/Debian_13-A81D33?style=flat-square&logo=debian&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?style=flat-square&logo=docker&logoColor=white)
![n8n](https://img.shields.io/badge/n8n-EA4B71?style=flat-square&logo=n8n&logoColor=white)
![NocoDB](https://img.shields.io/badge/NocoDB-4351E8?style=flat-square)
![Cloudflare Tunnel](https://img.shields.io/badge/Cloudflare_Tunnel-F38020?style=flat-square&logo=cloudflare&logoColor=white)
![Cloudflare Workers](https://img.shields.io/badge/Cloudflare_Workers-F38020?style=flat-square&logo=cloudflareworkers&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-242424?style=flat-square&logo=tailscale&logoColor=white)
![AmneziaWG](https://img.shields.io/badge/AmneziaWG-2B2F77?style=flat-square)
![Claude Code](https://img.shields.io/badge/Claude_Code-D97757?style=flat-square&logo=claude&logoColor=white)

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

<p align="center"><img src="docs/img/ingredients.png" alt="The ingredients: an old Lenovo laptop, a fiber router, a power strip, a charger and an Ethernet cable" width="520"></p>

> **What runs on it every day:** [job-hunt](https://github.com/RideneFiras/job-hunt), my job search as an automation system.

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

<p align="center"><img src="docs/img/overview.png" alt="Old laptop, home server: anyone reaches my automations through Cloudflare, I SSH and open the dashboard from my own computer through Tailscale, and the VPN is the only open door." width="560"></p>

The same thing, in more detail:

![How the server is reached: the public through Cloudflare, my devices through Tailscale, the VPN through the one open port](docs/img/architecture.svg)

Three ways in, and only one of them is an open door on the router:

- **The public** reaches n8n through Cloudflare. The laptop opens that tunnel itself, from the inside, so no port is open for it.
- **My own computer** is where I manage it: SSH and the dashboard, both through Tailscale, a private network only my devices are in. These pages aren't on the internet at all.
- **The VPN** is the one open port. It's encrypted, and it only lets in devices that have one of the keys I created.

| Piece | Why |
|---|---|
| **Debian 13**, no desktop | Smallest, most boring and stable base. Idles at ~150 MB RAM. |
| **Docker + Compose** | Every service lives in its own container; easy to add or remove. |
| **n8n** | Self-hosted workflow automation (my main reason for the server). |
| **NocoDB** | Self-hosted Airtable alternative, the database for my automations. Private, over Tailscale only. |
| **Cloudflare Tunnel** | n8n at a public HTTPS address on my domain, no router ports opened. |
| **Tailscale** | Private admin access from anywhere (SSH). |
| **Watchdogs** | Network watchdog (resets the Ethernet) + hardware watchdog (reboots on a freeze). |
| **Uptime alerts + status page** | A Cloudflare Worker checks the server every 5 min, emails my phone if it's down, and serves a public status page with 90 days of history. See [`monitor/`](monitor/). |
| **Dashboard** | [Homepage](homepage/), private over Tailscale: server stats, containers, status, GitHub. |
| **VPN** | [AmneziaWG](vpn/) (WireGuard with its traffic disguised), so I can get back into my home network from anywhere. One key per device. |
| **ufw + fail2ban** | Default-deny firewall; SSH only from the LAN or Tailscale. |
| **unattended-upgrades** | Security updates install themselves. |

## Security, in short

- **One open port** on the router, for the VPN. Everything else is reached through a tunnel the laptop opens itself, or through Tailscale.
- **Admin pages only listen on the laptop itself** (`127.0.0.1`), so they can't be reached from the network directly.
- **SSH: keys only.** Password login and root login are off, SSH is only allowed from home or Tailscale, and fail2ban blocks repeated attempts.
- **Firewall on by default**, security updates install themselves, and container versions are pinned so nothing changes by surprise.
- **The dashboard reads Docker through a read-only proxy**, so even the dashboard can't start or stop containers.
- **No secrets in this repo.** Keys, addresses and passwords live on the server, not here.

## How it was built

1. **[Making the installer USB on Windows](docs/01-usb-and-install.md)**: download and verify Debian, write it raw to the stick, then the installer choices (and my wrong key presses).
2. **[Getting in over SSH without typing a password anywhere](docs/02-bootstrap.md)**: one command typed on the server, everything else remote.
3. **[Turning a laptop into a server](docs/03-server-setup.md)**: lid switch, sleep, screen blanking, battery conservation mode, firewall, updates.
4. **[Docker and n8n](docs/04-docker-n8n.md)**
5. **[Remote access](docs/05-remote-access.md)**: Tailscale now, Cloudflare Tunnel on my own domain later.
6. **[Build log](docs/journal.md)**: what happened, in order, including what went wrong.

## The VPN

A private VPN on the same laptop, so I can get back into my home network from my phone or laptop wherever I am. It uses AmneziaWG: WireGuard with its traffic disguised, so it's harder for networks to detect and block. One key per device, and a key can be switched off at any time. Details: **[`vpn/`](vpn/)**.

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

Could I have paid €5 a month and skipped all of this? Yes, and it would probably be more reliable. But I wouldn't have learned half of it.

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
- [x] VPN back into my home network ([`vpn/`](vpn/))
- [x] Email on the domain via Cloudflare Email Routing + Gmail
- [x] Automatic nightly backups of n8n and the databases
- [x] Self-healing network + hardware watchdog
- [x] Down/up email alerts from outside the house ([`monitor/`](monitor/))
- [ ] Update the VPN address automatically when the home IP changes
- [ ] AI steps in my n8n workflows (cheap models through OpenRouter)
- [ ] A League of Legends stats card on the dashboard (Riot API)
- [ ] Bandwidth cap per VPN user
- [ ] Maybe a file sync service
- [x] Private dashboard: CPU, RAM, temperature, containers ([`homepage/`](homepage/))
- [x] Public status page with 90 days of history
- [x] Pin image versions (n8n, Homepage)

## License

MIT. Use anything here for your own old laptop.
