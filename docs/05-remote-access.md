# 5. Remote access

The server sits behind a home router with no public IP of its own, and the
plan is to move it between homes. So: nothing that depends on router settings.

## Tailscale (private access: me and my devices)

```bash
sudo tailscale up --hostname=homelab      # prints a login link, open it once
sudo tailscale serve --bg 5678            # n8n at https://homelab.<tailnet>.ts.net
```

Install the Tailscale app on the phone and laptops with the same account and
the server is reachable from anywhere, with HTTPS, with zero open ports.
ufw allows everything arriving on `tailscale0`.

## Cloudflare Tunnel (public: webhooks from other services) · planned

For things that must be reachable by *anyone* (e.g. a webhook from another
service into n8n), a Cloudflare Tunnel publishes `n8n.firasridene.tech` without
opening any port: the server dials out to Cloudflare.

Prerequisite: the domain's DNS must be managed by Cloudflare (free plan).
That means adding the domain to Cloudflare and switching the nameservers at the
registrar. Existing records (the GitHub Pages site) are imported and keep working.

## Why not port forwarding?

- Exposes SSH or n8n directly to internet-wide scanners.
- Breaks whenever the server moves house or the ISP changes the public IP.
- Some ISPs put customers behind CGNAT, where it can't work at all.

## Update: the Cloudflare Tunnel is live

Done the same evening, once the domain's nameservers moved to Cloudflare:

1. `cloudflared` from Cloudflare's apt repo.
2. `cloudflared tunnel login`: one link, opened in the browser, pick the domain.
3. `cloudflared tunnel create homelab` + `cloudflared tunnel route dns homelab n8n.firasridene.tech`.
4. Config in [`cloudflared/config.yml`](../cloudflared/config.yml), installed as a systemd service.

**Gotcha on old hardware:** the service failed with `Failed with result 'timeout'`.
All the connectivity checks passed, but the 2013 CPU needs ~14 s to bring the tunnel
up and the unit only allows 15. Fix: a drop-in with `TimeoutStartSec=120`.

**Security order matters:** n8n's first visitor becomes its owner. The owner
account was created first through an SSH port-forward
(`ssh -L 5678:127.0.0.1:5678 …` → `http://localhost:5678`), and only then was
the public hostname switched on.
