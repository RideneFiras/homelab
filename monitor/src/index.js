// Homelab uptime monitor and public status page: one Cloudflare Worker.
// Every 5 minutes it checks each service. After 2 failed checks in a row of the
// main service it emails "DOWN"; when it answers again it emails "back up" with
// the outage length. Mail goes through Cloudflare Email Routing.
// It also keeps 90 days of history in one KV key and serves a status page.
// Running on Cloudflare, not on the homelab, means the page stays up when the server doesn't.
import { EmailMessage } from "cloudflare:email";

const FAILS_BEFORE_ALERT = 2;
const DAYS = 90;
// name, URL, how to judge the answer
const SERVICES = [
  { id: "n8n", name: "n8n automations", url: (env) => env.CHECK_URL, ok: (s, b) => s === 200 && /"status"\s*:\s*"ok"/.test(b) },
  { id: "site", name: "Portfolio website", url: (env) => env.SITE_URL, ok: (s) => s === 200 },
];

async function check(svc, env) {
  const t = Date.now();
  try {
    const r = await fetch(svc.url(env), { signal: AbortSignal.timeout(15000), headers: { "user-agent": "homelab-monitor" } });
    // n8n's web app answers 200 for any path, so n8n needs the health endpoint's actual JSON answer.
    const body = await r.text();
    const ok = svc.ok(r.status, body);
    return { ok, ms: Date.now() - t, detail: ok ? "ok" : `HTTP ${r.status}, unexpected answer` };
  } catch (e) {
    return { ok: false, ms: Date.now() - t, detail: String((e && e.message) || e) };
  }
}

function mins(ms) {
  const m = Math.round(ms / 60000);
  return m < 60 ? `${m} min` : `${Math.floor(m / 60)} h ${m % 60} min`;
}

async function sendMail(env, subject, body) {
  const id = `${Date.now()}.${Math.random().toString(36).slice(2)}@${env.FROM.split("@")[1]}`;
  const raw = [
    `From: Homelab monitor <${env.FROM}>`, `To: ${env.TO}`, `Subject: ${subject}`,
    `Message-ID: <${id}>`, `Date: ${new Date().toUTCString()}`,
    "MIME-Version: 1.0", "Content-Type: text/plain; charset=utf-8", "", body,
  ].join("\r\n");
  await env.MAILER.send(new EmailMessage(env.FROM, env.TO, raw));
}


async function run(env) {
  const now = Date.now();
  const day = new Date(now).toISOString().slice(0, 10); // UTC day
  const results = {};
  for (const s of SERVICES) results[s.id] = await check(s, env);

  // History: { days: [{d, svc: {id: [ok, total]}}], last: {id: {ok, ms, at}} } in a single key (one write per run).
  const hist = JSON.parse((await env.STATE.get("history")) || '{"days":[],"last":{}}');
  let today = hist.days[hist.days.length - 1];
  if (!today || today.d !== day) { today = { d: day, svc: {} }; hist.days.push(today); }
  hist.days = hist.days.slice(-DAYS);
  for (const s of SERVICES) {
    const r = results[s.id], c = today.svc[s.id] || [0, 0];
    today.svc[s.id] = [c[0] + (r.ok ? 1 : 0), c[1] + 1];
    hist.last[s.id] = { ok: r.ok, ms: r.ms, at: now };
  }
  await env.STATE.put("history", JSON.stringify(hist));

  // Alerts for the main service (the homelab itself).
  const res = results.n8n;
  const state = JSON.parse((await env.STATE.get("state")) || '{"fails":0,"down":false,"since":0}');
  if (res.ok) {
    if (state.down) await sendMail(env, "✅ Homelab is back up", `${env.CHECK_URL} answers again.\nIt was down for about ${mins(now - state.since)}.`);
    if (state.fails || state.down) await env.STATE.put("state", JSON.stringify({ fails: 0, down: false, since: 0 }));
    return;
  }
  const fails = state.fails + 1, since = state.since || now;
  let down = state.down;
  if (!down && fails >= FAILS_BEFORE_ALERT) {
    down = true;
    await sendMail(env, "🔴 Homelab is DOWN",
      `${env.CHECK_URL} has not answered for ${fails} checks in a row (${res.detail}).\n\n` +
      `Usual causes: power or internet cut at home, the laptop is off, or the Ethernet cable.\n` +
      `You'll get another email when it's back.`);
  }
  await env.STATE.put("state", JSON.stringify({ fails, down, since }));
}

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

function page(hist) {
  const days = [];
  for (let i = DAYS - 1; i >= 0; i--) days.push(new Date(Date.now() - i * 864e5).toISOString().slice(0, 10));
  const byDay = Object.fromEntries(hist.days.map((x) => [x.d, x.svc]));
  const allUp = SERVICES.every((s) => hist.last[s.id] && hist.last[s.id].ok);
  const rows = SERVICES.map((s) => {
    let ok = 0, tot = 0;
    const bars = days.map((d) => {
      const c = (byDay[d] || {})[s.id];
      if (!c) return `<i class="none" title="${d}: no data"></i>`;
      ok += c[0]; tot += c[1];
      const p = c[0] / c[1];
      const cls = p >= 0.999 ? "up" : p >= 0.95 ? "part" : "down";
      return `<i class="${cls}" title="${d}: ${(p * 100).toFixed(1)}% up"></i>`;
    }).join("");
    const l = hist.last[s.id];
    const now = !l ? "Waiting for first check" : l.ok ? `Operational · ${l.ms} ms` : "Down";
    return `<section><div class="h"><h2>${esc(s.name)}</h2><span class="${!l ? "" : l.ok ? "g" : "r"}">${now}</span></div>
<div class="bars">${bars}</div><div class="f"><span>90 days ago</span><span>${tot ? ((ok / tot) * 100).toFixed(2) + "% uptime" : ""}</span><span>Today</span></div></section>`;
  }).join("");
  const at = Math.max(0, ...SERVICES.map((s) => (hist.last[s.id] || {}).at || 0));
  return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Status · firasridene.tech</title><meta http-equiv="refresh" content="120">
<style>
:root{color-scheme:light dark;--bg:light-dark(#fff,#0e0e0e);--ink:light-dark(#111,#f2f2f2);--mute:light-dark(#666,#9a9a9a);--line:light-dark(#e2e2e2,#2a2a2a)}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.5 system-ui,sans-serif}
main{max-width:860px;margin:0 auto;padding:40px 16px}
header{border-top:10px solid var(--ink);padding-top:20px;margin-bottom:28px}
h1{font-size:clamp(30px,6vw,46px);line-height:1.05;margin:0 0 8px}
.big{font-size:20px;font-weight:700}.g{color:#14a44d}.r{color:#e4002b}
p{color:var(--mute);margin:6px 0}
section{border-top:2px solid var(--ink);padding:16px 0 22px}
.h{display:flex;justify-content:space-between;flex-wrap:wrap;gap:6px;align-items:baseline}
h2{font-size:19px;margin:0}
.bars{display:flex;gap:2px;margin-top:12px;height:36px}
.bars i{flex:1;min-width:0;border-radius:1px}
.up{background:#14a44d}.part{background:#f0a400}.down{background:#e4002b}.none{background:var(--line)}
.f{display:flex;justify-content:space-between;color:var(--mute);font-size:13px;margin-top:6px}
footer{color:var(--mute);font-size:14px;border-top:1px solid var(--line);padding-top:14px}
a{color:inherit}
</style></head><body><main>
<header><h1>Status</h1><div class="big ${allUp ? "g" : "r"}">${allUp ? "All systems operational" : "Something is down"}</div>
<p>Checked every 5 minutes from Cloudflare's network. Last check ${at ? new Date(at).toUTCString() : "not yet"}.</p></header>
${rows}
<footer>The automations run on a 2014 laptop turned home server. <a href="https://github.com/RideneFiras/homelab">How it's built</a> · <a href="https://firasridene.tech">firasridene.tech</a></footer>
</main></body></html>`;
}

export default {
  async scheduled(event, env, ctx) {
    ctx.waitUntil(run(env));
  },
  async fetch(req, env) {
    const u = new URL(req.url);
    if (u.pathname === "/api/status") {
      const hist = JSON.parse((await env.STATE.get("history")) || '{"days":[],"last":{}}');
      return Response.json({ last: hist.last }, { headers: { "access-control-allow-origin": "*", "cache-control": "max-age=60" } });
    }
    if (u.pathname !== "/") return new Response("Not found", { status: 404 });
    const hist = JSON.parse((await env.STATE.get("history")) || '{"days":[],"last":{}}');
    return new Response(page(hist), { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "max-age=60" } });
  },
};
