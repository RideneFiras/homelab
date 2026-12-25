# mcp: manage the server from the Claude app

```
iPhone -> Claude (Anthropic's cloud) -> Cloudflare (firewall + Access login)
       -> tunnel -> 127.0.0.1:8765 on the laptop
```

No AI runs on the laptop. **Status: written and tested off the server, not deployed yet.**

| Tool | Does |
|---|---|
| `server_status` | uptime, memory, disk, failed units |
| `list_containers` | Docker containers |
| `container_logs` | last lines of one container |
| `run_command` | any shell command, as your user |

`run_command` is a full shell. Anyone who gets past the login has your server.
Keep it on **Needs approval** in Claude, and read each command before approving.

## Setup (from a laptop with SSH access)

Order matters: protect the hostname **before** publishing it.

### 1. Install on the server

```bash
# on the server, inside a fresh clone of this repo
sudo apt install -y python3-venv
sudo mkdir -p /opt/homelab-mcp
sudo cp mcp/server.py mcp/requirements.txt /opt/homelab-mcp/
sudo python3 -m venv /opt/homelab-mcp/venv
sudo /opt/homelab-mcp/venv/bin/pip install -r /opt/homelab-mcp/requirements.txt
```

The code is owned by root, so the service user cannot change it without `sudo`.

### 2. Cloudflare Access (dashboard, Zero Trust)

1. Enable the **One-time PIN** login method if it is not already on.
2. Access controls > Applications > add a **self-hosted** application for
   `mcp.firasridene.tech` (the whole hostname).
3. Policy: Allow, Include > Emails > your email only.
4. Advanced settings > turn on **Managed OAuth**, and add this to the allowed
   redirect URIs: `https://claude.ai/api/mcp/auth_callback`
5. Note the application's **AUD tag** and your team domain.

Turn on two-factor authentication for that email account.

### 3. Configure and start

```bash
sudo cp mcp/mcp.env.example /etc/homelab-mcp.env
sudo chmod 600 /etc/homelab-mcp.env
sudo nano /etc/homelab-mcp.env        # real values
sudo sed "s/YOURUSER/$USER/" mcp/homelab-mcp.service | sudo tee /etc/systemd/system/homelab-mcp.service
sudo systemctl daemon-reload
sudo systemctl enable --now homelab-mcp
# must print 403: no Access token
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8765/mcp
```

### 4. Publish through the tunnel

In `/etc/cloudflared/config.yml`, add above the `http_status:404` line:

```yaml
  - hostname: mcp.firasridene.tech
    service: http://127.0.0.1:8765
```

```bash
cloudflared tunnel route dns homelab mcp.firasridene.tech
sudo systemctl restart cloudflared
```

### 5. Firewall rule (dashboard, domain > Security > WAF > Custom rules)

Action **Block**, expression:

```
(http.host eq "mcp.firasridene.tech" and http.request.uri.path eq "/mcp" and not ip.src in {160.79.104.0/21})
```

That is Anthropic's outbound range. Only `/mcp` is restricted, so the login page
still opens on your phone. Every Claude user shares this range: the login is what
keeps others out.

### 6. Connect Claude

On claude.ai in a browser: Customize > Connectors > add custom connector,
URL `https://mcp.firasridene.tech/mcp`, sign in with your email. Set
`run_command` to **Needs approval**. It then shows up in the iPhone app.

## Permissions

The service runs as your user, so it can do what that user can do without typing
a password. Check before deploying: `sudo -n true && echo "passwordless sudo"`,
and `id` (the `docker` group is equivalent to root). If either applies, Claude has
root once you approve a command. Without them, `sudo` commands simply fail.

## Logs and off switch

```bash
sudo cat /var/lib/homelab-mcp/audit.log   # every tool call
journalctl -u homelab-mcp -f              # including rejected requests
sudo systemctl disable --now homelab-mcp  # off switch
```

The audit log belongs to your user, so a command could edit it. It is for review,
not proof. Restarting `homelab-mcp` or `cloudflared` through `run_command` cuts
your own connection.
