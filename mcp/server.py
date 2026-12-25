"""homelab MCP server: lets the Claude app manage this machine.

Listens on 127.0.0.1 only. The only way in from outside is the Cloudflare Tunnel,
behind Cloudflare Access. The server also checks the signed Access token itself,
so a request that skipped Cloudflare gets nothing. It refuses to start unconfigured.
"""
import asyncio
import json
import logging
import os
import signal
import tempfile
from datetime import datetime, timezone
from pathlib import Path

import jwt
import uvicorn
from mcp.server import MCPServer
from mcp.server.transport_security import TransportSecuritySettings
from mcp.types import ToolAnnotations


def need(name: str) -> str:
    value = os.environ.get(name, "").strip()
    if not value:
        raise SystemExit(f"{name} is not set (see mcp/README.md)")
    return value


TEAM = need("CF_TEAM_DOMAIN").removeprefix("https://").rstrip("/")
AUD = need("CF_ACCESS_AUD")
EMAIL = need("ALLOWED_EMAIL").lower()
HOST = need("MCP_HOSTNAME")
PORT = int(os.environ.get("MCP_PORT", "8765"))

STATE = Path(os.environ.get("STATE_DIRECTORY") or Path.home() / ".local/state/homelab-mcp")
STATE.mkdir(parents=True, exist_ok=True)
log = logging.getLogger("homelab-mcp")

MAX_OUTPUT = 20_000
MAX_TIMEOUT = 240


def audit(entry: str) -> None:
    log.info(entry)
    fd = os.open(STATE / "audit.log", os.O_WRONLY | os.O_APPEND | os.O_CREAT, 0o600)
    with os.fdopen(fd, "a") as f:
        f.write(f"{datetime.now(timezone.utc).isoformat(timespec='seconds')} {entry}\n")


async def run(argv: list[str], timeout: int = 60) -> str:
    """Run a program; return exit code and the (tail of the) combined output."""
    timeout = max(1, min(timeout, MAX_TIMEOUT))
    with tempfile.TemporaryFile() as out:
        try:
            proc = await asyncio.create_subprocess_exec(
                *argv, stdin=asyncio.subprocess.DEVNULL, stdout=out,
                stderr=asyncio.subprocess.STDOUT, start_new_session=True,
                cwd=Path.home())
        except OSError as e:
            return f"could not run {argv[0]}: {e}"
        try:
            await asyncio.wait_for(proc.wait(), timeout)
            status = f"exit code {proc.returncode}"
        except asyncio.TimeoutError:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except (ProcessLookupError, PermissionError):
                pass
            status = f"killed after {timeout}s"
        size = out.seek(0, os.SEEK_END)
        out.seek(max(0, size - MAX_OUTPUT))
        text = out.read(MAX_OUTPUT).decode(errors="replace")
    if size > MAX_OUTPUT:
        status += f", showing the last {MAX_OUTPUT} of {size} bytes"
    return f"[{status}]\n{text}"


mcp = MCPServer("homelab")
READ = ToolAnnotations(read_only_hint=True)
WRITE = ToolAnnotations(read_only_hint=False, destructive_hint=True)


@mcp.tool(annotations=READ)
async def server_status() -> str:
    """Uptime, load, memory, disk and failed systemd units."""
    audit("server_status")
    parts = [await run(a) for a in (
        ["uptime"], ["free", "-h"], ["df", "-h", "/"],
        ["systemctl", "--failed", "--no-pager"])]
    return "\n".join(parts)


@mcp.tool(annotations=READ)
async def list_containers() -> str:
    """List Docker containers with their status."""
    audit("list_containers")
    return await run(["docker", "ps", "-a", "--format",
                      "table {{.Names}}\t{{.Status}}\t{{.Image}}"])


@mcp.tool(annotations=READ)
async def container_logs(container: str, lines: int = 100) -> str:
    """Last log lines of one Docker container."""
    audit(f"container_logs {json.dumps(container)}")
    if container.startswith("-"):
        return "invalid container name"
    return await run(["docker", "logs", "--tail", str(max(1, min(lines, 1000))), container])


@mcp.tool(annotations=WRITE)
async def run_command(command: str, timeout_seconds: int = 60) -> str:
    """Run a shell command on the server, as you would over SSH.

    Not interactive: there is no terminal, so use flags like -y and never start
    editors or pagers. Each call is a fresh shell in the home directory.
    Maximum 240 seconds; start longer jobs with nohup or systemd-run.
    """
    audit(f"run_command {json.dumps(command)}")
    return await run(["bash", "-lc", command], timeout_seconds)


class AccessOnly:
    """Reject every HTTP request without a valid Cloudflare Access token for EMAIL."""

    def __init__(self, app):
        self.app = app
        self.issuer = f"https://{TEAM}"
        self.keys = jwt.PyJWKClient(f"{self.issuer}/cdn-cgi/access/certs")

    def check(self, token: str) -> None:
        key = self.keys.get_signing_key_from_jwt(token).key
        claims = jwt.decode(token, key, algorithms=["RS256"], audience=AUD,
                            issuer=self.issuer,
                            options={"require": ["exp", "iss", "aud"]})
        if str(claims.get("email", "")).lower() != EMAIL:
            raise jwt.InvalidTokenError("email not allowed")

    async def __call__(self, scope, receive, send):
        if scope["type"] == "lifespan":
            return await self.app(scope, receive, send)
        if scope["type"] != "http":
            return
        token = dict(scope["headers"]).get(b"cf-access-jwt-assertion", b"").decode("latin-1")
        try:
            if not token:
                raise jwt.InvalidTokenError("no Access token")
            await asyncio.to_thread(self.check, token)
        except jwt.PyJWTError as e:
            log.warning("rejected request: %s", e)
            await send({"type": "http.response.start", "status": 403,
                        "headers": [(b"content-type", b"text/plain")]})
            return await send({"type": "http.response.body", "body": b"forbidden"})
        await self.app(scope, receive, send)


app = AccessOnly(mcp.streamable_http_app(
    stateless_http=True,
    json_response=True,
    transport_security=TransportSecuritySettings(
        allowed_hosts=[HOST, f"{HOST}:*"],
        allowed_origins=["https://claude.ai"]),
))

if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    uvicorn.run(app, host="127.0.0.1", port=PORT)
