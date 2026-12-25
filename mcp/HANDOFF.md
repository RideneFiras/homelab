# Handoff: deploy the homelab MCP server

## Goal
Use the Claude app on iPhone to do on the homelab what Claude Code does over SSH
from the other laptop, without installing Claude Code on the server.

## Decisions
- Small MCP server on the laptop, with a full-shell `run_command` (owner's choice).
- Cloudflare Tunnel + Access (Managed OAuth, one email) + WAF rule on `/mcp`.
- No pasted access token: Claude gets tokens through the OAuth sign-in.
- Rejected: Claude Code on the server (tight RAM, don't want more on it);
  Tailscale only (Claude's cloud cannot reach it).

## State
- Done: code, service file, env example and README in `mcp/`, on branch `mcp-server`.
  Token checks tested locally with a fake signing key.
- Not done: nothing is installed, no Cloudflare or connector changes.
- Untested: the real Cloudflare Access sign-in from Claude.

## Next steps
1. `git fetch origin && git switch mcp-server && git pull`
2. Follow `mcp/README.md`, steps 1 to 6, in order.
3. Before step 3, check `sudo -n true` and `id`, and ask the owner whether the
   service should have that level of access.
4. Test from the iPhone: "show my server status".
5. If sign-in works but calls get 403, read `journalctl -u homelab-mcp` for the reason.
6. Then merge the branch and tick it in the main README.

## Rules
- The repo is public: never commit the email, AUD tag, tunnel ID or any secret.
- Do not break the n8n tunnel: back up `/etc/cloudflared/config.yml` first.

## Prompt for Claude Code on the laptop
> Read mcp/HANDOFF.md and mcp/README.md on the mcp-server branch of my homelab
> repo, then deploy it on my server over SSH. Ask me before changing access
> levels, and tell me which Cloudflare dashboard steps I have to do myself.
