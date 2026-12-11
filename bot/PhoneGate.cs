// HauntBot phone gate (Haunt Companion app for Android). Built together with HauntBot.cs (scripts\build-bot.ps1).
//
// Off by default. With "Phone app" ticked (button "Phone app" in the HauntBot window), HauntBot keeps ONE outgoing
// WebSocket to the relay address you entered (a small Cloudflare Worker, see relay/README.md), logged in with the
// relay key. Nothing else is opened: no port on this PC, no token sent anywhere.
//
// What comes in:
//  - "ix": a friend pressed something in the app. It is shaped exactly like Discord's INTERACTION_CREATE (a slash
//    command, a button press) and goes through OnInteraction like a Discord command: the same role check, blocks,
//    server modes, Spook Points wallet ("discord:<name>#<id>", the friend's own Discord wallet), cooldowns, delays,
//    pots, votes, rituals. Who the friend is comes from the relay (their Discord login); their roles and admin rights
//    are read here from Discord with the bot token, never taken from the relay.
//    Answers that would go to Discord's interaction endpoints (callback, follow-up, edit) go back to the relay
//    instead (Http() hands every URL with a "ph." token to PhRoute).
//  - "q": a question the app asks every HauntBot of the server (player board, prices, pots, rituals, how-to pages,
//    soundboard list, play a soundboard sound) and, only for a phone paired with a code shown in this PC's window,
//    the "your PC" page (connection, servers and blocks, settings, logs, updates, bug report).
// No spoilers: the phone gets what /haunt-status and the player board already show; logs follow "No spoilers".
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Net.WebSockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

static partial class HauntBot
{
    static readonly string PhoneFile = Path.Combine(Dir, "haunt_phone.txt");
    internal static bool PhoneOn = false;
    internal static string PhoneRelay = "", PhoneKey = "";
    static string phoneGuilds = "";                        // last known server ids (so the app finds this PC while HauntBot is stopped)
    static readonly Dictionary<string, string> phoneOwners = new Dictionary<string, string>();   // Discord id -> name, paired phones (your PC page)
    internal static string PhoneCode = "";
    static DateTime phoneCodeUntil = DateTime.MinValue;
    static int phoneCodeMiss = 0;
    internal static string PhoneState = "Off";
    static ClientWebSocket phoneWs;
    static int phoneGen = 0, phoneN = 0;
    static readonly SemaphoreSlim phoneSend = new SemaphoreSlim(1, 1);
    static readonly Dictionary<int, KeyValuePair<ManualResetEvent, Dictionary<string, object>>> phoneWait = new Dictionary<int, KeyValuePair<ManualResetEvent, Dictionary<string, object>>>();
    static string phoneHello = "";
    static bool phoneBooted = false;
    static string lastState = "";
    internal static event Action PhoneChanged;

    // ---------------------------------------------------------------- settings (own file: SaveConfig rewrites haunt_discord.txt)
    static void PhoneLoad()
    {
        try
        {
            foreach (var raw in File.ReadAllLines(PhoneFile))
            {
                int eq = raw.IndexOf('=');
                if (eq < 1 || raw.StartsWith("#")) continue;
                string k = raw.Substring(0, eq).Trim(), v = raw.Substring(eq + 1).Trim();
                if (k == "phone") PhoneOn = v == "1";
                else if (k == "relay") PhoneRelay = v;
                else if (k == "relay_key") PhoneKey = v;
                else if (k == "guilds") phoneGuilds = v;
                else if (k == "owner") { int bar = v.IndexOf('|'); string id = bar < 0 ? v : v.Substring(0, bar); if (id.All(char.IsDigit) && id.Length > 4) phoneOwners[id] = bar < 0 ? "" : v.Substring(bar + 1); }
            }
        }
        catch { }
    }
    internal static void PhoneSave()
    {
        var sb = new StringBuilder("# HauntBot phone app link. Keep this file private: relay_key lets a HauntBot join your relay.\r\n");
        sb.Append("# phone=1: connect to the relay below so the Haunt Companion app can reach this HauntBot (off = no connection)\r\n");
        sb.Append("phone=" + (PhoneOn ? 1 : 0) + "\r\nrelay=" + PhoneRelay + "\r\nrelay_key=" + PhoneKey + "\r\nguilds=" + phoneGuilds + "\r\n");
        sb.Append("# owner=<Discord id>|<name>: phones paired with the code in the window; they can use the 'Your PC' page\r\n");
        lock (phoneOwners) foreach (var kv in phoneOwners) sb.Append("owner=" + kv.Key + "|" + kv.Value.Replace("\r", " ").Replace("\n", " ") + "\r\n");
        try { lock (fileLock) File.WriteAllText(PhoneFile, sb.ToString()); } catch (Exception e) { Log("Could not save the phone app settings: " + e.Message); }
    }
    internal static List<KeyValuePair<string, string>> PhoneOwners() { lock (phoneOwners) return phoneOwners.ToList(); }
    internal static void PhoneUnpair(string id) { lock (phoneOwners) phoneOwners.Remove(id); PhoneSave(); Log("Phone app: removed the pairing of " + id + "."); PhoneEvent(); }
    internal static string PhoneNewCode()
    {
        var b = new byte[4];
        using (var r = System.Security.Cryptography.RandomNumberGenerator.Create()) r.GetBytes(b);
        PhoneCode = ((BitConverter.ToUInt32(b, 0) % 900000) + 100000).ToString();
        phoneCodeUntil = DateTime.UtcNow.AddMinutes(10);
        phoneCodeMiss = 0;
        return PhoneCode;
    }
    static void PhoneEvent() { var h = PhoneChanged; if (h != null) try { h(); } catch { } }
    static void PhoneSay(string s) { if (PhoneState != s) { PhoneState = s; PhoneEvent(); } }

    // Called once by the window. Starts the link if it is switched on, and keeps the logs the app can show.
    internal static void PhoneBoot()
    {
        if (phoneBooted) return;
        phoneBooted = true;
        PhoneLoad();
        LogLine += l => PhoneRing(phoneLog, "", l, false);
        LiveLine += (src, l, sp) => PhoneRing(phoneLive, src, l, sp);
        StateChanged += s => lastState = s;
        if (PhoneOn) PhoneStart();
        new Thread(PhAlertLoop) { IsBackground = true, Name = "phone alerts" }.Start();   // 1.9.85 PhoneAlerts.cs
    }
    internal static void PhoneApply()
    {
        PhoneSave();
        PhoneStop();
        if (PhoneOn) PhoneStart(); else PhoneSay("Off");
    }
    static bool RelayOk(string u)
    {
        Uri x;
        return Uri.TryCreate(u, UriKind.Absolute, out x) && (x.Scheme == "https" || (x.Scheme == "http" && (x.Host == "127.0.0.1" || x.Host == "localhost")));
    }
    static void PhoneStart()
    {
        if (!RelayOk(PhoneRelay) || PhoneKey == "") { PhoneSay("Not connected: enter the relay address and the relay key."); return; }
        int gen = Interlocked.Increment(ref phoneGen);
        new Thread(() => PhoneLoop(gen)) { IsBackground = true, Name = "phone link" }.Start();
    }
    static void PhoneStop()
    {
        Interlocked.Increment(ref phoneGen);
        var ws = phoneWs;
        if (ws != null) try { ws.Abort(); } catch { }
    }

    static void PhoneLoop(int gen)
    {
        int wait = 5;
        while (gen == phoneGen && PhoneOn)
        {
            try
            {
                PhoneSay("Connecting to the relay...");
                PhoneRun(gen).Wait();
                wait = 5;
            }
            catch (Exception e)
            {
                Exception x = e is AggregateException ? e.GetBaseException() : e;
                if (gen != phoneGen) return;
                string why = x.Message.Contains("401") ? "the relay key is wrong" : x.Message;
                PhoneSay("Not connected (" + why + "), trying again in " + wait + " s.");
                Log("Phone app link: " + why + ". Trying again in " + wait + " s.");
            }
            for (int i = 0; i < wait * 10 && gen == phoneGen; i++) Thread.Sleep(100);
            wait = Math.Min(60, wait * 2);
        }
    }

    static async Task PhoneRun(int gen)
    {
        var ws = new ClientWebSocket();
        ws.Options.SetRequestHeader("x-gate-key", PhoneKey);
        ws.Options.KeepAliveInterval = TimeSpan.FromSeconds(30);
        string u = PhoneRelay.TrimEnd('/');
        u = (u.StartsWith("https://") ? "wss://" + u.Substring(8) : "ws://" + u.Substring(7)) + "/ws/gate";
        using (var cts = new CancellationTokenSource(TimeSpan.FromSeconds(20))) await ws.ConnectAsync(new Uri(u), cts.Token);
        phoneWs = ws;
        phoneHello = "";
        try
        {
            PhoneHello();
            Log("Phone app link: connected to " + new Uri(PhoneRelay).Host + ".");
            var pinger = new Thread(() =>
            {
                int t = 0;
                while (gen == phoneGen && ws.State == WebSocketState.Open)
                {
                    Thread.Sleep(1000);
                    if (++t % 5 == 0) PhoneHello();                       // servers or name changed
                    if (t % 30 == 0) PhoneSendRaw("{\"op\":\"ping\"}");   // answered by the relay without waking it
                }
            }) { IsBackground = true, Name = "phone ping" };
            pinger.Start();
            var buf = new byte[65536];
            while (gen == phoneGen && ws.State == WebSocketState.Open)
            {
                var ms = new MemoryStream();
                WebSocketReceiveResult r;
                do
                {
                    r = await ws.ReceiveAsync(new ArraySegment<byte>(buf), CancellationToken.None);
                    if (r.MessageType == WebSocketMessageType.Close) throw new Exception("the relay closed the link");
                    ms.Write(buf, 0, r.Count);
                    if (ms.Length > 4 * 1024 * 1024) throw new Exception("message too big");
                } while (!r.EndOfMessage);
                string txt = Encoding.UTF8.GetString(ms.ToArray());
                ThreadPool.QueueUserWorkItem(_ => { try { PhoneOnMessage(txt); } catch (Exception e) { Log("Phone app: " + e.Message); } });
            }
        }
        finally
        {
            if (phoneWs == ws) phoneWs = null;
            lock (phoneWait) foreach (var w in phoneWait.Values) w.Key.Set();
            try { ws.Dispose(); } catch { }
        }
    }

    static List<string> PhoneGuildIds()
    {
        List<string> g;
        lock (guildNames) g = guildNames.Keys.ToList();
        if (g.Count > 0)
        {
            string s = string.Join(",", g.OrderBy(x => x));
            if (s != phoneGuilds) { phoneGuilds = s; PhoneSave(); }
            return g;
        }
        return phoneGuilds.Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries).ToList();
    }
    static void PhoneHello()
    {
        var o = new Dictionary<string, object> { { "op", "hello" }, { "pid", PlayerId }, { "name", Me }, { "ver", Version }, { "guilds", PhoneGuildIds().ToArray() } };
        string s = Json.Serialize(o);
        if (s == phoneHello) return;
        if (PhoneSendRaw(s))
        {
            phoneHello = s;
            PhoneSay("Connected to " + new Uri(PhoneRelay).Host + " as " + Me + " (" + PhoneGuildIds().Count + " server" + (PhoneGuildIds().Count == 1 ? "" : "s") + ").");
        }
    }
    static bool PhoneSendRaw(string s)
    {
        var ws = phoneWs;
        if (ws == null || ws.State != WebSocketState.Open) return false;
        phoneSend.Wait();
        try { ws.SendAsync(new ArraySegment<byte>(Encoding.UTF8.GetBytes(s)), WebSocketMessageType.Text, true, CancellationToken.None).Wait(10000); return true; }
        catch { return false; }
        finally { phoneSend.Release(); }
    }
    static Dictionary<string, object> PhoneAsk(Dictionary<string, object> o, int ms)
    {
        int n = Interlocked.Increment(ref phoneN);
        o["n"] = n;
        var ev = new ManualResetEvent(false);
        lock (phoneWait) phoneWait[n] = new KeyValuePair<ManualResetEvent, Dictionary<string, object>>(ev, null);
        try
        {
            if (!PhoneSendRaw(Json.Serialize(o))) return null;
            ev.WaitOne(ms);
            lock (phoneWait) return phoneWait[n].Value;
        }
        finally { lock (phoneWait) phoneWait.Remove(n); }
    }

    // Http() sends every URL with a phone token here: /interactions/<id>/ph.x/callback, /webhooks/<app>/ph.x[/messages/@original]
    internal static bool PhoneUrl(string url) { return url != null && url.IndexOf("/ph.", StringComparison.Ordinal) > 0; }
    static string PhRoute(string method, string url, string body)
    {
        int i = url.IndexOf("/interactions/", StringComparison.Ordinal);
        if (i >= 0)
        {
            var p = url.Substring(i + 14).Split('/');   // id, token, "callback"
            var r = PhoneAsk(new Dictionary<string, object> { { "op", "cb" }, { "iid", p[0] }, { "tok", p[1] }, { "body", body } }, 8000);
            if (r == null || !(r.ContainsKey("ok") && r["ok"] is bool && (bool)r["ok"])) throw new Exception("interaction reply: already answered");
            return "";
        }
        i = url.IndexOf("/webhooks/", StringComparison.Ordinal);
        if (i >= 0)
        {
            var p = url.Substring(i + 10).Split('/');   // app, token, [messages, @original]
            bool followup = method == "POST" && p.Length == 2;
            var r = PhoneAsk(new Dictionary<string, object> { { "op", "wh" }, { "tok", p[1] }, { "followup", followup }, { "body", body } }, 8000);
            if (r == null || !(r.ContainsKey("ok") && r["ok"] is bool && (bool)r["ok"])) throw new Exception("reply edit: the app's request is gone");
            return Json.Serialize(new Dictionary<string, object> { { "id", Str(r, "id") ?? "0" } });
        }
        throw new Exception("phone link: unknown address");
    }

    static void PhoneOnMessage(string txt)
    {
        var m = Json.DeserializeObject(txt) as Dictionary<string, object>;
        if (m == null) return;
        string op = Str(m, "op");
        if (op == "cbr" || op == "whr")
        {
            int n; if (!int.TryParse(Str(m, "n"), out n)) return;
            lock (phoneWait)
            {
                KeyValuePair<ManualResetEvent, Dictionary<string, object>> w;
                if (phoneWait.TryGetValue(n, out w)) { phoneWait[n] = new KeyValuePair<ManualResetEvent, Dictionary<string, object>>(w.Key, m); w.Key.Set(); }
            }
            return;
        }
        if (op == "ix") { PhoneIx(m["d"] as Dictionary<string, object>); return; }
        if (op == "q") { PhoneQuestion(m); return; }
    }

    // ---------------------------------------------------------------- a friend's button or command
    static readonly Dictionary<string, KeyValuePair<Dictionary<string, object>, DateTime>> phMembers = new Dictionary<string, KeyValuePair<Dictionary<string, object>, DateTime>>();
    static readonly Dictionary<string, KeyValuePair<object, DateTime>> phGuild = new Dictionary<string, KeyValuePair<object, DateTime>>();
    static object PhCached(string key, int secs, Func<object> get)
    {
        KeyValuePair<object, DateTime> c;
        lock (phGuild) if (phGuild.TryGetValue(key, out c) && (DateTime.UtcNow - c.Value).TotalSeconds < secs) return c.Key;
        object v = get();
        lock (phGuild) phGuild[key] = new KeyValuePair<object, DateTime>(v, DateTime.UtcNow);
        return v;
    }
    // The friend's member object as Discord would put it in an interaction: roles, nick and the computed permissions
    // (owner = everything; else @everyone + their roles). Null = not in that server.
    static Dictionary<string, object> PhMember(string gid, Dictionary<string, object> user)
    {
        string uid = Str(user, "id"), key = gid + "/" + uid;
        KeyValuePair<Dictionary<string, object>, DateTime> c;
        lock (phMembers) if (phMembers.TryGetValue(key, out c) && (DateTime.UtcNow - c.Value).TotalSeconds < 60) return c.Key;
        Dictionary<string, object> m;
        try { m = Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid + "/members/" + uid, null, true)) as Dictionary<string, object>; }
        catch (Exception e) { if (e.Message.Contains("HTTP 404")) m = null; else throw; }
        Dictionary<string, object> member = null;
        if (m != null)
        {
            var g = PhCached("g" + gid, 300, () => Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid, null, true))) as Dictionary<string, object>;
            var roles = PhCached("r" + gid, 120, () => Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid + "/roles", null, true))) as object[];
            var mine = new HashSet<string>(((m["roles"] as object[]) ?? new object[0]).Select(x => x.ToString()));
            ulong perm = 0;
            foreach (var r in (roles ?? new object[0]).OfType<Dictionary<string, object>>())
            {
                string rid = Str(r, "id");
                if (rid == gid || mine.Contains(rid)) { ulong p; if (ulong.TryParse(Str(r, "permissions"), out p)) perm |= p; }
            }
            if (Str(g, "owner_id") == uid) perm = ulong.MaxValue;
            if ((perm & 0x8UL) != 0) perm = ulong.MaxValue;
            member = new Dictionary<string, object> { { "user", user }, { "roles", m["roles"] }, { "nick", m.ContainsKey("nick") ? m["nick"] : null }, { "permissions", perm.ToString() } };
        }
        lock (phMembers) phMembers[key] = new KeyValuePair<Dictionary<string, object>, DateTime>(member, DateTime.UtcNow);
        return member;
    }

    static void PhoneIx(Dictionary<string, object> d)
    {
        if (d == null) return;
        string id = Str(d, "id"), tok = Str(d, "token"), gid = Str(d, "guild_id");
        var user = d["user"] as Dictionary<string, object>;
        if (tok == null || !tok.StartsWith("ph.") || user == null) return;
        if (!running)
        {
            // stopped: like Discord, this PC isn't listening. Say so only if the command is for this player.
            var data0 = d["data"] as Dictionary<string, object>;
            string target0 = data0 != null ? Opt(data0, "player") : null;
            if (target0 != null && PlayerName != "" && target0.Equals(PlayerName, StringComparison.OrdinalIgnoreCase))
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", Tag("HauntBot is stopped on " + Me + "'s PC right now.") } } } }));
            return;
        }
        Dictionary<string, object> member;
        try { member = PhMember(gid, user); }
        catch (Exception e) { Log("Phone app: could not read a friend's roles from Discord (" + e.Message + ")."); return; }
        if (member == null)
        {
            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", "You are not in that Discord server (any more)." } } } }));
            return;
        }
        {
            // a friend without a phone link of their own: this PC passes the scare on through #haunt-bus, like its Player board
            var dv = d["data"] as Dictionary<string, object>;
            string vt = dv != null && dv.ContainsKey("phone_via") ? Opt(dv, "player") : null;
            if (vt != null && !ForMe(vt)) { PhForward(id, tok, gid, user, dv, vt); return; }
        }
        d.Remove("user");
        member = new Dictionary<string, object>(member);
        member["user"] = user;   // the name and id the relay got from the friend's Discord login
        d["member"] = member;
        // voice clips: the app uploads the clip to the relay and names it here like a Discord attachment
        var data = d["data"] as Dictionary<string, object>;
        if (data != null && Str(data, "name") == "voice" && data.ContainsKey("phone_clip"))
        {
            var pc = data["phone_clip"] as Dictionary<string, object>;
            string url = Str(pc, "url") ?? "";
            Uri cu;
            if (!Uri.TryCreate(url, UriKind.Absolute, out cu) || !RelayOk(PhoneRelay) || cu.Host != new Uri(PhoneRelay).Host || !cu.AbsolutePath.StartsWith("/clip/")) return;   // only clips from our own relay
            string aid = "ph" + (Str(pc, "id") ?? "0");
            data["resolved"] = new Dictionary<string, object> { { "attachments", new Dictionary<string, object> { { aid, new Dictionary<string, object> {
                { "id", aid }, { "url", url }, { "content_type", Str(pc, "content_type") ?? "audio/mp4" }, { "size", Str(pc, "size") ?? "0" } } } } } };
            var opts = ((data.ContainsKey("options") ? data["options"] as object[] : null) ?? new object[0]).ToList();
            opts.Add(new Dictionary<string, object> { { "name", "clip" }, { "value", aid } });
            data["options"] = opts.ToArray();
        }
        OnInteraction(d);
    }

    // ---------------------------------------------------------------- questions from the app
    static void PhoneAnswer(Dictionary<string, object> q, object data)
    {
        var user = q["user"] as Dictionary<string, object>;
        PhoneSendRaw(Json.Serialize(new Dictionary<string, object> { { "op", "qr" }, { "rid", q["rid"] }, { "q", Str(q, "q") }, { "to", Str(user, "id") }, { "data", data } }));
    }
    static bool PhOwner(string uid) { lock (phoneOwners) return uid != null && phoneOwners.ContainsKey(uid); }

    static void PhoneQuestion(Dictionary<string, object> q)
    {
        var user = q["user"] as Dictionary<string, object>;
        string uid = Str(user, "id"), gid = Str(q, "guild"), what = Str(q, "q") ?? "";
        var args = q.ContainsKey("args") ? q["args"] as Dictionary<string, object> : null;
        if (args == null) args = new Dictionary<string, object>();
        if (uid == null || !uid.All(char.IsDigit)) return;
        string via = Str(args, "via");   // a friend reached through this PC's #haunt-bus (no phone link of their own)
        if (via != null && (what == "info" || what == "status"))
        {
            var r = PhVia(via);
            if (r == null) return;
            if (what == "info") PhoneAnswer(q, PhViaInfo(r));
            else PhoneAnswer(q, new Dictionary<string, object> { { "text", HauntForm.RemoteText(r, "u" + uid) } });
            return;
        }
        if (what == "info") PhoneAnswer(q, PhInfo(uid));
        else if (what == "status") PhoneAnswer(q, new Dictionary<string, object> { { "text", PhOwner(uid) && Str(args, "self") == "1" ? StatusText() : StatusText("u" + uid) } });
        else if (what == "pots") PhoneAnswer(q, PhPots(uid));
        else if (what == "help")
        {
            int k = HauntHelp.Page(Str(args, "page"));
            PhoneAnswer(q, new Dictionary<string, object> { { "page", k }, { "titles", HauntHelp.Titles }, { "text", HauntHelp.Plain(k).Replace("\r\n", "\n") } });
        }
        else if (what == "sounds") PhoneAnswer(q, PhSounds(gid));
        else if (what == "sb") PhoneAnswer(q, PhSoundboard(gid, user, args));
        else if (what == "pair")
        {
            string code = Str(args, "code") ?? "";
            if (PhoneCode == "" || DateTime.UtcNow >= phoneCodeUntil) return;   // no code shown on this PC: another PC answers
            bool ok = code.Trim() == PhoneCode;
            if (!ok && ++phoneCodeMiss >= 5) { PhoneCode = ""; PhoneEvent(); Log("Phone app: 5 wrong pairing codes, the code is cancelled. Show a new one to pair."); }
            if (ok)
            {
                lock (phoneOwners) phoneOwners[uid] = Str(user, "global_name") ?? Str(user, "username") ?? "";
                PhoneCode = ""; phoneCodeMiss = 0; PhoneSave(); PhoneEvent();
                Log("Phone app: " + (Str(user, "global_name") ?? Str(user, "username")) + "'s phone is now paired with this PC (Your PC page).");
            }
            PhoneAnswer(q, new Dictionary<string, object> { { "ok", ok }, { "text", ok ? "Paired with " + Me + "'s PC." : "Wrong code." } });
        }
        else if (what == "host" || what == "hostdo" || what == "log" || what == "live")
        {
            if (!PhOwner(uid)) return;   // only phones paired in this PC's window
            if (what == "host") PhoneAnswer(q, PhHost());
            else if (what == "log") PhoneAnswer(q, PhLog(phoneLog, args, false));
            else if (what == "live") { PhGameTail(); PhoneAnswer(q, PhLog(phoneLive, args, true)); }
            else PhoneAnswer(q, PhHostDo(args, Str(user, "global_name") ?? Str(user, "username") ?? "phone"));
        }
    }

    static Dictionary<string, object> PhTier(List<KeyValuePair<int, List<string[]>>> tiers)
    {
        return new Dictionary<string, object> { { "t", tiers.Select(t => (object)new Dictionary<string, object> { { "price", t.Key },
            { "items", t.Value.Select(x => (object)new object[] { x[0], x[1] }).ToArray() } }).ToArray() } };
    }
    static Dictionary<string, object> PhInfo(string uid)
    {
        long age;
        var m = ReadStatus(out age);
        bool game = age <= 15;
        int vs = 10; if (m.ContainsKey("voice_seconds")) int.TryParse(m["voice_seconds"], out vs);
        return new Dictionary<string, object> {
            { "pid", PlayerId }, { "name", Me }, { "player", PlayerName }, { "multi", Multi }, { "ver", Version }, { "running", running }, { "state", lastState },
            { "game", game }, { "enabled", game && m.ContainsKey("enabled") && m["enabled"] == "1" }, { "allow_discord", !(m.ContainsKey("allow_discord") && m["allow_discord"] == "0") },
            { "modver", m.ContainsKey("version") ? m["version"] : "" },
            { "me", IsMe(uid) }, { "owner", PhOwner(uid) }, { "notify", KvFile(NotifyFile, null, null).ContainsKey(uid) },
            { "role", roleName }, { "max_delay", maxDelay }, { "per_friend", perFriend }, { "cooldown", cooldown }, { "skip_max", SkipMax() }, { "voice_seconds", vs }, { "clip_mb", maxClipMb },
            { "email_from", EmailFrom }, { "help", HauntHelp.Titles }, { "pooled", Pooled }, { "no_pot", NoPot }, { "new", NewSpooks.Keys.ToArray() },
            { "tiers", PhTier(BoardTiers(null, true)) }, { "base_tiers", PhTier(BoardTiers(null, false)) },
            { "base", BoardBasePrices(null).ToDictionary(kv => kv.Key, kv => (object)kv.Value) },
            { "others", OnlinePlayers().Where(r => !IsMine(r)).Select(r => (object)r.Name).ToArray() },
            { "bot", BotName ?? "" } };
    }

    static Dictionary<string, object> PhPots(string uid)
    {
        var list = new List<object>();
        if (IsMe(uid)) return new Dictionary<string, object> { { "pots", list.ToArray() }, { "rituals", new object[0] }, { "own", true } };   // never the player's own pots
        long a;
        var st = ReadStatus(out a);
        List<Pot> open;
        lock (pots) open = pots.Values.Where(p => !p.Done).ToList();
        foreach (var p in open)
            lock (p)
            {
                string key = "u" + uid;
                list.Add(new Dictionary<string, object> { { "id", p.Id }, { "vote", p.Vote }, { "ends", Unix(p.Ends) }, { "starter", p.Starter == uid }, { "player", Nm(Me) },
                    { "pool", !p.Vote && Pooled.Contains(p.Opts[0]) }, { "ready", !p.Vote && Pooled.Contains(p.Opts[0]) && p.In[0].Values.Sum() >= PotPrice(p.Opts[0], st) },
                    { "confirmed", p.Confirmed },
                    { "opts", p.Opts.Select((o, i) => (object)new Dictionary<string, object> { { "id", o }, { "label", Label(o) }, { "sum", p.In[i].Values.Sum() }, { "price", PotPrice(o, st) },
                        { "mine", p.In[i].ContainsKey(key) ? p.In[i][key] : 0 }, { "who", string.Join(", ", p.In[i].Select(kv => p.Names[kv.Key] + " " + kv.Value)) } }).ToArray() } });
            }
        var rit = new List<object>();
        lock (rituals)
            foreach (var r in rituals.Values)
                lock (r) rit.Add(new Dictionary<string, object> { { "id", r.Rid }, { "player", Nm(Me) }, { "names", r.Names.ToArray() }, { "need", RitualMin() }, { "joined", r.Uids.Contains(uid) } });
        return new Dictionary<string, object> { { "pots", list.ToArray() }, { "rituals", rit.ToArray() }, { "own", false },
            { "budget_max", Num(st, "budget_max", 10) }, { "have", Num(st, "pool_u" + uid, Num(st, "budget_max", 10)) }, { "pledged", PledgedBy("u" + uid) } };
    }

    // the server's soundboard sounds and Discord's stock ones (Nitro sounds from other servers can't be listed)
    static Dictionary<string, object> PhSounds(string gid)
    {
        Func<object, object[]> items = o =>
        {
            var arr = o as object[];
            if (arr == null) { var dd = o as Dictionary<string, object>; arr = dd != null && dd.ContainsKey("items") ? dd["items"] as object[] : null; }
            return (arr ?? new object[0]).OfType<Dictionary<string, object>>().Where(s => !(s.ContainsKey("available") && s["available"] is bool && !(bool)s["available"]))
                .Select(s => (object)new Dictionary<string, object> { { "id", Str(s, "sound_id") }, { "name", Str(s, "name") }, { "emoji", Str(s, "emoji_name") ?? "" }, { "volume", s.ContainsKey("volume") ? s["volume"] : 1 } }).ToArray();
        };
        object[] mine = new object[0], stock = new object[0];
        try { mine = items(PhCached("sb" + gid, 600, () => Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid + "/soundboard-sounds", null, true)))); } catch (Exception e) { Log("Phone app: could not list the server's soundboard (" + e.Message + ")."); }
        try { stock = items(PhCached("sbdef", 3600, () => Json.DeserializeObject(Http("GET", Api + "/soundboard-default-sounds", null, true)))); } catch (Exception e) { Log("Phone app: could not list Discord's soundboard (" + e.Message + ")."); }
        return new Dictionary<string, object> { { "server", mine }, { "stock", stock } };
    }

    // A soundboard sound picked in the app: the same checks and 3D playback as a sound played in a Discord voice channel.
    static Dictionary<string, object> PhSoundboard(string gid, Dictionary<string, object> user, Dictionary<string, object> args)
    {
        string target = Str(args, "player");
        if (!ForMe(target)) return null;
        string sid = Str(args, "sid") ?? "", uid = Str(user, "id");
        Func<string, Dictionary<string, object>> say = t => new Dictionary<string, object> { { "text", Tag(t) } };
        if (!running) return say("HauntBot is stopped on " + Me + "'s PC right now.");
        if (!sid.All(char.IsDigit) || sid.Length < 5) return say("Unknown sound.");
        if (Refusal(uid, gid) != null) return say(Refusal(uid, gid));
        if (!MemberMayScare(gid, uid)) return say("You need the '" + roleName + "' role to scare the player.");
        lock (lastSound)
        {
            DateTime last;
            if (lastSound.TryGetValue(uid, out last) && (DateTime.UtcNow - last).TotalSeconds < sbCooldown) return say("Easy: one sound every " + sbCooldown + " s.");
            lastSound[uid] = DateTime.UtcNow;
        }
        long age;
        var st = ReadStatus(out age);
        if (age > 15) return say("The player's game is not running (or the Haunt mod is not loaded) right now.");
        double vol = 1;
        try { vol = Math.Max(0, Math.Min(1, Convert.ToDouble(args["vol"], System.Globalization.CultureInfo.InvariantCulture))); } catch { }
        bool mute = !(st.ContainsKey("mute_discord") && st["mute_discord"] == "0");
        if (mute) DiscordMute.Hold();
        bool handed = false;
        try
        {
            string file = Download("https://cdn.discordapp.com/soundboard-sounds/" + sid, "sb_" + sid, 4);
            if (file == null) return say("Could not download that sound.");
            string un = Str(user, "global_name") ?? Str(user, "username") ?? "friend";
            string who = "discord:" + Safe(un) + "#" + uid;
            double[] at;
            string text = RequestScare("soundboard", who, out at, gid);
            LogSpoiler(who + " (" + GName(gid) + ") soundboard " + sid + " (phone) -> " + text);
            if (at != null) { NoteHaunter(uid, un, gid); LogWho(un + " (" + GName(gid) + ") played a sound in your game."); Player.Play(file, at, vol, 30, mute ? new Action(DiscordMute.Release) : null); handed = true; }
            return say(text);
        }
        finally { if (mute && !handed) DiscordMute.Release(); }
    }

    // ---------------------------------------------------------------- "Your PC" page (paired phones only)
    static HauntForm PhForm() { foreach (Form f in Application.OpenForms) { var h = f as HauntForm; if (h != null) return h; } return null; }
    // runs on the window's thread; ticks the window's own box so its handler does exactly what a click does
    static bool PhTick(string field, bool on)
    {
        var f = PhForm();
        if (f == null) return false;
        var fi = typeof(HauntForm).GetField(field, System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
        var cb = fi != null ? fi.GetValue(f) as CheckBox : null;
        if (cb == null) return false;
        f.Invoke(new Action(() => cb.Checked = on));
        return true;
    }
    static UpdateInfo phUpd;
    static string phUpdErr = "";
    static Dictionary<string, object> PhHost()
    {
        long age;
        var m = GameStatus(out age);
        string md = null; try { md = CurrentModDir(); } catch { }
        var u = phUpd;
        return new Dictionary<string, object> {
            { "state", lastState == "" ? (running ? "Connected" : "Not connected") : lastState }, { "running", running }, { "has_token", HasToken }, { "bot", BotName ?? "" },
            { "invite", InviteUrl() ?? "" }, { "player", PlayerName }, { "pid", PlayerId }, { "ver", Version },
            { "game", age <= 15 }, { "enabled", m.ContainsKey("enabled") && m["enabled"] == "1" }, { "budget", m.ContainsKey("budget") ? m["budget"] : "?" }, { "budget_max", m.ContainsKey("budget_max") ? m["budget_max"] : "?" },
            { "modver", m.ContainsKey("version") ? m["version"] : "" },
            { "mute", GameSetting("mute_discord") != "0" }, { "hide", HideNames }, { "start_with_game", StartWithGame }, { "check_updates", CheckUpdates }, { "show_sales", ShowSales },
            { "upd", u == null ? null : new Dictionary<string, object> { { "version", u.Version }, { "notes", u.Notes ?? "" }, { "bot_old", u.BotOld }, { "mod_old", u.ModDir != null }, { "mod_ver", u.ModVer ?? "" }, { "can", u.SumsUrl != null && ((u.BotOld && u.ZipUrl != null) || (u.ModDir != null && u.ModZipUrl != null)) } } },
            { "upd_err", phUpdErr }, { "mod_dir", md ?? "" }, { "mod_dir_ver", md != null ? (ModVersion(md) ?? "") : "" },
            { "waiting", QueueText() },
            { "servers", ServerList().Select(x => (object)new Dictionary<string, object> { { "id", x[0] }, { "name", x[1] }, { "mode", x[2] }, { "home", x[3] == "1" }, { "role", x[4] == "1" } }).ToArray() },
            { "recent", RecentHaunters().Select(x => (object)new Dictionary<string, object> { { "uid", x.Uid }, { "name", x.Name }, { "gid", x.Gid ?? "" }, { "server", GName(x.Gid) }, { "at", Unix(x.At.ToUniversalTime()) }, { "blocked", IsBlocked(x.Uid, x.Gid) } }).ToArray() },
            { "blocks", BlockList().Select(b => (object)new Dictionary<string, object> { { "key", b[0] }, { "name", b[1] }, { "kind", b[0].StartsWith("u") ? "friend" : "server" }, { "since", b[2] } }).ToArray() },
            { "owners", PhoneOwners().Select(kv => (object)new Dictionary<string, object> { { "id", kv.Key }, { "name", kv.Value } }).ToArray() },
            { "files", Dir } };
    }
    static Dictionary<string, object> PhHostDo(Dictionary<string, object> a, string who)
    {
        string act = Str(a, "a") ?? "", v = Str(a, "v") ?? "";
        bool on = v == "1" || v.Equals("true", StringComparison.OrdinalIgnoreCase);
        Func<string, Dictionary<string, object>> done = t => { Log("Phone app (" + who + "): " + t); return new Dictionary<string, object> { { "text", t }, { "host", PhHost() } }; };
        try
        {
            switch (act)
            {
                case "start": UserStopped = false; Start(); return done("Start pressed.");
                case "stop": UserStopped = true; Stop(); return done("Stop pressed.");
                case "panic": Panic(); return done("PANIC pressed: every running and waiting scare stopped. Haunt stays on.");
                case "mute":
                    if (!PhTick("chkMute", on)) SetGameSetting("mute_discord", on ? "1" : "0");
                    return done("Mute Discord during soundboard: " + (on ? "on" : "off") + ".");
                case "hide":
                    if (!PhTick("chkHide", on)) { HideNames = on; SaveConfig(); }
                    return done(on ? "No spoilers on." : "No spoilers off.");
                case "start_with_game":
                    if (!PhTick("chkGame", on)) { StartWithGame = on; SaveConfig(); ApplyStartup(); }
                    return done("Start with the game: " + (on ? "on" : "off") + ".");
                case "check_updates":
                    if (!PhTick("chkUpd", on)) { CheckUpdates = on; SaveConfig(); }
                    if (!on) phUpd = null;
                    return done("Check for updates: " + (on ? "on" : "off") + ".");
                case "show_sales":
                    ShowSales = on; SaveConfig();
                    return done("Show discounts: " + (on ? "on" : "off") + ".");
                case "updcheck":
                    if (!CheckUpdates) return done("Check for updates is off. Turn it on first (it asks github.com).");
                    try { phUpd = CheckForUpdate(); phUpdErr = ""; } catch (Exception e) { phUpdErr = e.Message; }
                    return done(phUpd == null ? (phUpdErr != "" ? "Could not check for updates (" + phUpdErr + ")." : "HauntBot " + Version + " and the Haunt mod are the newest version.") : "Update available: " + phUpd.Version + ".");
                case "updnow":
                {
                    var u = phUpd;
                    if (u == null) return done("No update known. Press Check first.");
                    bool bot = u.BotOld && u.ZipUrl != null, mod = u.ModDir != null && u.ModZipUrl != null;
                    if (u.SumsUrl == null || (!bot && !mod)) return done("Version " + u.Version + " has no download with a SHA256SUMS.txt list, so it can't be checked. Update it on the PC from the release page.");
                    if (mod) InstallMod(u);
                    if (bot) InstallUpdate(u);
                    phUpd = null;
                    if (bot)
                    {
                        var f = PhForm();
                        new Thread(() =>
                        {
                            Thread.Sleep(1500);   // let this answer reach the phone first
                            Log("Restarting as HauntBot " + u.Version + " (updated from the phone app).");
                            if (f != null) f.Invoke(new Action(() =>
                            {
                                Stop();
                                System.Diagnostics.Process.Start(Application.ExecutablePath);
                                var q = typeof(HauntForm).GetField("quitting", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance);
                                if (q != null) q.SetValue(f, true);
                                f.Close();
                            }));
                        }) { IsBackground = true }.Start();
                        return done("Updated to " + u.Version + (mod ? " (HauntBot and the Haunt mod)" : "") + ". HauntBot restarts now; the app finds it again in a few seconds.");
                    }
                    return done("The Haunt mod is now " + u.Version + ". Restart the game to use it.");
                }
                case "moddir":
                {
                    string auto = AutoModDir();
                    if (auto == null) return done("No Haunt mod found in r2modman or Thunderstore Mod Manager. Pick the folder on the PC (Mod folder...).");
                    ModDir = auto; SaveConfig();
                    return done("Haunt mod folder: " + auto + " (version " + ModVersion(auto) + ").");
                }
                case "rename":
                {
                    string oldName = PlayerName;
                    PlayerName = v.Trim().Replace(",", "").Replace(":", "");
                    if (PlayerName.Length > 32) PlayerName = PlayerName.Substring(0, 32);
                    if (!oldName.Equals(PlayerName, StringComparison.OrdinalIgnoreCase)) try { Renamed(oldName); } catch { }
                    SaveConfig();
                    if (running) { Stop(); Start(); }
                    return done(PlayerName == "" ? "Player name cleared." : "Player name '" + PlayerName + "' saved (the PC window shows it after a restart).");
                }
                case "bug":
                {
                    string f = BugReport.Write();
                    return done("Bug report saved on the PC's desktop: " + Path.GetFileName(f) + ". Send that file to the Haunt mod's author.");
                }
                case "mode":
                {
                    string gid = Str(a, "gid") ?? "";
                    if (!(v == "friends" || v == "open" || v == "off") || !ServerList().Any(x => x[0] == gid)) return done("Unknown server or mode.");
                    SetServerMode(gid, v);
                    return done("Server '" + GName(gid) + "': " + ModeText(v));
                }
                case "home":
                {
                    string gid = Str(a, "gid") ?? "";
                    if (!ServerList().Any(x => x[0] == gid)) return done("Unknown server.");
                    SetHome(gid, on);
                    return done("Server '" + GName(gid) + "' " + (on ? "is a home server now." : "is no longer a home server."));
                }
                case "block":
                {
                    string key = Str(a, "key") ?? "", name = Str(a, "name") ?? "";
                    if (!(key.StartsWith("u") || key.StartsWith("g")) || key.Length < 6 || !key.Substring(1).All(char.IsDigit)) return done("Unknown friend or server.");
                    Block(key, name);
                    return done("Blocked " + name + ".");
                }
                case "unblock":
                {
                    string key = Str(a, "key") ?? "";
                    Unblock(key);
                    return done("Unblocked.");
                }
                case "unpair":
                    PhoneUnpair(v);
                    return done("Removed a paired phone.");
                default: return done("Unknown action.");
            }
        }
        catch (Exception e) { return done("Failed: " + e.Message); }
    }

    // ---------------------------------------------------------------- logs for the app (window log and live debug log)
    class PhLine { public long N; public string Src, Text; public bool Spoiler; }
    static readonly List<PhLine> phoneLog = new List<PhLine>(), phoneLive = new List<PhLine>();
    static long phoneSeq = 0;
    static void PhoneRing(List<PhLine> ring, string src, string line, bool spoiler)
    {
        lock (ring)
        {
            ring.Add(new PhLine { N = Interlocked.Increment(ref phoneSeq), Src = src, Text = line, Spoiler = spoiler });
            if (ring.Count > 600) ring.RemoveRange(0, ring.Count - 500);
        }
    }
    static Dictionary<string, object> PhLog(List<PhLine> ring, Dictionary<string, object> a, bool live)
    {
        long since; long.TryParse(Str(a, "since") ?? "0", out since);
        List<PhLine> l;
        lock (ring) l = ring.Where(x => x.N > since && !(live && HideNames && x.Spoiler)).ToList();
        if (l.Count > 300) l = l.Skip(l.Count - 300).ToList();
        return new Dictionary<string, object> { { "lines", l.Select(x => (object)new object[] { x.N, x.Src, x.Text }).ToArray() }, { "hide", HideNames }, { "files", Dir },
            { "last", l.Count > 0 ? l[l.Count - 1].N : since } };
    }
    // the live log's game part: new haunt.log lines (the same safe-list as the live log window) and status changes
    static readonly System.Text.RegularExpressions.Regex PhGameSafe = new System.Text.RegularExpressions.Regex(
        @"^(haunt \d|settings in effect|level changed|refill|slow scan|player fell asleep|woke at|flat menu|test |test:|in function|stack traceback|scares \d+-\d+ loaded|fnaf: \d+ scares ready|showed game popup|[\w/ -]+: loaded|\w+ loaded|.*\bERROR\b)",
        System.Text.RegularExpressions.RegexOptions.IgnoreCase);
    static readonly HashSet<string> PhStatusSafe = new HashSet<string> { "enabled", "allow_discord", "state", "version", "budget", "budget_max", "held", "where", "doing", "weather", "where_on", "volume", "mute_discord" };
    static long phGamePos = -1;
    static Dictionary<string, string> phLastStatus;
    static readonly object phTailLock = new object();
    static void PhGameTail()
    {
        lock (phTailLock)
        {
            try
            {
                string f = Path.Combine(Dir, "haunt.log");
                if (File.Exists(f))
                    using (var fs = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                    {
                        if (phGamePos < 0 || phGamePos > fs.Length) phGamePos = Math.Max(0, fs.Length - 16 * 1024);
                        fs.Seek(phGamePos, SeekOrigin.Begin);
                        var b = new byte[Math.Min(256 * 1024, fs.Length - phGamePos)];
                        int n = 0; while (n < b.Length) { int r = fs.Read(b, n, b.Length - n); if (r <= 0) break; n += r; }
                        string s = Encoding.UTF8.GetString(b, 0, n);
                        int cut = s.LastIndexOf('\n');
                        if (cut >= 0)
                        {
                            phGamePos += Encoding.UTF8.GetByteCount(s.Substring(0, cut + 1));
                            foreach (var l in s.Substring(0, cut).Replace("\r", "").Split('\n').Where(x => x.Length > 0))
                            {
                                string t = l.Length > 9 && l[2] == ':' && l[8] == ' ' ? l.Substring(9) : l;
                                bool sp = t.IndexOf("discord:", StringComparison.OrdinalIgnoreCase) >= 0 || t.IndexOf("board-", StringComparison.OrdinalIgnoreCase) >= 0 || !PhGameSafe.IsMatch(t);
                                PhoneRing(phoneLive, "game", l, sp);
                            }
                        }
                    }
            }
            catch { }
            try
            {
                long age;
                var st = ReadStatus(out age);
                if (phLastStatus != null)
                    foreach (var kv in st)
                    {
                        string old;
                        if (kv.Key == "time" || kv.Key == "gtime") continue;
                        if (!phLastStatus.TryGetValue(kv.Key, out old) || old != kv.Value) PhoneRing(phoneLive, "status", kv.Key + " = " + kv.Value, !PhStatusSafe.Contains(kv.Key));
                    }
                phLastStatus = st;
            }
            catch { }
        }
    }

    // ---------------------------------------------------------------- friends without a phone link (1.9.92)
    // The phone reaches a player whose own HauntBot has no phone link through any linked HauntBot in the same #haunt-bus:
    // that PC sends the scare as a board command carrying the phone user's Discord name and id, so the friend's game
    // charges the phone user's own Spook Points (like a Player board scare). Works with friends' HauntBot 1.9.37 and newer.
    class PhFwd { public string Iid, Tok, Target; public DateTime At; }
    static readonly Dictionary<string, PhFwd> phFwd = new Dictionary<string, PhFwd>();
    class PhWait { public string Uid, Target, Line, Label, Iid, Tok, Name; public DateTime Due; }
    static readonly List<PhWait> phWaits = new List<PhWait>();
    static Remote PhVia(string name)
    {
        var r = FindOnline(name);
        return r == null || IsMine(r) ? null : r;
    }
    static Dictionary<string, object> PhViaInfo(Remote r)
    {
        Func<string, string> v = k => r.Kv.ContainsKey(k) ? r.Kv[k] : "";
        return new Dictionary<string, object> {
            { "pid", "via:" + (r.Id ?? Nm(r.Name)) }, { "name", r.Name }, { "player", r.Name }, { "multi", true }, { "ver", "" }, { "running", true }, { "state", v("state") },
            { "game", v("game") == "1" }, { "enabled", v("enabled") == "1" }, { "allow_discord", v("allow_discord") != "0" }, { "modver", v("version") },
            { "me", false }, { "owner", false }, { "notify", false }, { "via", true }, { "via_name", Me },
            { "role", roleName }, { "max_delay", maxDelay }, { "per_friend", perFriend }, { "cooldown", cooldown }, { "skip_max", SkipMax() }, { "voice_seconds", 10 }, { "clip_mb", maxClipMb },
            { "email_from", EmailFrom }, { "help", HauntHelp.Titles }, { "pooled", Pooled }, { "no_pot", NoPot }, { "new", NewSpooks.Keys.ToArray() },
            { "tiers", PhTier(BoardTiers(r.Name, true)) }, { "base_tiers", PhTier(BoardTiers(r.Name, false)) },
            { "base", BoardBasePrices(r.Name).ToDictionary(kv => kv.Key, kv => (object)kv.Value) },
            { "others", new object[0] }, { "bot", BotName ?? "" } };
    }
    static void PhSay(string id, string tok, string text)
    {
        TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", text } } } }));
    }
    static void PhFollow(string tok, string text)
    {
        try { Http("POST", Api + "/webhooks/" + appId + "/" + tok, Json.Serialize(new Dictionary<string, object> { { "content", text }, { "flags", 64 } }), false); } catch { }
    }
    static void PhForward(string id, string tok, string gid, Dictionary<string, object> user, Dictionary<string, object> data, string target)
    {
        string uid = Str(user, "id"), un = Str(user, "global_name") ?? Str(user, "username") ?? "friend", cmd = Str(data, "name") ?? "";
        if (cmd == "haunt-cancel")
        {
            int n;
            lock (phWaits) { n = phWaits.RemoveAll(w => w.Uid == uid); }
            PhSay(id, tok, n == 0 ? "Nothing of yours is waiting here." : "Cancelled " + n + " waiting scare" + (n == 1 ? "" : "s") + ".");
            return;
        }
        string no = Refusal(uid, gid);
        if (no != null) { PhSay(id, tok, no); return; }
        if (!MemberMayScare(gid, uid)) { PhSay(id, tok, "You need the '" + roleName + "' role to scare players."); return; }
        var r = PhVia(target);
        if (r == null) { PhSay(id, tok, target + " is not online right now."); return; }
        if (busChannel == null) { PhSay(id, tok, "Not sent: this server has no #" + BusName + " channel."); return; }
        string line, label;
        if (cmd == "spook")
        {
            string t = Opt(data, "type") ?? "";
            if (!Known(t) || Pooled.Contains(t)) { PhSay(id, tok, "Not a scare I can pass on."); return; }
            string sk = Opt(data, "skip");
            bool skip = sk != null && (sk == "1" || sk.Equals("true", StringComparison.OrdinalIgnoreCase));
            line = t + (skip ? " skip=1" : ""); label = Label(t) + (skip ? " (skip the wait)" : "");
        }
        else if (cmd == "spook-random") { line = "random"; label = "Random scare"; }
        else if (cmd == "haunt-email")
        {
            string sub = (Opt(data, "subject") ?? "").Trim(), txt = (Opt(data, "text") ?? "").Trim(), fr = Opt(data, "from");
            int fi;
            if (sub == "" || txt == "") { PhSay(id, tok, "Write a subject and a text first."); return; }
            line = "email " + Hex(sub) + " " + Hex(txt) + (fr != null && int.TryParse(fr, out fi) && fi >= 0 && fi < EmailFrom.Length ? " " + fi : "");
            label = "Email";
        }
        else { PhSay(id, tok, "That one only works for players whose own HauntBot has the phone link on."); return; }
        string why;
        int delay = CheckDelay(Opt(data, "delay"), uid, out why);
        if (why != null) { PhSay(id, tok, why); return; }
        if (delay > 0)
        {
            lock (phWaits)
            {
                if (phWaits.Count(w => w.Uid == uid) >= perFriend) { PhSay(id, tok, "You already have " + perFriend + " scares waiting. Cancel waiting cancels them."); return; }
                phWaits.Add(new PhWait { Uid = uid, Target = r.Name, Line = line, Label = label, Iid = id, Tok = tok, Name = un, Due = DateTime.UtcNow.AddSeconds(delay) });
            }
            PhSay(id, tok, label + " for " + r.Name + " goes out in " + Span(delay) + " (through " + Me + "'s HauntBot).");
            new Thread(() =>
            {
                Thread.Sleep(delay * 1000);
                PhWait w;
                lock (phWaits) { w = phWaits.FirstOrDefault(x => x.Iid == id); if (w != null) phWaits.Remove(w); }
                if (w != null) PhBusSend(w.Target, w.Line, w.Name, uid, w.Tok, null);
            }) { IsBackground = true }.Start();
            return;
        }
        PhSay(id, tok, "Sending " + label + " to " + r.Name + "...");
        PhBusSend(r.Name, line, un, uid, tok, null);
        LogSpoiler("Phone app: " + un + " (" + GName(gid) + ") " + label + " -> " + r.Name + " (passed on through #" + BusName + ")");
    }
    static void PhBusSend(string target, string line, string from, string uid, string tok, string unused)
    {
        string rid = Guid.NewGuid().ToString("N").Substring(0, 10);
        lock (myCmds) myCmds.Add(rid);
        lock (phFwd) phFwd[rid] = new PhFwd { Tok = tok, Target = target, At = DateTime.UtcNow };
        ThreadPool.QueueUserWorkItem(_ =>
        {
            string mid = null;
            try { mid = Str(Json.DeserializeObject(Http("POST", BusUrl(""), BusText("HB1 cmd " + rid + " " + Nm(target) + " " + Nm(from) + " " + uid + "\n" + line), true)) as Dictionary<string, object>, "id"); }
            catch (Exception e) { PhFollow(tok, "Not sent: " + e.Message); }
            Thread.Sleep(30000);
            if (mid != null) try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { }
            Thread.Sleep(15 * 60000);   // a scare that waits (player asleep/paused) answers again when it plays
            lock (myCmds) myCmds.Remove(rid);
            lock (phFwd) phFwd.Remove(rid);
        });
    }
    // HB1 res for a phone-forwarded command: the friend's game's answer goes to the phone, not this PC's board log
    static bool PhoneBusRes(string rid, string player, string text)
    {
        PhFwd f;
        lock (phFwd) if (!phFwd.TryGetValue(rid, out f)) return false;
        PhFollow(f.Tok, "[" + player + "] " + text);
        return true;
    }
}

// The "Phone app" window (button in the HauntBot window): switch the link on, relay address + key, pairing code.
class PhoneForm : Form
{
    static readonly Color Bg = Color.FromArgb(12, 8, 18), Card = Color.FromArgb(24, 16, 34), CText = Color.FromArgb(225, 215, 235),
        Dim = Color.FromArgb(150, 135, 170), Purple = Color.FromArgb(160, 80, 220), Ecto = Color.FromArgb(110, 220, 170), Cyan = Color.FromArgb(90, 200, 235), Eye = Color.FromArgb(235, 40, 90);
    readonly CheckBox on;
    readonly TextBox relay, key;
    readonly Label state, code, owners;
    readonly Action changed;
    static PhoneForm open;
    internal static void ShowFor(Form owner)
    {
        if (open == null || open.IsDisposed) open = new PhoneForm(owner.Icon);
        open.Show(owner); open.Activate();
    }
    Label L(string t, int x, int y, int w, int h, Color c, bool bold = false)
    {
        var l = new Label { Text = t, Left = x, Top = y, Width = w, Height = h, ForeColor = c, BackColor = Color.Transparent, Font = new Font("Segoe UI", bold ? 10f : 9f, bold ? FontStyle.Bold : FontStyle.Regular) };
        Controls.Add(l); return l;
    }
    Button B(string t, int x, int y, int w, Color border, EventHandler click)
    {
        var b = new Button { Text = t, Left = x, Top = y, Width = w, Height = 28, FlatStyle = FlatStyle.Flat, ForeColor = CText, BackColor = Card, Cursor = Cursors.Hand, Font = new Font("Segoe UI", 9f, FontStyle.Bold) };
        b.FlatAppearance.BorderColor = border; b.Click += click; Controls.Add(b); return b;
    }
    PhoneForm(Icon icon)
    {
        Text = "HauntBot - phone app";
        if (icon != null) Icon = icon;
        BackColor = Bg; ForeColor = CText; Font = new Font("Segoe UI", 9f);
        FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false; StartPosition = FormStartPosition.CenterParent;
        ClientSize = new Size(560, 430);
        L("Haunt Companion (Android app)", 12, 10, 530, 22, Purple, true);
        L("Friends can spook you from their phone with the same rules as Discord (role, Spook Points, cooldowns, blocks). " +
          "When this is on, HauntBot keeps one connection to the relay below and nothing else. Your bot token never leaves this PC.", 12, 34, 536, 48, Dim);
        on = new CheckBox { Text = "Let the phone app reach this HauntBot (connects to the relay)", Left = 12, Top = 86, Width = 530, ForeColor = CText, BackColor = Color.Transparent, Checked = HauntBot.PhoneOn };
        Controls.Add(on);
        L("Relay address (from whoever set up the relay):", 12, 116, 530, 18, Dim);
        relay = new TextBox { Left = 12, Top = 136, Width = 536, Text = HauntBot.PhoneRelay, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle };
        Controls.Add(relay);
        L("Relay key (a password for HauntBots; keep it private like the bot token):", 12, 164, 530, 18, Dim);
        key = new TextBox { Left = 12, Top = 184, Width = 440, Text = HauntBot.PhoneKey, UseSystemPasswordChar = true, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle };
        Controls.Add(key);
        B("Paste", 458, 181, 90, Purple, (s, e) => { try { key.Text = Clipboard.GetText().Trim(); } catch { } });
        B("Save", 12, 214, 90, Ecto, (s, e) => Save());
        state = L("", 110, 218, 440, 36, Cyan);
        L("Your PC page in the app (you only): pair your own phone once", 12, 262, 530, 20, Purple, true);
        L("In the app: You > Pair this phone, then type the code shown here (valid 10 minutes). Paired phones can see your log, " +
          "change these settings, Start/Stop, PANIC, servers and blocks, and update HauntBot.", 12, 284, 536, 48, Dim);
        B("Show a pairing code", 12, 334, 170, Purple, (s, e) => { code.Text = HauntBot.PhoneNewCode(); });
        code = L("", 192, 332, 160, 30, Eye, true);
        code.Font = new Font("Consolas", 16f, FontStyle.Bold);
        owners = L("", 12, 370, 400, 50, Dim);
        B("Remove pairings", 418, 370, 130, Eye, (s, e) => { foreach (var kv in HauntBot.PhoneOwners()) HauntBot.PhoneUnpair(kv.Key); });
        changed = () => { if (IsHandleCreated && !IsDisposed) try { BeginInvoke(new Action(Refresh2)); } catch { } };
        HauntBot.PhoneChanged += changed;
        FormClosed += (s, e) => HauntBot.PhoneChanged -= changed;
        Load += (s, e) => Refresh2();
        on.CheckedChanged += (s, e) => Save();
    }
    void Save()
    {
        string r = relay.Text.Trim().TrimEnd('/');
        HauntBot.PhoneOn = on.Checked; HauntBot.PhoneRelay = r; HauntBot.PhoneKey = key.Text.Trim();
        HauntBot.PhoneApply();
        HauntBot.Log("Phone app: " + (on.Checked ? "on (relay " + (r == "" ? "not set" : r) + ")" : "off, no connection") + ".");
        Refresh2();
    }
    void Refresh2()
    {
        state.Text = HauntBot.PhoneState;
        state.ForeColor = HauntBot.PhoneState.StartsWith("Connected") ? Ecto : HauntBot.PhoneState.StartsWith("Not") ? Eye : Cyan;
        if (HauntBot.PhoneCode == "") code.Text = "";
        var o = HauntBot.PhoneOwners();
        owners.Text = o.Count == 0 ? "No phone paired." : "Paired: " + string.Join(", ", o.Select(kv => kv.Value == "" ? kv.Key : kv.Value));
    }
}
