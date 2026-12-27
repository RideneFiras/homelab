# vpn: a private, hard-to-block VPN on the homelab

**Status: running.** AmneziaWG through [wg-easy](https://github.com/wg-easy/wg-easy), on UDP 443. The setup is in [`compose.yml`](compose.yml).

## The idea

Some friends live in countries where apps like Instagram are blocked, and where
commercial VPNs keep getting blocked too. The plan is a small VPN on this
server, for one or two trusted people:

- **A private address.** A home connection used by one person doesn't end up on
  anyone's blocklist, unlike a commercial VPN shared by thousands.
- **A disguised tunnel.** Network filters recognise standard VPN protocols (plain
  WireGuard, OpenVPN) by the shape of their traffic. The protocols below are built
  to not look like a VPN.

```mermaid
flowchart LR
    phone["📱 Friend's phone<br/>(Amnezia app)"] -- "disguised tunnel" --> isp["Their local ISP<br/>sees only noise"]
    isp --> router["Home router<br/>(1 forwarded port)"]
    router --> lab["homelab<br/>VPN in Docker"]
    lab --> web["🌐 Internet<br/>(sees the homelab's IP)"]
```

## The stack

| Piece | What it does | Why this one |
|---|---|---|
| **AmneziaWG** | WireGuard with its packet "fingerprint" scrambled | Main tunnel. Fast, very light on an old CPU, simple phone app with QR codes. |
| **VLESS + Reality** (Xray) | Makes the traffic look like an ordinary HTTPS visit to a big website | Backup if the first one gets blocked. |
| **Per-user keys** | One key/QR code per person | One person can be cut off without touching the others. |
| **Bandwidth cap** | Limits how much of the home upload VPN users can take | Keeps the home internet (and my game ping) unaffected. |

## Requirements

- [x] **A real public IP at the server's home.** If the ISP uses CGNAT (one public IP
      shared by many customers), inbound connections can't reach the server and a
      cheap VPS is the fallback. Check: the router's WAN IP must equal the IP
      that websites like `ifconfig.me` report.
- [x] **One forwarded port** on the router → the homelab (UDP for AmneziaWG, TCP 443 for VLESS).
- [ ] **A stable address**: DDNS or a DNS record on the domain, updated when the home IP changes.
- [ ] **Enough upload**: the friend's speed is capped by the home's upload. ~10 Mbit/s is fine for social media, ~4 Mbit/s gets slow on video.

## Rules I'm keeping

1. **Trusted people only.** All traffic exits from my home connection, so
   whatever someone does online looks like it came from my home.
2. **No logs of what people visit.** The server doesn't need them.
3. **Users decide their own risk.** VPN rules differ by country and change; everyone
   using it should know theirs.

## Steps

- [x] Check public IP vs CGNAT at the server's home
- [x] Forward the port (DNS record done, automatic updates still to do)
- [x] AmneziaWG in Docker, first clients connected
- [ ] Bandwidth cap
- [ ] VLESS + Reality as a backup
- [ ] Write up what worked and what got blocked
