// Haunt relay: the small go-between for the Haunt Companion phone app and HauntBot.
//
// Why it exists: a phone can't press Discord slash commands for its user (that would be self-botting), and the bot
// token must never leave the player's PC. So both sides connect OUT to this relay:
//   - the phone, after a Discord login (scopes identify + guilds: who you are, which servers you're in),
//   - each HauntBot whose player ticked "Phone app" (with the group's relay key).
// The relay forwards the phone's requests to the HauntBots of the server the phone picked, exactly like Discord hands
// a slash command to every HauntBot copy, and passes their answers back. It decides nothing about scares: each
// HauntBot checks the Haunter role, blocks, Spook Points and cooldowns itself.
//
// What it keeps: no game data, no scare log. A Discord login gives the phone a signed session key (30 days); the
// Discord token is used once to read your id, name and server list and is then dropped. Open requests are remembered
// for 20 minutes (so a delayed scare's answer can still reach the phone), voice clips for 20 minutes.

import { DurableObject } from "cloudflare:workers";

const DISCORD = "https://discord.com/api/v10";
const SESSION_DAYS = 30;
const IX_KEEP_MS = 20 * 60 * 1000;      // Discord keeps an interaction token 15 min; a bit longer here
const CLIP_KEEP_MS = 20 * 60 * 1000;
const CLIP_MAX = 2 * 1024 * 1024;       // 10 s of phone audio is ~0.2 MB
const MSG_MAX = 256 * 1024;
const EV_KEEP_MS = 2 * 60 * 60 * 1000;  // 1.9.85 phone alerts: kept 2 h so a phone that lost its link catches up
const EV_KINDS = ["online", "sale", "team", "reset", "full", "night", "cd", "mission"];

const enc = new TextEncoder();

function b64url(bytes) {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function fromB64url(s) {
  s = s.replace(/-/g, "+").replace(/_/g, "/");
  while (s.length % 4) s += "=";
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
async function hmac(secret, text) {
  const key = await crypto.subtle.importKey("raw", enc.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return b64url(new Uint8Array(await crypto.subtle.sign("HMAC", key, enc.encode(text))));
}
function same(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}
function rand(n) { const b = new Uint8Array(n); crypto.getRandomValues(b); return b64url(b); }
function snowflake() {   // looks like a Discord id (digits); only used as a request id
  const b = new Uint8Array(8); crypto.getRandomValues(b);
  let v = 0n; for (const x of b) v = (v << 8n) | BigInt(x);
  return (v % 900000000000000000n + 100000000000000000n).toString();
}

export async function makeSession(env, s) {
  const body = b64url(enc.encode(JSON.stringify(s)));
  return body + "." + await hmac(env.SESSION_SECRET, "s." + body);
}
export async function readSession(env, tok) {
  if (!tok || typeof tok !== "string") return null;
  const i = tok.indexOf(".");
  if (i < 1) return null;
  const body = tok.slice(0, i), sig = tok.slice(i + 1);
  if (!same(sig, await hmac(env.SESSION_SECRET, "s." + body))) return null;
  try {
    const s = JSON.parse(new TextDecoder().decode(fromB64url(body)));
    if (!s || typeof s.u !== "string" || !Array.isArray(s.g) || !(s.exp > Date.now())) return null;
    return s;
  } catch { return null; }
}

function text(status, t, extra) { return new Response(t, { status, headers: { "content-type": "text/plain; charset=utf-8", ...(extra || {}) } }); }
function json(status, o) { return new Response(JSON.stringify(o), { status, headers: { "content-type": "application/json" } }); }
function configured(env) { return env.DISCORD_CLIENT_ID && env.DISCORD_CLIENT_SECRET && env.SESSION_SECRET && env.GATE_KEY; }
function api(env) { return env.DISCORD_API || DISCORD; }
function appScheme(env) { return env.APP_REDIRECT || "hauntcompanion://auth"; }

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const p = url.pathname;
    if (p === "/" || p === "/health") return text(200, "Haunt relay " + (configured(env) ? "ready" : "NOT configured (see relay/README.md)") + ".\n");
    if (!configured(env)) return text(503, "This relay is not set up yet (secrets missing).");

    if (p === "/login") {
      // the phone opens this in the browser; state = the phone's own random value, checked when it comes back
      const state = url.searchParams.get("state") || "";
      if (!/^[A-Za-z0-9_-]{16,64}$/.test(state)) return text(400, "bad state");
      const q = new URLSearchParams({ client_id: env.DISCORD_CLIENT_ID, response_type: "code", redirect_uri: url.origin + "/callback",
                                      scope: "identify guilds", state, prompt: "none" });
      return Response.redirect("https://discord.com/oauth2/authorize?" + q, 302);
    }

    if (p === "/callback") {
      const code = url.searchParams.get("code"), state = url.searchParams.get("state") || "";
      if (!/^[A-Za-z0-9_-]{16,64}$/.test(state)) return text(400, "bad state");
      const back = (q) => Response.redirect(appScheme(env) + "?" + new URLSearchParams({ state, ...q }), 302);
      if (!code) return back({ error: url.searchParams.get("error") || "cancelled" });
      try {
        const tr = await fetch(api(env) + "/oauth2/token", { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
          body: new URLSearchParams({ grant_type: "authorization_code", code, redirect_uri: url.origin + "/callback",
                                      client_id: env.DISCORD_CLIENT_ID, client_secret: env.DISCORD_CLIENT_SECRET }) });
        if (!tr.ok) return back({ error: "discord_token_" + tr.status });
        const at = (await tr.json()).access_token;
        const h = { authorization: "Bearer " + at };
        const [ur, gr] = await Promise.all([fetch(api(env) + "/users/@me", { headers: h }), fetch(api(env) + "/users/@me/guilds", { headers: h })]);
        if (!ur.ok || !gr.ok) return back({ error: "discord_user_" + ur.status + "_" + gr.status });
        const u = await ur.json(), gs = await gr.json();
        // the Discord token is not kept: only these fields go into the phone's session key
        const s = { u: String(u.id), n: String(u.global_name || u.username || "friend").slice(0, 64), un: String(u.username || "").slice(0, 64),
                    a: u.avatar ? String(u.avatar) : "", g: gs.map(g => String(g.id)).slice(0, 200),
                    gn: Object.fromEntries(gs.slice(0, 200).map(g => [String(g.id), String(g.name || "").slice(0, 100)])),
                    exp: Date.now() + SESSION_DAYS * 86400000 };
        return back({ s: await makeSession(env, s) });
      } catch (e) { return back({ error: "relay_error" }); }
    }

    const hub = env.HUB.get(env.HUB.idFromName("hub"));

    if (p === "/ws/phone" || p === "/ws/gate") {
      if (req.headers.get("upgrade") !== "websocket") return text(426, "websocket only");
      if (p === "/ws/phone") {
        const s = await readSession(env, url.searchParams.get("s") || (req.headers.get("authorization") || "").replace(/^Bearer /, ""));
        if (!s) return text(401, "login again");
        const h = new Headers(req.headers);
        h.set("x-who", JSON.stringify({ u: s.u, n: s.n, un: s.un, g: s.g }));
        return hub.fetch(new Request("https://hub/phone", { headers: h }));
      }
      if (!same(req.headers.get("x-gate-key") || "", env.GATE_KEY)) return text(401, "wrong relay key");
      return hub.fetch(new Request("https://hub/gate", { headers: req.headers }));
    }

    if (p === "/clip" && req.method === "POST") {
      const s = await readSession(env, (req.headers.get("authorization") || "").replace(/^Bearer /, ""));
      if (!s) return text(401, "login again");
      const ct = (req.headers.get("content-type") || "").toLowerCase();
      if (!ct.startsWith("audio/")) return text(415, "audio only");
      const len = Number(req.headers.get("content-length") || "0");
      if (len > CLIP_MAX) return text(413, "too big");
      const buf = await req.arrayBuffer();
      if (buf.byteLength === 0 || buf.byteLength > CLIP_MAX) return text(413, "too big or empty");
      const id = snowflake();
      await hub.fetch(new Request("https://hub/clip/" + id, { method: "PUT", body: buf, headers: { "content-type": ct, "x-uid": s.u } }));
      const sig = await hmac(env.SESSION_SECRET, "clip." + id);
      return json(200, { id, url: url.origin + "/clip/" + id + "/" + sig, size: buf.byteLength, content_type: ct });
    }
    const m = p.match(/^\/clip\/(\d{5,25})\/([A-Za-z0-9_-]{20,60})$/);
    if (m && req.method === "GET") {
      if (!same(m[2], await hmac(env.SESSION_SECRET, "clip." + m[1]))) return text(404, "no");
      return hub.fetch(new Request("https://hub/clip/" + m[1]));
    }
    return text(404, "not here");
  },
};

// One hub for everything (a few friend groups). Phones and HauntBots are hibernatable WebSockets: nothing is billed
// while they are idle, and every routing fact that must survive a hibernation lives in SQLite or in the socket's
// own attachment.
export class Hub extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec("CREATE TABLE IF NOT EXISTS ix (iid TEXT PRIMARY KEY, tok TEXT UNIQUE, uid TEXT, guild TEXT, msg TEXT, acked INTEGER, at INTEGER)");
    this.sql.exec("CREATE TABLE IF NOT EXISTS clip (id TEXT PRIMARY KEY, ct TEXT, data BLOB, at INTEGER)");
    // 1.9.85: alerts from HauntBots (player online, team events, ...): text only, kept EV_KEEP_MS
    this.sql.exec("CREATE TABLE IF NOT EXISTS ev (n INTEGER PRIMARY KEY AUTOINCREMENT, g TEXT, uto TEXT, skip TEXT, body TEXT, at INTEGER)");
    // app-level keepalive answered without waking the object
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('{"op":"ping"}', '{"op":"pong"}'));
  }

  async fetch(req) {
    const url = new URL(req.url);
    if (url.pathname === "/phone" || url.pathname === "/gate") {
      const pair = new WebSocketPair();
      const [client, server] = Object.values(pair);
      if (url.pathname === "/phone") {
        const who = JSON.parse(req.headers.get("x-who"));
        this.ctx.acceptWebSocket(server, ["p", "p:" + who.u]);
        server.serializeAttachment({ k: "p", u: who.u, n: who.n, un: who.un, g: who.g });
        server.send(JSON.stringify({ op: "hi", you: { id: who.u, name: who.n, username: who.un }, gates: this.gateList(who.g) }));
      } else {
        this.ctx.acceptWebSocket(server, ["g"]);
        server.serializeAttachment({ k: "g", id: rand(9), pid: "", name: "", g: [], ver: "" });
      }
      return new Response(null, { status: 101, webSocket: client });
    }
    const cm = url.pathname.match(/^\/clip\/(\d+)$/);
    if (cm && req.method === "PUT") {
      const now = Date.now();
      this.sql.exec("DELETE FROM clip WHERE at < ?", now - CLIP_KEEP_MS);
      this.sql.exec("INSERT OR REPLACE INTO clip (id, ct, data, at) VALUES (?, ?, ?, ?)", cm[1], req.headers.get("content-type"), await req.arrayBuffer(), now);
      return new Response("ok");
    }
    if (cm) {
      const r = this.sql.exec("SELECT ct, data, at FROM clip WHERE id = ?", cm[1]).toArray()[0];
      if (!r || r.at < Date.now() - CLIP_KEEP_MS) return new Response("gone", { status: 404 });
      return new Response(r.data, { headers: { "content-type": r.ct, "cache-control": "no-store" } });
    }
    return new Response("no", { status: 404 });
  }

  gates(skip) { return this.ctx.getWebSockets("g").filter(ws => ws !== skip).map(ws => ({ ws, a: ws.deserializeAttachment() })).filter(x => x.a && x.a.pid); }
  gateList(guilds, skip) {
    const set = new Set(guilds || []);
    return this.gates(skip).filter(x => x.a.g.some(g => set.has(g)))
      .map(x => ({ gate: x.a.id, pid: x.a.pid, name: x.a.name, ver: x.a.ver, guilds: x.a.g.filter(g => set.has(g)) }));
  }
  toPhone(uid, o) {
    const s = JSON.stringify(o);
    for (const ws of this.ctx.getWebSockets("p:" + uid)) try { ws.send(s); } catch { }
  }
  tellPhones(skip) {   // a HauntBot came or went: every phone gets its new list (skip = the one closing now)
    for (const ws of this.ctx.getWebSockets("p")) {
      const a = ws.deserializeAttachment();
      try { ws.send(JSON.stringify({ op: "gates", gates: this.gateList(a.g, skip) })); } catch { }
    }
  }

  async webSocketMessage(ws, raw) {
    if (typeof raw !== "string" || raw.length > MSG_MAX) return;
    let m;
    try { m = JSON.parse(raw); } catch { return; }
    if (!m || typeof m.op !== "string") return;
    const a = ws.deserializeAttachment();
    if (a.k === "p") this.fromPhone(ws, a, m);
    else this.fromGate(ws, a, m);
  }

  fromPhone(ws, a, m) {
    const reply = (o) => { try { ws.send(JSON.stringify(o)); } catch { } };
    if (m.op === "gates") { reply({ op: "gates", gates: this.gateList(a.g) }); return; }
    if (m.op === "evsince") {
      // 1.9.85: the alerts this phone missed while its link was down (only its servers, only what was meant for it)
      const since = Math.max(Number(m.t) || 0, Date.now() - EV_KEEP_MS);
      const mine = new Set(a.g);
      const rows = this.sql.exec("SELECT g, uto, skip, body FROM ev WHERE at > ? ORDER BY n LIMIT 200", since).toArray();
      const out = rows.filter(r => this.evFor(r, a, mine)).map(r => JSON.parse(r.body)).slice(-50);
      reply({ op: "evs", list: out });
      return;
    }
    const guild = String(m.guild || "");
    if (!a.g.includes(guild)) { reply({ op: "err", rid: m.rid, text: "You are not in that server (log in again if you just joined it)." }); return; }
    const targets = this.gates().filter(x => x.a.g.includes(guild) && (!m.gate || x.a.id === m.gate));
    const user = { id: a.u, username: a.un, global_name: a.n };
    if (m.op === "ix") {
      // a slash command, button press or form, shaped like Discord's INTERACTION_CREATE
      const ix = m.ix || {};
      if (![2, 3].includes(ix.type) || typeof ix.data !== "object" || !ix.data) { reply({ op: "err", rid: m.rid, text: "bad request" }); return; }
      const iid = snowflake(), tok = "ph." + rand(30), now = Date.now();
      this.sql.exec("DELETE FROM ix WHERE at < ?", now - IX_KEEP_MS);
      this.sql.exec("INSERT INTO ix (iid, tok, uid, guild, msg, acked, at) VALUES (?, ?, ?, ?, ?, 0, ?)", iid, tok, a.u, guild, String(m.msg || ""), now);
      const d = { id: iid, token: tok, type: ix.type, guild_id: guild, data: ix.data, user };
      if (m.msg) d.message = { id: String(m.msg) };
      const s = JSON.stringify({ op: "ix", d });
      for (const t of targets) try { t.ws.send(s); } catch { }
      reply({ op: "ixs", rid: m.rid, iid, gates: targets.length });
      return;
    }
    if (m.op === "q") {
      // a question every HauntBot of that server answers for its own player (board, prices, pots, host page...)
      const s = JSON.stringify({ op: "q", rid: m.rid, guild, user, q: String(m.q || ""), args: m.args || {} });
      for (const t of targets) try { t.ws.send(s); } catch { }
      reply({ op: "qs", rid: m.rid, gates: targets.length });
    }
  }

  fromGate(ws, a, m) {
    const reply = (o) => { try { ws.send(JSON.stringify(o)); } catch { } };
    if (m.op === "hello") {
      a.pid = String(m.pid || "").slice(0, 40); a.name = String(m.name || "").slice(0, 64); a.ver = String(m.ver || "").slice(0, 20);
      a.g = (Array.isArray(m.guilds) ? m.guilds : []).map(String).filter(g => /^\d{5,25}$/.test(g)).slice(0, 100);
      ws.serializeAttachment(a);
      // the same PC reconnecting (network blip): drop its old socket so it isn't listed twice
      for (const o of this.gates(ws)) if (o.a.pid === a.pid) { try { o.ws.close(4000, "replaced"); } catch { } }
      reply({ op: "welcome", gate: a.id });
      this.tellPhones();
      return;
    }
    if (!a.pid) return;
    const from = { gate: a.id, pid: a.pid, name: a.name };
    if (m.op === "cb") {
      // the first answer to an interaction wins, like Discord (later copies are told "already answered")
      const r = this.sql.exec("SELECT uid, acked, msg FROM ix WHERE iid = ? AND tok = ?", String(m.iid), String(m.tok)).toArray()[0];
      if (!r || r.acked) { reply({ op: "cbr", n: m.n, ok: false }); return; }
      this.sql.exec("UPDATE ix SET acked = 1 WHERE iid = ?", String(m.iid));
      reply({ op: "cbr", n: m.n, ok: true });
      this.toPhone(r.uid, { op: "cb", iid: String(m.iid), msg: r.msg, body: m.body, from });
      return;
    }
    if (m.op === "wh") {
      // a follow-up message or an edit of the first answer
      const r = this.sql.exec("SELECT iid, uid, msg FROM ix WHERE tok = ?", String(m.tok)).toArray()[0];
      if (!r) { reply({ op: "whr", n: m.n, ok: false }); return; }
      const mid = m.followup ? snowflake() : r.iid;
      reply({ op: "whr", n: m.n, ok: true, id: mid });
      this.toPhone(r.uid, { op: "wh", iid: r.iid, msg: r.msg, followup: !!m.followup, mid, body: m.body, from });
      return;
    }
    if (m.op === "ev") {
      // 1.9.85: an alert for the phones of this HauntBot's servers (to = one Discord id only; skip = ids left out)
      const k = String(m.k || "");
      if (!EV_KINDS.includes(k)) return;
      const to = /^\d{5,25}$/.test(String(m.to || "")) ? String(m.to) : "";
      const skip = (Array.isArray(m.skip) ? m.skip : []).map(String).filter(x => /^\d{5,25}$/.test(x)).slice(0, 50);
      const now = Date.now();
      const ev = { op: "ev", k, key: String(m.key || "").slice(0, 120), title: String(m.title || "").slice(0, 120), text: String(m.text || "").slice(0, 400),
                   player: a.name, pid: a.pid, at: now };
      const row = { g: JSON.stringify(a.g), uto: to, skip: JSON.stringify(skip), body: JSON.stringify(ev) };
      this.sql.exec("DELETE FROM ev WHERE at < ?", now - EV_KEEP_MS);
      this.sql.exec("INSERT INTO ev (g, uto, skip, body, at) VALUES (?, ?, ?, ?, ?)", row.g, row.uto, row.skip, row.body, now);
      const s = JSON.stringify(ev);
      for (const p of this.ctx.getWebSockets("p")) {
        const pa = p.deserializeAttachment();
        if (pa && this.evFor(row, pa, new Set(pa.g))) try { p.send(s); } catch { }
      }
      return;
    }
    if (m.op === "qr") {
      if (typeof m.to !== "string") return;
      this.toPhone(m.to, { op: "qr", rid: m.rid, q: m.q, data: m.data, from });
    }
  }

  // an alert row is for a phone when the phone shares a server with that HauntBot, it is the phone's (to) or for
  // everyone, and the phone's user is not in its skip list (the player themself, whoever started the pot)
  evFor(r, pa, mine) {
    if (r.uto && r.uto !== pa.u) return false;
    if (JSON.parse(r.skip || "[]").includes(pa.u)) return false;
    return JSON.parse(r.g || "[]").some(g => mine.has(g));
  }

  async webSocketClose(ws, code) {
    const a = ws.deserializeAttachment();
    try { ws.close(code === 1006 ? 1000 : code, "bye"); } catch { }
    if (a && a.k === "g" && a.pid) this.tellPhones(ws);
  }
  async webSocketError(ws) { await this.webSocketClose(ws, 1011); }
}
