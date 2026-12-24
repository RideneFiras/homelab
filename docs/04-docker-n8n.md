# 4. Docker and n8n

Install script: [`scripts/docker-tailscale.sh`](../scripts/docker-tailscale.sh).
n8n definition: [`n8n/compose.yml`](../n8n/compose.yml).

```bash
sudo mkdir -p /opt/n8n && sudo cp compose.yml /opt/n8n/
cd /opt/n8n && sudo docker compose up -d
curl -I http://127.0.0.1:5678     # → 200
```

Choices:

- **Official Docker repo**, not Debian's `docker.io` package, for a current Compose plugin.
- **Container logs capped** at 3 × 10 MB per container (`/etc/docker/daemon.json`).
- **Named volume** `n8n_data` holds workflows, credentials and the encryption key.
  Back this up. Losing it means losing every saved credential.
- **`restart: unless-stopped`**: n8n comes back after a reboot or power cut.

Updating n8n later:

```bash
cd /opt/n8n && sudo docker compose pull && sudo docker compose up -d && sudo docker image prune -f
```
