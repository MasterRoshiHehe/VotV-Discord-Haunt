// End-to-end: phone (this script) -> relay (wrangler dev) -> HauntBot phone gate (mono /tmp/gt.exe, fake game).
import http from "node:http";
import fs from "node:fs";
import WebSocket from "ws";
import assert from "node:assert/strict";
const R = "http://127.0.0.1:8787", W = "ws://127.0.0.1:8787", GID = "333333333333333333";
let pass = 0;
const ok = (c, m) => { assert.ok(c, m); pass++; console.log("ok -", m); };
const users = { goodcode: { id: "222222222222222222", username: "bob", global_name: "Bob" }, evecode: { id: "666666666666666666", username: "eve", global_name: "Eve" } };
let lastCode = null;
const discord = http.createServer((req, res) => {
  let body = ""; req.on("data", c => body += c);
  req.on("end", () => {
    res.setHeader("content-type", "application/json");
    if (req.url === "/oauth2/token") { lastCode = new URLSearchParams(body).get("code"); return res.end(JSON.stringify({ access_token: "AT_" + lastCode })); }
    const code = (req.headers.authorization || "").replace("Bearer AT_", "");
    if (req.url === "/users/@me") return res.end(JSON.stringify(users[code]));
    if (req.url === "/users/@me/guilds") return res.end(JSON.stringify([{ id: GID, name: "Home" }]));
    res.statusCode = 404; res.end("{}");
  });
}).listen(8799, "127.0.0.1");
async function login(code) {
  const r = await fetch(R + "/callback?code=" + code + "&state=abcdefghijklmnop1234", { redirect: "manual" });
  return new URL(r.headers.get("location")).searchParams.get("s");
}
function open(url, headers) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(url, { headers });
    const q = [], waiters = [];
    ws.on("message", m => { const o = JSON.parse(m.toString()); const w = waiters.findIndex(x => x.f(o)); if (w >= 0) waiters.splice(w, 1)[0].r(o); else q.push(o); });
    ws.next = (f = () => true, ms = 3000) => new Promise((r, j) => {
      const i = q.findIndex(f); if (i >= 0) return r(q.splice(i, 1)[0]);
      const t = setTimeout(() => j(new Error("timeout waiting")), ms);
      waiters.push({ f, r: o => { clearTimeout(t); r(o); } });
    });
    ws.j = o => ws.send(JSON.stringify(o));
    ws.on("open", () => resolve(ws));
    ws.on("unexpected-response", (req, res) => reject(new Error("HTTP " + res.statusCode)));
    ws.on("error", reject);
  });
}


let rid = 100;
async function ix(ph, data, type = 2, extra = {}) {
  const r = ++rid;
  ph.j({ op: "ix", rid: r, guild: GID, ix: { type, data }, ...extra });
  const s = await ph.next(o => o.op === "ixs" && o.rid === r);
  return s.iid;
}
async function q(ph, q, args = {}) { const r = ++rid; ph.j({ op: "q", rid: r, guild: GID, q, args }); return (await ph.next(o => o.op === "qr" && o.rid === r, 8000)).data; }
const content = b => { const o = typeof b === "string" ? JSON.parse(b) : b; return (o.data ? o.data.content : o.content) || ""; };
try {
  const bob = await open(W + "/ws/phone?s=" + await login("goodcode"));
  const hi = await bob.next(o => o.op === "hi");
  ok(hi.gates.some(g => g.name === "Alice" && g.pid), "Bob's app sees Alice's HauntBot");

  const info = await q(bob, "info");
  ok(info.name === "Alice" && info.running && info.game && info.tiers.t.length > 3 && info.email_from.length === 10, "info: name, running, game, price tiers, email senders");
  ok(info.base && info.base.flicker > 0 && info.pooled.includes("lockdown"), "info: base prices + pool-only list");

  let iid = await ix(bob, { name: "spook", options: [{ name: "type", value: "flicker" }, { name: "player", value: "Alice" }] });
  let cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(JSON.parse(cb.body).type === 5, "spook: deferred answer first (like Discord) " + cb.body);
  let wh = await bob.next(o => o.op === "wh" && o.iid === iid, 8000);
  ok(content(wh.body).includes("[Alice] Done: flicker happened") && content(wh.body).includes("Spook Points now 7/10"), "spook: the game's answer arrives: " + content(wh.body));
  const seen = fs.readFileSync("/tmp/gthome/.local/share/VotV/game_seen.txt", "utf8");
  ok(/fx flicker from=discord:Bob#222222222222222222 srv=333333333333333333:Home id=\d+/.test(seen), "game got the scare from Bob's Discord wallet");

  iid = await ix(bob, { name: "spook", options: [{ name: "type", value: "nosuchscare" }, { name: "player", value: "Alice" }] });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("No scare called"), "unknown scare refused");

  await new Promise(r => setTimeout(r, 10500));   // per-friend cooldown 10 s
  iid = await ix(bob, { name: "spook", options: [{ name: "type", value: "knock" }, { name: "player", value: "Alice" }, { name: "delay", value: "30s" }] });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("Waiting: it happens in 30 s"), "delay: waits");
  let st = await q(bob, "status");
  ok(/waiting|Waiting/.test(st.text), "status shows a waiting scare");
  iid = await ix(bob, { name: "haunt-cancel" });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("Cancelled 1 waiting scare"), "cancel waiting");

  const eve = await open(W + "/ws/phone?s=" + await login("evecode"));
  await eve.next(o => o.op === "hi");
  iid = await ix(eve, { name: "spook", options: [{ name: "type", value: "flicker" }, { name: "player", value: "Alice" }] });
  cb = await eve.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("role"), "no Haunter role: refused (" + content(cb.body) + ")");
  iid = await ix(eve, { name: "haunt-panic", options: [{ name: "player", value: "Alice" }] });
  cb = await eve.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("Only admins"), "PANIC: only home-server admins");

  // pot + button
  await new Promise(r => setTimeout(r, 10500));
  iid = await ix(bob, { name: "haunt-pot", options: [{ name: "type", value: "chase" }, { name: "player", value: "Alice" }] });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  const potMsg = JSON.parse(cb.body).data;
  ok(content(cb.body).includes("Fear pot") && potMsg.components[0].components.length >= 2, "pot opened, with buttons");
  const pots = await q(bob, "pots");
  ok(pots.pots.length === 1 && pots.pots[0].opts[0].id === "chase" && pots.pots[0].starter, "pots list for the app");
  const plus = potMsg.components[0].components[0].custom_id;
  iid = await ix(bob, { custom_id: plus, component_type: 2 }, 3, { msg: "potcard" });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(JSON.parse(cb.body).type === 7 && cb.msg === "potcard" && content(cb.body).includes("Bob 1"), "+1 point updates the pot card");

  // help, iam, notify
  const help = await q(bob, "help", { page: "1" });
  ok(help.page === 1 && help.titles.length === 7 && help.text.length > 50, "how-to page");
  iid = await ix(bob, { name: "haunt-notify", options: [{ name: "on", value: true }] });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("DM"), "pot alerts on");

  // pairing + your PC page
  const none = q(bob, "host");
  await assert.rejects(Promise.race([none, new Promise((_, j) => setTimeout(() => j(new Error("no answer")), 1500))])); pass++; console.log("ok - your PC page: no answer before pairing");
  fs.writeFileSync("/tmp/gt_newcode", "1");
  await new Promise(r => setTimeout(r, 800));
  const code = fs.readFileSync("/tmp/gt_code", "utf8").trim();
  let pr = await q(eve, "pair", { code: "000000" });
  ok(pr.ok === false, "wrong pairing code refused");
  pr = await q(bob, "pair", { code });
  ok(pr.ok === true, "pairing with the code shown on the PC");
  const host = await q(bob, "host");
  ok(host.servers.length === 1 && host.servers[0].name === "Home" && host.recent.some(x => x.name === "Bob"), "your PC page: servers + friends who tried");
  let hd = await q(bob, "hostdo", { a: "block", key: "u666666666666666666", name: "Eve" });
  ok(hd.host.blocks.some(b => b.name === "Eve"), "block a friend from the phone");
  await new Promise(r => setTimeout(r, 10500));
  iid = await ix(eve, { name: "spook", options: [{ name: "type", value: "flicker" }, { name: "player", value: "Alice" }] });
  cb = await eve.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("can't haunt"), "blocked friend refused");
  hd = await q(bob, "hostdo", { a: "unblock", key: "u666666666666666666" });
  ok(!hd.host.blocks.length, "unblock");
  const log = await q(bob, "log", { since: "0" });
  ok(log.lines.length > 0, "window log for the app (" + log.lines.length + " lines)");
  const live = await q(bob, "live", { since: "0" });
  ok(Array.isArray(live.lines), "live log for the app");
  hd = await q(bob, "hostdo", { a: "stop" });
  ok(hd.host.running === false, "Stop from the phone");
  iid = await ix(bob, { name: "spook", options: [{ name: "type", value: "flicker" }, { name: "player", value: "Alice" }] });
  cb = await bob.next(o => o.op === "cb" && o.iid === iid, 8000);
  ok(content(cb.body).includes("stopped"), "stopped HauntBot says so");

  console.log("\nALL " + pass + " PASSED");
  bob.close(); eve.close();
} catch (e) { console.error("FAIL", e); process.exitCode = 1; }
finally { discord.close(); setTimeout(() => process.exit(), 200); }
