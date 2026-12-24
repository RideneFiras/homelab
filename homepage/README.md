# homepage: a private dashboard for the server

[Homepage](https://gethomepage.dev) shows everything on one page: server CPU, RAM,
disk, temperature and uptime, the weather, each container's status and memory,
the public status page, and my GitHub.

It is **private**: it listens only on `127.0.0.1`, and Tailscale Serve publishes it
inside my tailnet with HTTPS (`https://homelab.<tailnet>.ts.net`). Anyone not on my
Tailscale sees nothing; the address doesn't even resolve for them.

```mermaid
flowchart LR
    phone["📱 / 💻 on Tailscale"] -- HTTPS --> serve["tailscale serve"]
    serve --> hp["Homepage :3000<br/>(127.0.0.1 only)"]
    hp -- "read-only API" --> proxy["docker-socket-proxy<br/>containers + stats only"]
    proxy --> sock[("docker.sock")]
    hp --> n8n["n8n /healthz"]
    hp --> status["status page JSON"]
    hp --> gh["GitHub public API"]
```

## Choices worth explaining

- **A socket proxy instead of mounting `docker.sock`.** Whoever can talk to the
  Docker socket is root on the host. The proxy only answers "list containers" and
  "stats", and refuses every write (`POST: 0`).
- **On the n8n network**, so the n8n card checks `http://n8n:5678/healthz` directly
  instead of going out and back through the tunnel.
- **Pinned versions** (`homepage:v2.11.0`, `docker-socket-proxy:v0.4.1`), same rule as n8n.
- **GitHub widgets refresh hourly**: anonymous GitHub API calls are limited to 60 an hour.
- **Memory limits** (`256m`, `64m`) so a bug here can never starve n8n on a 3.7 GB machine.
  In practice Homepage uses about 110 MB.

## Install

```bash
sudo mkdir -p /opt/homepage && sudo cp -r compose.yml config /opt/homepage/
# set HOMEPAGE_ALLOWED_HOSTS and the weather coordinates, then:
cd /opt/homepage && sudo docker compose up -d
sudo tailscale serve --bg http://127.0.0.1:3000   # first time: enable Serve in the Tailscale admin
```
