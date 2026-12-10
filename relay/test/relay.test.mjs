// End-to-end test of the relay against `wrangler dev` (port 8787) and a fake Discord API (port 8799).
// Run: npx wrangler dev --port 8787 (with .dev.vars), then: node test/relay.test.mjs
import http from "node:http";
import WebSocket from "ws";
import assert from "node:assert/strict";

const R = "http://127.0.0.1:8787", W = "ws://127.0.0.1:8787";
let pass = 0;
const ok = (c, m) => { assert.ok(c, m); pass++; console.log("ok -", m); };

// fake Discord
const discord = http.createServer((req, res) => {
  let body = "";
  req.on("data", c => body += c);
  req.on("end", () => {
    res.setHeader("content-type", "application/json");
    if (req.url === "/oauth2/token") {
      const p = new URLSearchParams(body);
      if (p.get("code") !== "goodcode" || p.get("client_secret") !== "testsecret") { res.statusCode = 400; return res.end("{}"); }
      return res.end(JSON.stringify({ access_token: "AT" }));
    }
    if (req.headers.authorization !== "Bearer AT") { res.statusCode = 401; return res.end("{}"); }
    if (req.url === "/users/@me") return res.end(JSON.stringify({ id: "222222222222222222", username: "bob", global_name: "Bob" }));
    if (req.url === "/users/@me/guilds") return res.end(JSON.stringify([{ id: "333333333333333333", name: "Home" }, { id: "444444444444444444", name: "Other" }]));
    res.statusCode = 404; res.end("{}");
  });
}).listen(8799, "127.0.0.1");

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

try {
  // 1 login
  const state = "abcdefghijklmnop1234";
  let r = await fetch(R + "/login?state=" + state, { redirect: "manual" });
  ok(r.status === 302 && r.headers.get("location").startsWith("https://discord.com/oauth2/authorize?"), "login redirects to Discord");
  const loc = new URL(r.headers.get("location"));
  ok(loc.searchParams.get("scope") === "identify guilds" && loc.searchParams.get("state") === state, "scopes are identify+guilds only, state kept");
  r = await fetch(R + "/callback?code=badcode&state=" + state, { redirect: "manual" });
  ok(r.headers.get("location").startsWith("hauntcompanion://auth?") && r.headers.get("location").includes("error="), "bad code -> error back to app");
  r = await fetch(R + "/callback?code=goodcode&state=" + state, { redirect: "manual" });
  const back = new URL(r.headers.get("location"));
  const sess = back.searchParams.get("s");
  ok(sess && back.searchParams.get("state") === state, "good code -> session key back to app");
  ok(!r.headers.get("location").includes("AT"), "Discord token not passed to the app");

  // 2 sockets: auth
  await assert.rejects(open(W + "/ws/phone?s=" + sess.slice(0, -3) + "xxx"), /401/); pass++; console.log("ok - forged session refused");
  await assert.rejects(open(W + "/ws/gate", { "x-gate-key": "nope" }), /401/); pass++; console.log("ok - wrong relay key refused");
  const phone = await open(W + "/ws/phone?s=" + sess);
  let hi = await phone.next(o => o.op === "hi");
  ok(hi.you.id === "222222222222222222" && hi.gates.length === 0, "phone hi: who + no gates yet");

  const gate1 = await open(W + "/ws/gate", { "x-gate-key": "test-gate-key" });
  const gate2 = await open(W + "/ws/gate", { "x-gate-key": "test-gate-key" });
  const gateX = await open(W + "/ws/gate", { "x-gate-key": "test-gate-key" });
  gate1.j({ op: "hello", pid: "pid1", name: "Alice", ver: "1.9.80", guilds: ["333333333333333333"] });
  gate2.j({ op: "hello", pid: "pid2", name: "Carl", ver: "1.9.80", guilds: ["333333333333333333"] });
  gateX.j({ op: "hello", pid: "pidx", name: "Stranger", ver: "1.9.80", guilds: ["555555555555555555"] });
  await gate1.next(o => o.op === "welcome"); await gate2.next(o => o.op === "welcome"); await gateX.next(o => o.op === "welcome");
  phone.j({ op: "gates" });
  let g = await phone.next(o => o.op === "gates" && o.gates.length === 2);
  ok(g.gates.map(x => x.name).sort().join() === "Alice,Carl", "phone sees only HauntBots of its own servers");

  // 3 server the phone isn't in
  phone.j({ op: "ix", rid: 1, guild: "555555555555555555", ix: { type: 2, data: { name: "spook" } } });
  ok((await phone.next(o => o.op === "err" && o.rid === 1)).text.includes("not in that server"), "command to a server you're not in refused");

  // 4 interaction fan-out, first callback wins
  phone.j({ op: "ix", rid: 2, guild: "333333333333333333", ix: { type: 2, data: { name: "spook", options: [{ name: "type", value: "flicker" }] } } });
  const ixs = await phone.next(o => o.op === "ixs" && o.rid === 2);
  ok(ixs.gates === 2, "command goes to both HauntBots of the server");
  const a = await gate1.next(o => o.op === "ix"), b = await gate2.next(o => o.op === "ix");
  ok(a.d.id === ixs.iid && a.d.token.startsWith("ph.") && a.d.user.id === "222222222222222222" && a.d.guild_id === "333333333333333333", "interaction carries verified user + guild");
  await assert.rejects(gateX.next(o => o.op === "ix", 500)); pass++; console.log("ok - other server's HauntBot gets nothing");
  gate1.j({ op: "cb", n: 1, iid: a.d.id, tok: a.d.token, body: '{"type":5,"data":{"flags":64}}' });
  gate2.j({ op: "cb", n: 1, iid: b.d.id, tok: b.d.token, body: '{"type":4}' });
  const c1 = await gate1.next(o => o.op === "cbr"), c2 = await gate2.next(o => o.op === "cbr");
  ok(c1.ok === true && c2.ok === false, "first answer wins, second is told no");
  const cb = await phone.next(o => o.op === "cb");
  ok(cb.iid === ixs.iid && cb.from.name === "Alice" && JSON.parse(cb.body).type === 5, "phone gets the first answer, with who sent it");
  gate1.j({ op: "cb", n: 2, iid: a.d.id, tok: "ph.wrong", body: "{}" });
  ok((await gate1.next(o => o.op === "cbr" && o.n === 2)).ok === false, "callback with a wrong token refused");

  // 5 follow-ups and edits
  gate1.j({ op: "wh", n: 3, tok: a.d.token, followup: false, body: { content: "[Alice] Done." } });
  ok((await gate1.next(o => o.op === "whr" && o.n === 3)).ok, "edit accepted");
  let wh = await phone.next(o => o.op === "wh");
  ok(!wh.followup && wh.body.content === "[Alice] Done." && wh.iid === ixs.iid, "phone gets the edit of the first answer");
  gate2.j({ op: "wh", n: 4, tok: b.d.token, followup: true, body: { content: "[Carl] Done." } });
  await gate2.next(o => o.op === "whr" && o.n === 4);
  wh = await phone.next(o => o.op === "wh");
  ok(wh.followup && wh.from.name === "Carl", "phone gets a follow-up from the second HauntBot (everyone)");

  // 6 button press keeps the message id
  phone.j({ op: "ix", rid: 3, guild: "333333333333333333", gate: g.gates.find(x => x.name === "Alice").gate, msg: "m42", ix: { type: 3, data: { custom_id: "pot:abc:0:Alice" } } });
  const ixs3 = await phone.next(o => o.op === "ixs" && o.rid === 3);
  ok(ixs3.gates === 1, "a button press can go to one HauntBot only");
  const p3 = await gate1.next(o => o.op === "ix");
  ok(p3.d.type === 3 && p3.d.message.id === "m42", "button press keeps the message it was on");
  gate1.j({ op: "cb", n: 5, iid: p3.d.id, tok: p3.d.token, body: '{"type":7}' });
  ok((await phone.next(o => o.op === "cb")).msg === "m42", "update answer names the message to replace");

  // 7 questions
  phone.j({ op: "q", rid: 9, guild: "333333333333333333", q: "info", args: { x: 1 } });
  ok((await phone.next(o => o.op === "qs" && o.rid === 9)).gates === 2, "question goes to both");
  const q1 = await gate1.next(o => o.op === "q");
  ok(q1.user.id === "222222222222222222" && q1.q === "info", "question carries the verified user");
  gate1.j({ op: "qr", rid: 9, q: "info", to: q1.user.id, data: { name: "Alice" } });
  const qr = await phone.next(o => o.op === "qr");
  ok(qr.rid === 9 && qr.data.name === "Alice" && qr.from.pid === "pid1", "answer reaches the phone");

  // 8 clip upload + download
  r = await fetch(R + "/clip", { method: "POST", headers: { authorization: "Bearer " + sess, "content-type": "audio/mp4" }, body: new Uint8Array([1, 2, 3, 4]) });
  const clip = await r.json();
  ok(r.status === 200 && clip.url.includes("/clip/"), "clip upload");
  r = await fetch(clip.url.replace(/^https?:\/\/[^/]+/, R));
  ok(r.status === 200 && r.headers.get("content-type") === "audio/mp4" && (await r.arrayBuffer()).byteLength === 4, "clip download with signature");
  r = await fetch(R + "/clip/" + clip.id + "/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA");
  ok(r.status === 404, "clip without the right signature refused");
  r = await fetch(R + "/clip", { method: "POST", headers: { authorization: "Bearer bad", "content-type": "audio/mp4" }, body: new Uint8Array([1]) });
  ok(r.status === 401, "clip upload needs a login");
  r = await fetch(R + "/clip", { method: "POST", headers: { authorization: "Bearer " + sess, "content-type": "text/html" }, body: "<b>" });
  ok(r.status === 415, "clip upload: audio only");

  // 8b alerts (1.9.85)
  gate1.j({ op: "ev", k: "online", key: "on:pid1", title: "Alice is online", text: "Haunt them", skip: ["999999999999999999"] });
  let ev = await phone.next(o => o.op === "ev");
  ok(ev.k === "online" && ev.player === "Alice" && ev.title === "Alice is online", "alert reaches the phone of the same server");
  gate1.j({ op: "ev", k: "team", key: "pot:1", title: "skip me", skip: ["222222222222222222"] });
  gate1.j({ op: "ev", k: "full", key: "full:x", title: "not mine", to: "999999999999999999" });
  gateX.j({ op: "ev", k: "online", key: "on:x", title: "other server" });
  gate1.j({ op: "ev", k: "bogus", title: "unknown kind" });
  gate1.j({ op: "ev", k: "full", key: "full:me", title: "mine", to: "222222222222222222" });
  ev = await phone.next(o => o.op === "ev");
  ok(ev.title === "mine", "skip list, other people's alerts, other servers and unknown kinds are left out");
  phone.j({ op: "evsince", t: 0 });
  const evs = await phone.next(o => o.op === "evs");
  ok(evs.list.map(x => x.title).join("|") === "Alice is online|mine", "catch-up after a dropped link: only this phone's alerts");
  phone.j({ op: "evsince", t: ev.at });
  ok((await phone.next(o => o.op === "evs")).list.length === 0, "catch-up since the last alert: nothing new");

  // 9 gate leaves -> phone told
  gate2.close();
  g = await phone.next(o => o.op === "gates" && o.gates.length === 1, 5000);
  ok(g.gates[0].name === "Alice", "phone told when a HauntBot goes away");

  // 10 keepalive auto-response
  phone.send('{"op":"ping"}');
  ok((await phone.next(o => o.op === "pong")).op === "pong", "ping answered");

  console.log("\nALL " + pass + " PASSED");
  for (const s of [phone, gate1, gateX]) s.close();
} catch (e) { console.error("FAIL", e); process.exitCode = 1; }
finally { discord.close(); setTimeout(() => process.exit(), 200); }
