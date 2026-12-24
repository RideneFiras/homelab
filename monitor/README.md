# monitor: down alerts and a public status page

A server at home can't tell you it's offline: if it's down, so is anything running
on it. So the check runs **outside** the house, on Cloudflare's network, as a
scheduled Worker (free plan).

```mermaid
flowchart LR
    cron["⏱ Cloudflare cron<br/>every 5 min"] --> worker["Worker<br/>homelab-monitor"]
    worker -- "GET /healthz" --> n8n["n8n via the tunnel"]
    worker -- "2 fails in a row → 🔴<br/>recovery → ✅" --> mail["Email Routing<br/>send_email"]
    mail --> phone["📱 Gmail app<br/>notification"]
    worker <--> kv[("KV: state + 90 days")]
    visitor["🌍 anyone"] -- "status.<domain>" --> worker
```

- **What it checks:** `https://<n8n host>/healthz`, n8n's built-in health endpoint.
  That one URL proves the whole chain: power, network, tunnel, Docker, n8n.
- **When it emails:** after **2 failed checks in a row** (so a 5-minute blip
  doesn't wake you up), then once more when it's back, with the outage length.
  No repeated emails while it stays down; the last state lives in a KV key.
- **How it emails:** the Worker's `send_email` binding sends through Cloudflare
  Email Routing to an address already verified there, so there is no SMTP
  account and no third-party service. The Gmail app's notification is the phone alert.
- **Status page:** the same Worker answers on `status.<domain>` (a Worker custom
  domain) with 90 days of uptime bars for n8n and the portfolio site, and a small
  JSON endpoint (`/api/status`) the dashboard reads. Hosting it on Cloudflare and
  not on the homelab matters: a status page on the server it watches goes down
  exactly when you need it.
- **Cheap on KV:** each run writes one key (history + last result), 288 writes a day,
  well inside the free plan.

## Deploy

```bash
cp wrangler.example.toml wrangler.toml      # fill in your URL, addresses, KV id
npx wrangler kv namespace create homelab-monitor-state
npx wrangler deploy
```

`wrangler.toml` is git-ignored because it holds the real addresses.

## Tested

First try: pointed `CHECK_URL` at a page that doesn't exist and got **no** email.
n8n's web app answers 200 for any path, so the check now requires the health
endpoint's actual `"status":"ok"` answer. Second try: 🔴 DOWN email after two
checks, ✅ back-up email after the fix. Lesson: a 200 isn't proof.
