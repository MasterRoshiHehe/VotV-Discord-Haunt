// HauntBot: the optional Discord companion of the Haunt mod for Voices of the Void.
//
// What it does: logs in to Discord as YOUR bot, adds the /scare, /haunt-panel, /haunt-status and /haunt-panic
// commands to your server, and when a friend with the Haunter role uses them, it appends one line such as
// "fx flicker from=discord:Bob id=12" to %LOCALAPPDATA%\VotV\haunt_inbox.txt. The Haunt game mod reads that file;
// the game mod itself has no network code. Replies come from %LOCALAPPDATA%\VotV\haunt_status.txt.
//
// Network: only Discord (gateway.discord.gg and discord.com), only while this window is open.
// Token: kept in %LOCALAPPDATA%\VotV\haunt_discord.txt on this PC. Never logged, never sent anywhere but Discord.
//
// Written for the .NET Framework 4.x compiler that ships with Windows (C# 5): scripts\build-bot.ps1 builds it,
// no downloads, no packages.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.WebSockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

[assembly: System.Reflection.AssemblyTitle("HauntBot")]
[assembly: System.Reflection.AssemblyDescription("Discord companion for the Haunt mod (Voices of the Void). Writes scare commands to a local file.")]
[assembly: System.Reflection.AssemblyProduct("Haunt")]
[assembly: System.Reflection.AssemblyVersion("1.0.0.0")]

class FatalException : Exception { public FatalException(string m) : base(m) { } }

static class HauntBot
{
    const string Version = "1.0.0";
    const string Api = "https://discord.com/api/v10";
    const string Gateway = "wss://gateway.discord.gg/?v=10&encoding=json";

    static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
    static readonly string ConfigFile = Path.Combine(Dir, "haunt_discord.txt");
    static readonly string InboxFile = Path.Combine(Dir, "haunt_inbox.txt");
    static readonly string StatusFile = Path.Combine(Dir, "haunt_status.txt");
    static readonly string LogFile = Path.Combine(Dir, "hauntbot.log");
    static readonly JavaScriptSerializer Json = new JavaScriptSerializer { MaxJsonLength = int.MaxValue };

    // Same names as the Haunt mod's scare table. Friends see these; the player's own menu hides them (surprise mode).
    static readonly string[][] Scares = {
        new[] { "sound", "Sound from a random direction" }, new[] { "flicker", "Flicker the lights" },
        new[] { "door", "Slam or open a door" }, new[] { "spawn", "Creepy item behind them" },
        new[] { "figure", "Shadow figure watching" }, new[] { "ghost", "Ghost walks past" },
        new[] { "sting", "Jump sting" }, new[] { "breath", "Breath in their ear" },
        new[] { "stalker", "Footsteps walk up behind them" }, new[] { "switch", "Light switch flips off" },
        new[] { "power", "Power cut" }, new[] { "throw", "Throw a nearby item" },
        new[] { "knock", "Knocking or the doorbell" }, new[] { "email", "Creepy email" },
        new[] { "hunt", "HUNT (the big one)" }, new[] { "random", "Random scare" },
    };

    static string token = "";
    static string roleName = "Haunter";
    static int cooldown = 10;
    static string appId = null;
    static object seq = null;
    static bool acked = true;
    static readonly Dictionary<string, string> haunterRole = new Dictionary<string, string>();   // guild -> role id
    static readonly Dictionary<string, DateTime> lastUse = new Dictionary<string, DateTime>();
    static int requestId = (int)(DateTime.UtcNow.Ticks % 100000) * 10;
    static readonly SemaphoreSlim sendLock = new SemaphoreSlim(1, 1);
    static readonly object fileLock = new object();

    static void Log(string s)
    {
        string line = DateTime.Now.ToString("HH:mm:ss ") + s;
        Console.WriteLine(line);
        try { lock (fileLock) File.AppendAllText(LogFile, line + Environment.NewLine); } catch { }
    }

    static int Main()
    {
        ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        try { Console.Title = "HauntBot " + Version; } catch { }
        Directory.CreateDirectory(Dir);
        Console.WriteLine("HauntBot " + Version + ": Discord companion for the Haunt mod (Voices of the Void).");
        Console.WriteLine("It connects only to Discord, only while this window is open, and only writes scare commands");
        Console.WriteLine("to " + InboxFile + ". Close the window to stop it.");
        Console.WriteLine();
        LoadConfig();
        if (token == "") AskToken();
        while (true)
        {
            try { RunAsync().Wait(); Log("Disconnected from Discord, reconnecting in 5 s."); }
            catch (Exception e)
            {
                Exception x = e is AggregateException ? e.GetBaseException() : e;
                if (x is FatalException) { Log(x.Message); Console.WriteLine("Press Enter to close."); Console.ReadLine(); return 1; }
                Log("Connection problem (" + x.Message + "), reconnecting in 5 s.");
            }
            Thread.Sleep(5000);
        }
    }

    // ---------------------------------------------------------------- config
    static void LoadConfig()
    {
        if (!File.Exists(ConfigFile)) return;
        foreach (string raw in File.ReadAllLines(ConfigFile))
        {
            int eq = raw.IndexOf('=');
            if (eq < 1 || raw.TrimStart().StartsWith("#")) continue;
            string k = raw.Substring(0, eq).Trim(), v = raw.Substring(eq + 1).Trim();
            if (k == "token") token = v;
            else if (k == "role" && v != "") roleName = v;
            else if (k == "cooldown") { int c; if (int.TryParse(v, out c)) cooldown = Math.Max(0, c); }
        }
        Log("Settings from " + ConfigFile + ": role=" + roleName + ", cooldown=" + cooldown + " s per friend, token " + (token == "" ? "missing" : "set"));
    }

    static void SaveConfig()
    {
        File.WriteAllText(ConfigFile,
            "# HauntBot settings. Keep this file private: the token logs in as your bot.\r\n" +
            "token=" + token + "\r\nrole=" + roleName + "\r\ncooldown=" + cooldown + "\r\n");
    }

    static void AskToken()
    {
        Console.WriteLine("First start: paste your bot token (Discord Developer Portal > your app > Bot > Reset Token),");
        Console.WriteLine("then press Enter. It is saved only on this PC, in " + ConfigFile);
        while (true)
        {
            Console.Write("Token: ");
            StringBuilder sb = new StringBuilder();
            while (true)
            {
                ConsoleKeyInfo k = Console.ReadKey(true);
                if (k.Key == ConsoleKey.Enter) break;
                if (k.Key == ConsoleKey.Backspace) { if (sb.Length > 0) { sb.Length--; Console.Write("\b \b"); } continue; }
                if (!char.IsControl(k.KeyChar)) { sb.Append(k.KeyChar); Console.Write('*'); }
            }
            Console.WriteLine();
            string t = sb.ToString().Trim();
            if (t.StartsWith("Bot ")) t = t.Substring(4).Trim();
            if (t == "") continue;
            token = t;
            try
            {
                var me = Json.DeserializeObject(Http("GET", Api + "/users/@me", null, true)) as Dictionary<string, object>;
                Log("Token works: bot user " + Str(me, "username") + ".");
                SaveConfig();
                return;
            }
            catch (Exception e) { Console.WriteLine("That token did not work (" + e.Message + "). Try again."); token = ""; }
        }
    }

    // ---------------------------------------------------------------- REST
    static string Http(string method, string url, string body, bool auth)
    {
        for (int attempt = 0; ; attempt++)
        {
            var req = (HttpWebRequest)WebRequest.Create(url);
            req.Method = method;
            req.UserAgent = "DiscordBot (HauntBot, " + Version + ")";
            if (auth) req.Headers["Authorization"] = "Bot " + token;
            if (body != null)
            {
                byte[] b = Encoding.UTF8.GetBytes(body);
                req.ContentType = "application/json";
                req.ContentLength = b.Length;
                using (Stream s = req.GetRequestStream()) s.Write(b, 0, b.Length);
            }
            try
            {
                using (var resp = (HttpWebResponse)req.GetResponse())
                using (var r = new StreamReader(resp.GetResponseStream(), Encoding.UTF8)) return r.ReadToEnd();
            }
            catch (WebException e)
            {
                var resp = e.Response as HttpWebResponse;
                if (resp == null) throw new Exception(e.Message);
                string text;
                using (var r = new StreamReader(resp.GetResponseStream(), Encoding.UTF8)) text = r.ReadToEnd();
                int code = (int)resp.StatusCode;
                if (code == 429 && attempt < 2)
                {
                    double wait = 1;
                    try { wait = Convert.ToDouble((Json.DeserializeObject(text) as Dictionary<string, object>)["retry_after"]); } catch { }
                    Thread.Sleep((int)(Math.Min(wait, 10) * 1000) + 100);
                    continue;
                }
                string where = url.Contains("/interactions/") ? "interaction reply" : url.Contains("/webhooks/") ? "reply edit" : url.Replace(Api, "");
                throw new Exception(method + " " + where + ": HTTP " + code + " " + (text.Length > 300 ? text.Substring(0, 300) : text));
            }
        }
    }

    static void Reply(string id, string tok, string text, bool hidden)
    {
        var data = new Dictionary<string, object> { { "content", text } };
        if (hidden) data["flags"] = 64;
        Http("POST", Api + "/interactions/" + id + "/" + tok + "/callback", Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", data } }), false);
    }

    // ---------------------------------------------------------------- gateway
    static async Task RunAsync()
    {
        using (var ws = new ClientWebSocket())
        {
            await ws.ConnectAsync(new Uri(Gateway), CancellationToken.None);
            var cts = new CancellationTokenSource();
            try
            {
                while (ws.State == WebSocketState.Open)
                {
                    string msg = await Receive(ws);
                    if (msg == null) break;
                    var p = Json.DeserializeObject(msg) as Dictionary<string, object>;
                    if (p == null) continue;
                    int op = Convert.ToInt32(p["op"]);
                    object s;
                    if (p.TryGetValue("s", out s) && s != null) seq = s;
                    if (op == 10)
                    {
                        int every = Convert.ToInt32(((Dictionary<string, object>)p["d"])["heartbeat_interval"]);
                        acked = true;
                        var hb = Heartbeat(ws, every, cts.Token);
                        await Send(ws, new Dictionary<string, object> { { "op", 2 }, { "d", new Dictionary<string, object> {
                            { "token", token }, { "intents", 1 },   // GUILDS only: servers, roles, commands. No message content.
                            { "properties", new Dictionary<string, object> { { "os", "windows" }, { "browser", "hauntbot" }, { "device", "hauntbot" } } } } } });
                    }
                    else if (op == 1) await Send(ws, new Dictionary<string, object> { { "op", 1 }, { "d", seq } });
                    else if (op == 11) acked = true;
                    else if (op == 7 || op == 9) { Log("Discord asked for a fresh connection."); break; }
                    else if (op == 0)
                    {
                        string t = p["t"] as string;
                        var d = p["d"] as Dictionary<string, object>;
                        Task.Run(() => { try { Dispatch(t, d); } catch (Exception e) { Log("Error handling " + t + ": " + e.Message); } });
                    }
                }
            }
            finally { cts.Cancel(); }
            if (ws.CloseStatus.HasValue)
            {
                int c = (int)ws.CloseStatus.Value;
                if (c == 4004) { token = ""; SaveConfig(); throw new FatalException("Discord says the bot token is wrong. It was removed from " + ConfigFile + "; start HauntBot again and paste a new one."); }
                if (c == 4014 || c == 4013) throw new FatalException("Discord refused the connection (code " + c + "). Please report this.");
                Log("Discord closed the connection (code " + c + ").");
            }
        }
    }

    static async Task<string> Receive(ClientWebSocket ws)
    {
        var buf = new ArraySegment<byte>(new byte[16384]);
        using (var ms = new MemoryStream())
        {
            while (true)
            {
                WebSocketReceiveResult r = await ws.ReceiveAsync(buf, CancellationToken.None);
                if (r.MessageType == WebSocketMessageType.Close) return null;
                ms.Write(buf.Array, 0, r.Count);
                if (r.EndOfMessage) return Encoding.UTF8.GetString(ms.ToArray());
            }
        }
    }

    static async Task Send(ClientWebSocket ws, object payload)
    {
        byte[] b = Encoding.UTF8.GetBytes(Json.Serialize(payload));
        await sendLock.WaitAsync();
        try { await ws.SendAsync(new ArraySegment<byte>(b), WebSocketMessageType.Text, true, CancellationToken.None); }
        finally { sendLock.Release(); }
    }

    static async Task Heartbeat(ClientWebSocket ws, int every, CancellationToken ct)
    {
        try
        {
            await Task.Delay((int)(every * new Random().NextDouble()), ct);
            while (!ct.IsCancellationRequested && ws.State == WebSocketState.Open)
            {
                if (!acked) { Log("Discord stopped answering, reconnecting."); ws.Abort(); return; }
                acked = false;
                await Send(ws, new Dictionary<string, object> { { "op", 1 }, { "d", seq } });
                await Task.Delay(every, ct);
            }
        }
        catch (TaskCanceledException) { }
        catch (Exception e) { Log("Heartbeat stopped: " + e.Message); }
    }

    // ---------------------------------------------------------------- events
    static string Str(Dictionary<string, object> d, string k) { object v; return d != null && d.TryGetValue(k, out v) && v != null ? v.ToString() : null; }

    static void Dispatch(string t, Dictionary<string, object> d)
    {
        if (t == "READY")
        {
            appId = Str(d["application"] as Dictionary<string, object>, "id");
            var u = d["user"] as Dictionary<string, object>;
            var guilds = d["guilds"] as object[];
            Log("Logged in as " + Str(u, "username") + ".");
            if (guilds == null || guilds.Length == 0)
                Log("The bot is in no server yet. Invite it (as the server owner) with this link:\r\n  https://discord.com/oauth2/authorize?client_id=" + appId + "&scope=bot%20applications.commands&permissions=0");
        }
        else if (t == "GUILD_CREATE")
        {
            string gid = Str(d, "id");
            RoleScan(gid, d["roles"] as object[]);
            RegisterCommands(gid, Str(d, "name"));
        }
        else if (t == "GUILD_ROLE_CREATE" || t == "GUILD_ROLE_UPDATE")
        {
            var role = d["role"] as Dictionary<string, object>;
            if (string.Equals(Str(role, "name"), roleName, StringComparison.OrdinalIgnoreCase))
            {
                haunterRole[Str(d, "guild_id")] = Str(role, "id");
                Log("Found the '" + roleName + "' role.");
            }
        }
        else if (t == "INTERACTION_CREATE") OnInteraction(d);
    }

    static void RoleScan(string gid, object[] roles)
    {
        if (roles == null) return;
        foreach (Dictionary<string, object> r in roles.OfType<Dictionary<string, object>>())
            if (string.Equals(Str(r, "name"), roleName, StringComparison.OrdinalIgnoreCase)) { haunterRole[gid] = Str(r, "id"); return; }
    }

    static void RegisterCommands(string gid, string gname)
    {
        var choices = Scares.Select(s => (object)new Dictionary<string, object> { { "name", s[1] }, { "value", s[0] } }).ToArray();
        var cmds = new object[] {
            new Dictionary<string, object> { { "name", "scare" }, { "description", "Scare the player (needs the " + roleName + " role)" }, { "type", 1 },
                { "options", new object[] { new Dictionary<string, object> { { "name", "type" }, { "description", "Which scare" }, { "type", 3 }, { "required", true }, { "choices", choices } } } } },
            new Dictionary<string, object> { { "name", "haunt-status" }, { "description", "Is the game running, and how much fear budget is left" }, { "type", 1 } },
            new Dictionary<string, object> { { "name", "haunt-panel" }, { "description", "Post a button panel for scares in this channel (admins)" }, { "type", 1 }, { "default_member_permissions", "8" } },
            new Dictionary<string, object> { { "name", "haunt-panic" }, { "description", "Stop everything and turn the Haunt mod off (admins)" }, { "type", 1 }, { "default_member_permissions", "8" } },
        };
        Http("PUT", Api + "/applications/" + appId + "/guilds/" + gid + "/commands", Json.Serialize(cmds), true);
        Log("Server '" + gname + "': commands /scare /haunt-status /haunt-panel /haunt-panic ready. " +
            (haunterRole.ContainsKey(gid) ? "'" + roleName + "' role found." : "No role named '" + roleName + "' yet: create it and give it to the friends who may scare you (admins always can)."));
    }

    static bool IsAdmin(Dictionary<string, object> member)
    {
        ulong p;
        return ulong.TryParse(Str(member, "permissions"), out p) && (p & 0x8UL) != 0;
    }

    static bool HasRole(Dictionary<string, object> member, string gid)
    {
        string rid;
        if (gid == null || !haunterRole.TryGetValue(gid, out rid)) return false;
        var roles = member["roles"] as object[];
        return roles != null && roles.Any(r => r != null && r.ToString() == rid);
    }

    static void OnInteraction(Dictionary<string, object> d)
    {
        string id = Str(d, "id"), tok = Str(d, "token"), gid = Str(d, "guild_id");
        int type = Convert.ToInt32(d["type"]);
        var data = d["data"] as Dictionary<string, object>;
        var member = d.ContainsKey("member") ? d["member"] as Dictionary<string, object> : null;
        if (member == null) { Reply(id, tok, "Use HauntBot in the server, not in direct messages.", true); return; }
        var user = member["user"] as Dictionary<string, object>;
        string uid = Str(user, "id");
        string uname = Str(user, "global_name") ?? Str(user, "username") ?? "friend";
        bool admin = IsAdmin(member);
        string scare = null;

        if (type == 2)
        {
            string name = Str(data, "name");
            if (name == "scare")
            {
                var opts = data["options"] as object[];
                if (opts != null && opts.Length > 0) scare = Str(opts[0] as Dictionary<string, object>, "value");
            }
            else if (name == "haunt-status") { Reply(id, tok, StatusText(), true); return; }
            else if (name == "haunt-panel")
            {
                if (!admin) { Reply(id, tok, "Only server admins can post the panel.", true); return; }
                PostPanel(id, tok);
                Log(uname + " posted the scare panel.");
                return;
            }
            else if (name == "haunt-panic")
            {
                if (!admin) { Reply(id, tok, "Only server admins can use panic.", true); return; }
                WriteInbox("panic from=discord:" + Safe(uname));
                Reply(id, tok, "PANIC sent: everything stopped and the Haunt mod is off. The player turns it back on in their Haunt menu.", true);
                Log(uname + " pressed PANIC.");
                return;
            }
        }
        else if (type == 3)
        {
            string cid = Str(data, "custom_id") ?? "";
            if (cid.StartsWith("fx:")) scare = cid.Substring(3);
        }
        if (scare == null || !Scares.Any(s => s[0] == scare)) { Reply(id, tok, "Unknown scare.", true); return; }
        if (!admin && !HasRole(member, gid)) { Reply(id, tok, "You need the '" + roleName + "' role to scare the player.", true); return; }

        DateTime last;
        lock (lastUse)
        {
            if (!admin && lastUse.TryGetValue(uid, out last) && (DateTime.UtcNow - last).TotalSeconds < cooldown)
            {
                Reply(id, tok, "Easy, wait " + Math.Ceiling(cooldown - (DateTime.UtcNow - last).TotalSeconds) + " s before your next scare.", true);
                return;
            }
            lastUse[uid] = DateTime.UtcNow;
        }
        long age;
        ReadStatus(out age);
        if (age > 15) { Reply(id, tok, "The player's game is not running (or the Haunt mod is not loaded) right now.", true); return; }

        int rid = Interlocked.Increment(ref requestId);
        Http("POST", Api + "/interactions/" + id + "/" + tok + "/callback", "{\"type\":5,\"data\":{\"flags\":64}}", false);
        WriteInbox("fx " + scare + " from=discord:" + Safe(uname) + " id=" + rid);
        string answer = null;
        for (int i = 0; i < 16 && answer == null; i++) { Thread.Sleep(250); answer = FindResult(rid); }
        string text = answer ?? "Sent, but the game did not answer yet (loading or a long pause?).";
        Http("PATCH", Api + "/webhooks/" + appId + "/" + tok + "/messages/@original", Json.Serialize(new Dictionary<string, object> { { "content", text } }), false);
        Log(uname + " -> " + scare + ": " + text);
    }

    static void PostPanel(string id, string tok)
    {
        var rows = new List<object>();
        for (int i = 0; i < Scares.Length; i += 4)
        {
            var buttons = Scares.Skip(i).Take(4).Select(s => (object)new Dictionary<string, object> {
                { "type", 2 }, { "style", s[0] == "hunt" ? 4 : s[0] == "random" ? 1 : 2 }, { "label", s[1] }, { "custom_id", "fx:" + s[0] } }).ToArray();
            rows.Add(new Dictionary<string, object> { { "type", 1 }, { "components", buttons } });
        }
        var data = new Dictionary<string, object> {
            { "content", "**Haunt panel.** Press a button to scare the player. You need the '" + roleName + "' role. Every scare costs fear budget that refills over time; when it runs out, the game says no. Only you see the answer." },
            { "components", rows.ToArray() } };
        Http("POST", Api + "/interactions/" + id + "/" + tok + "/callback", Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", data } }), false);
    }

    // ---------------------------------------------------------------- files shared with the game mod
    static string Safe(string name)
    {
        var sb = new StringBuilder();
        foreach (char c in name) sb.Append(char.IsLetterOrDigit(c) || c == '_' || c == '-' || c == '.' ? c : '_');
        string s = sb.ToString();
        return s.Length == 0 ? "friend" : s.Length > 32 ? s.Substring(0, 32) : s;
    }

    static void WriteInbox(string line)
    {
        for (int i = 0; ; i++)
        {
            try
            {
                lock (fileLock)
                using (var f = new FileStream(InboxFile, FileMode.Append, FileAccess.Write, FileShare.ReadWrite | FileShare.Delete))
                {
                    byte[] b = Encoding.UTF8.GetBytes(line + "\n");
                    f.Write(b, 0, b.Length);
                }
                return;
            }
            catch (IOException) { if (i >= 10) throw; Thread.Sleep(50); }
        }
    }

    static Dictionary<string, string> ReadStatus(out long age)
    {
        var m = new Dictionary<string, string>();
        age = long.MaxValue;
        try
        {
            string text;
            using (var f = new FileStream(StatusFile, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var r = new StreamReader(f, Encoding.UTF8)) text = r.ReadToEnd();
            foreach (string line in text.Split('\n'))
            {
                int eq = line.IndexOf('=');
                if (eq < 1) continue;
                string k = line.Substring(0, eq), v = line.Substring(eq + 1).TrimEnd('\r');
                if (k == "result") { int sp = v.IndexOf(' '); if (sp > 0) m["result_" + v.Substring(0, sp)] = v.Substring(sp + 1); }
                else m[k] = v;
            }
            long t;
            if (m.ContainsKey("time") && long.TryParse(m["time"], out t)) age = DateTimeOffset.UtcNow.ToUnixTimeSeconds() - t;
        }
        catch (IOException) { }
        return m;
    }

    static string FindResult(int rid)
    {
        long age;
        var m = ReadStatus(out age);
        string r;
        if (!m.TryGetValue("result_" + rid, out r)) return null;
        bool ok = r.StartsWith("1 ");
        string msg = r.Length > 2 ? r.Substring(2) : "";
        string budget = m.ContainsKey("budget") ? " Fear budget now " + m["budget"] + "/" + (m.ContainsKey("budget_max") ? m["budget_max"] : "?") + "." : "";
        return (ok ? "Done: " : "Did not happen: ") + msg + "." + budget;
    }

    static string StatusText()
    {
        long age;
        var m = ReadStatus(out age);
        if (age > 15) return "The player's game is not running (or the Haunt mod is not loaded) right now.";
        string s = m.ContainsKey("enabled") && m["enabled"] == "1" ? "Haunt is ON." : "Haunt is OFF in the player's menu (scares are refused).";
        if (m.ContainsKey("allow_discord") && m["allow_discord"] == "0") s += " Discord scares are turned off.";
        return s + " Fear budget " + (m.ContainsKey("budget") ? m["budget"] : "?") + "/" + (m.ContainsKey("budget_max") ? m["budget_max"] : "?") + ".";
    }
}
