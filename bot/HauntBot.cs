// HauntBot: the optional Discord companion of the Haunt mod for Voices of the Void.
//
// What it does: logs in to Discord as YOUR bot, adds the /scare, /haunt-panel, /haunt-status and /haunt-panic
// commands to your server, and when a friend with the Haunter role uses them, it appends one line such as
// "fx flicker from=discord:Bob id=12" to %LOCALAPPDATA%\VotV\haunt_inbox.txt. The Haunt game mod reads that file;
// the game mod itself has no network code. Replies come from %LOCALAPPDATA%\VotV\haunt_status.txt.
//
// Network: only Discord (gateway.discord.gg, discord.com, and cdn.discordapp.com for soundboard sounds and the voice
// clips friends attach), only while this window is open. With "Mute Discord during soundboard" on (Haunt menu) it
// mutes only Discord's own audio in the Windows volume mixer for the few seconds a soundboard sound plays. It never joins a voice call and never hears anyone's voice.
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
using System.Runtime.InteropServices;
using System.Web.Script.Serialization;
using System.Windows.Media;
using System.Windows.Threading;

[assembly: System.Reflection.AssemblyTitle("HauntBot")]
[assembly: System.Reflection.AssemblyDescription("Discord companion for the Haunt mod (Voices of the Void). Writes scare commands to a local file.")]
[assembly: System.Reflection.AssemblyProduct("Haunt")]
[assembly: System.Reflection.AssemblyVersion("1.2.1.0")]

class FatalException : Exception { public FatalException(string m) : base(m) { } }

static class HauntBot
{
    const string Version = "1.2.1";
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
    static int sbCooldown = 3;          // seconds between one friend's soundboard sounds reaching the game
    static string voiceChannel = "";    // only soundboard sounds from this voice channel id (empty = any channel)
    static int maxClipMb = 8;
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
            else if (k == "soundboard_cooldown") { int c; if (int.TryParse(v, out c)) sbCooldown = Math.Max(0, c); }
            else if (k == "voice_channel") voiceChannel = v;
        }
        Log("Settings from " + ConfigFile + ": role=" + roleName + ", cooldown=" + cooldown + " s per friend, token " + (token == "" ? "missing" : "set"));
    }

    static void SaveConfig()
    {
        File.WriteAllText(ConfigFile,
            "# HauntBot settings. Keep this file private: the token logs in as your bot.\r\n" +
            "token=" + token + "\r\nrole=" + roleName + "\r\ncooldown=" + cooldown + "\r\nsoundboard_cooldown=" + sbCooldown +
            "\r\n# voice_channel=<channel id>: only soundboard sounds played in that voice channel (empty = any)\r\nvoice_channel=" + voiceChannel + "\r\n");
    }

    static void AskToken()
    {
        Console.WriteLine("=== First start: HauntBot needs your bot's TOKEN (a password for your bot) ===");
        Console.WriteLine(" 1. Open https://discord.com/developers/applications and log in with Discord.");
        Console.WriteLine("    (Press O now to open that page in your browser.)");
        Console.WriteLine(" 2. New Application (top right), name it Haunt, tick the box, Create.");
        Console.WriteLine(" 3. Left menu: Bot > Reset Token > Yes, do it! > Copy.");
        Console.WriteLine(" 4. Come back here and paste it: RIGHT-CLICK in this window (or Ctrl+V), then press Enter.");
        Console.WriteLine("    It shows as ***** on purpose. It is saved only on this PC: " + ConfigFile);
        Console.WriteLine("    Never give the token to anyone.");
        Console.WriteLine();
        while (true)
        {
            Console.Write("Paste token here: ");
            StringBuilder sb = new StringBuilder();
            while (true)
            {
                ConsoleKeyInfo k = Console.ReadKey(true);
                if (k.Key == ConsoleKey.Enter) break;
                if (k.Key == ConsoleKey.Backspace) { if (sb.Length > 0) { sb.Length--; Console.Write("\b \b"); } continue; }
                if (sb.Length == 0 && (k.KeyChar == 'o' || k.KeyChar == 'O'))
                {
                    OpenUrl("https://discord.com/developers/applications");
                    continue;
                }
                if (k.Key == ConsoleKey.V && (k.Modifiers & ConsoleModifiers.Control) != 0)
                {
                    string clip = ClipboardText();
                    foreach (char c in clip) if (!char.IsControl(c)) { sb.Append(c); Console.Write('*'); }
                    continue;
                }
                if (!char.IsControl(k.KeyChar)) { sb.Append(k.KeyChar); Console.Write('*'); }
            }
            Console.WriteLine();
            string t = sb.ToString().Trim().Trim('"');
            if (t.StartsWith("Bot ")) t = t.Substring(4).Trim();
            if (t == "") { Console.WriteLine("Nothing was pasted. Copy the token in the Developer Portal first (Bot > Reset Token > Copy)."); continue; }
            Console.WriteLine("Checking the token with Discord (" + t.Length + " characters)...");
            token = t;
            try
            {
                var me = Json.DeserializeObject(Http("GET", Api + "/users/@me", null, true)) as Dictionary<string, object>;
                Log("Token works: your bot is called " + Str(me, "username") + ".");
                SaveConfig();
                string invite = "https://discord.com/oauth2/authorize?client_id=" + Str(me, "id") + "&scope=bot%20applications.commands&permissions=0";
                Console.WriteLine();
                Console.WriteLine("=== Next: add the bot to your server ===");
                Console.WriteLine("Your browser opens the invite page now: pick your server, click Authorize.");
                Console.WriteLine("(If it does not open, copy this link into your browser:)");
                Console.WriteLine("  " + invite);
                Console.WriteLine("Then in Discord: Server Settings > Roles > Create Role, name it Haunter, give it to your friends.");
                Console.WriteLine();
                OpenUrl(invite);
                return;
            }
            catch (Exception e)
            {
                token = "";
                Console.WriteLine(e.Message.Contains("401")
                    ? "Discord says that is not a valid token. Click Reset Token again, Copy, and paste the NEW one here."
                    : "Could not reach Discord to check the token (" + e.Message + "). Check the internet connection and try again.");
            }
        }
    }

    static void OpenUrl(string url)
    {
        try { System.Diagnostics.Process.Start(url); } catch (Exception e) { Console.WriteLine("Could not open the browser (" + e.Message + "). Open this link yourself: " + url); }
    }

    static string ClipboardText()
    {
        string text = "";
        var t = new Thread(() => { try { text = System.Windows.Clipboard.GetText(); } catch { } });
        t.SetApartmentState(ApartmentState.STA);
        t.Start();
        t.Join();
        return text ?? "";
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
                            { "token", token }, { "intents", 1 | 128 },   // GUILDS (servers, roles, commands) + GUILD_VOICE_STATES (soundboard plays). No message content, no voice audio.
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
        else if (t == "VOICE_CHANNEL_EFFECT_SEND") OnSoundboard(d);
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
            new Dictionary<string, object> { { "name", "voice" }, { "description", "Your voice clip plays in the player's game from a random spot (needs the " + roleName + " role)" }, { "type", 1 },
                { "options", new object[] { new Dictionary<string, object> { { "name", "clip" }, { "description", "Audio file (mp3, wav, m4a), first seconds are played" }, { "type", 11 }, { "required", true } } } } },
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
            else if (name == "voice") { OnVoiceClip(id, tok, gid, uid, uname, admin, member, data); return; }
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

    // ---------------------------------------------------------------- soundboard and voice clips in 3D
    // Discord sends VOICE_CHANNEL_EFFECT_SEND when someone in a voice channel plays a soundboard sound (stock, this
    // server's, or another server's with Nitro): it carries the sound id, and the sound file is public on Discord's
    // CDN. The game can't load mp3 files at runtime, so HauntBot plays the file itself (Windows audio), at the spot
    // the Haunt mod picked, panned and faded from the head position the mod writes to haunt_pose.txt.
    static readonly Dictionary<string, DateTime> lastSound = new Dictionary<string, DateTime>();
    static readonly Dictionary<string, KeyValuePair<bool, DateTime>> roleCache = new Dictionary<string, KeyValuePair<bool, DateTime>>();

    static bool MemberMayScare(string gid, string uid)
    {
        string key = gid + "/" + uid;
        KeyValuePair<bool, DateTime> c;
        lock (roleCache) if (roleCache.TryGetValue(key, out c) && (DateTime.UtcNow - c.Value).TotalMinutes < 5) return c.Key;
        bool ok = false;
        try
        {
            var m = Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid + "/members/" + uid, null, true)) as Dictionary<string, object>;
            ok = HasRole(m, gid);
            if (!ok)
            {
                var g = Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid, null, true)) as Dictionary<string, object>;
                ok = Str(g, "owner_id") == uid;
            }
        }
        catch (Exception e) { Log("Could not check the role of a soundboard user: " + e.Message); }
        lock (roleCache) roleCache[key] = new KeyValuePair<bool, DateTime>(ok, DateTime.UtcNow);
        return ok;
    }

    static void OnSoundboard(Dictionary<string, object> d)
    {
        string sid = Str(d, "sound_id"), gid = Str(d, "guild_id"), uid = Str(d, "user_id"), ch = Str(d, "channel_id");
        if (sid == null || sid == "0") return;   // emoji reaction, no sound
        if (voiceChannel != "" && ch != voiceChannel) return;
        // Mute Discord on this PC first (the sound already plays in the call), so the player hears it only in the game.
        long age0;
        var st0 = ReadStatus(out age0);
        bool mute = age0 <= 15 && !(st0.ContainsKey("mute_discord") && st0["mute_discord"] == "0");
        if (mute) DiscordMute.Hold();
        bool handedOver = false;
        try
        {
            handedOver = Soundboard(sid, gid, uid, d, mute);
        }
        finally { if (mute && !handedOver) DiscordMute.Release(); }
    }

    // Returns true when the player took over the mute (it releases it when the sound ends).
    static bool Soundboard(string sid, string gid, string uid, Dictionary<string, object> d, bool mute)
    {
        if (!MemberMayScare(gid, uid)) return false;
        lock (lastSound)
        {
            DateTime last;
            if (lastSound.TryGetValue(uid, out last) && (DateTime.UtcNow - last).TotalSeconds < sbCooldown) return false;
            lastSound[uid] = DateTime.UtcNow;
        }
        long age;
        ReadStatus(out age);
        if (age > 15) return false;
        double vol = 1;
        try { vol = Convert.ToDouble(d["sound_volume"]); } catch { }
        string file = Download("https://cdn.discordapp.com/soundboard-sounds/" + sid, "sb_" + sid, 4);
        if (file == null) return false;
        string who = "discord:" + Safe(UserName(gid, uid));
        double[] at;
        string text = RequestScare("soundboard", who, out at);
        Log(who + " soundboard " + sid + " -> " + text);
        if (at == null) return false;
        Player.Play(file, at, vol, 30, mute ? new Action(DiscordMute.Release) : null);
        return true;
    }

    static string UserName(string gid, string uid)
    {
        try
        {
            var m = Json.DeserializeObject(Http("GET", Api + "/guilds/" + gid + "/members/" + uid, null, true)) as Dictionary<string, object>;
            var u = m["user"] as Dictionary<string, object>;
            return Str(m, "nick") ?? Str(u, "global_name") ?? Str(u, "username") ?? "friend";
        }
        catch { return "friend"; }
    }

    static void OnVoiceClip(string id, string tok, string gid, string uid, string uname, bool admin, Dictionary<string, object> member, Dictionary<string, object> data)
    {
        if (!admin && !HasRole(member, gid)) { Reply(id, tok, "You need the '" + roleName + "' role to scare the player.", true); return; }
        long age;
        ReadStatus(out age);
        if (age > 15) { Reply(id, tok, "The player's game is not running (or the Haunt mod is not loaded) right now.", true); return; }
        Dictionary<string, object> att = null;
        try
        {
            var opts = data["options"] as object[];
            string aid = Str(opts[0] as Dictionary<string, object>, "value");
            att = ((data["resolved"] as Dictionary<string, object>)["attachments"] as Dictionary<string, object>)[aid] as Dictionary<string, object>;
        }
        catch { }
        if (att == null) { Reply(id, tok, "Attach an audio file.", true); return; }
        string ctype = Str(att, "content_type") ?? "";
        long size = 0; long.TryParse(Str(att, "size"), out size);
        if (!ctype.StartsWith("audio/")) { Reply(id, tok, "That is not an audio file (mp3, wav or m4a work best).", true); return; }
        if (size > maxClipMb * 1024L * 1024L) { Reply(id, tok, "That clip is too big (max " + maxClipMb + " MB).", true); return; }
        Http("POST", Api + "/interactions/" + id + "/" + tok + "/callback", "{\"type\":5,\"data\":{\"flags\":64}}", false);
        string file = Download(Str(att, "url"), "voice_" + Str(att, "id"), maxClipMb);
        string text;
        double[] at = null;
        if (file == null) text = "Could not download the clip.";
        else text = RequestScare("voice", "discord:" + Safe(uname), out at);
        if (at != null)
        {
            long a2; var st = ReadStatus(out a2);
            int secs = 10; if (st.ContainsKey("voice_seconds")) int.TryParse(st["voice_seconds"], out secs);
            Player.Play(file, at, 1, secs, null);
        }
        Http("PATCH", Api + "/webhooks/" + appId + "/" + tok + "/messages/@original", Json.Serialize(new Dictionary<string, object> { { "content", text } }), false);
        Log(uname + " -> voice clip: " + text);
    }

    // Asks the game mod (budget, cooldowns, switches); returns the reply text, and the spot when it said yes.
    static string RequestScare(string scare, string who, out double[] at)
    {
        at = null;
        int rid = Interlocked.Increment(ref requestId);
        WriteInbox("fx " + scare + " from=" + who + " id=" + rid);
        for (int i = 0; i < 16; i++)
        {
            Thread.Sleep(250);
            string answer = FindResult(rid);
            if (answer == null) continue;
            long age;
            var m = ReadStatus(out age);
            string pl;
            if (m.TryGetValue("place_" + rid, out pl))
            {
                var parts = pl.Split(' ');
                double x, y, z;
                if (parts.Length >= 3 && double.TryParse(parts[0], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out x)
                    && double.TryParse(parts[1], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out y)
                    && double.TryParse(parts[2], System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out z))
                    at = new[] { x, y, z };
            }
            return answer;
        }
        return "Sent, but the game did not answer yet (loading or a long pause?).";
    }

    // Downloads to %LOCALAPPDATA%\VotV\haunt_sounds\<name>.<ext> (kept as a cache). Null on failure.
    static string Download(string url, string name, int maxMb)
    {
        string dir = Path.Combine(Dir, "haunt_sounds");
        Directory.CreateDirectory(dir);
        foreach (string ext in new[] { ".mp3", ".ogg", ".wav", ".m4a" })
            if (File.Exists(Path.Combine(dir, name + ext))) return Path.Combine(dir, name + ext);
        try
        {
            var req = (HttpWebRequest)WebRequest.Create(url);
            req.UserAgent = "DiscordBot (HauntBot, " + Version + ")";
            using (var resp = (HttpWebResponse)req.GetResponse())
            {
                string ct = (resp.ContentType ?? "").ToLowerInvariant();
                string ext = ct.Contains("ogg") ? ".ogg" : ct.Contains("wav") ? ".wav" : ct.Contains("mp4") || ct.Contains("m4a") || ct.Contains("aac") ? ".m4a" : ".mp3";
                string path = Path.Combine(dir, name + ext);
                using (var src = resp.GetResponseStream())
                using (var dst = new MemoryStream())
                {
                    byte[] buf = new byte[65536]; int n;
                    while ((n = src.Read(buf, 0, buf.Length)) > 0) { dst.Write(buf, 0, n); if (dst.Length > maxMb * 1024L * 1024L) throw new Exception("file too big"); }
                    File.WriteAllBytes(path, dst.ToArray());
                }
                return path;
            }
        }
        catch (Exception e) { Log("Download failed: " + e.Message); return null; }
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
                if (k == "result" || k == "place") { int sp = v.IndexOf(' '); if (sp > 0) m[k + "_" + v.Substring(0, sp)] = v.Substring(sp + 1); }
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

// Plays sound files with Windows' own media player (WPF MediaPlayer: mp3, wav, m4a; ogg when Windows has the
// codec), placed in the game world: left/right balance from where the sound is relative to the player's head yaw,
// volume from distance (a bit quieter behind). Updated 10 times a second from haunt_pose.txt, which the Haunt mod
// writes while such a sound plays. Stops at the end of the file, after maxSeconds, or when Haunt is turned off (PANIC).
static class Player
{
    static Dispatcher ui;
    static readonly object startLock = new object();

    static Dispatcher Ui()
    {
        lock (startLock)
        {
            if (ui != null) return ui;
            var ready = new ManualResetEvent(false);
            var t = new Thread(() => { ui = Dispatcher.CurrentDispatcher; ready.Set(); Dispatcher.Run(); });
            t.SetApartmentState(ApartmentState.STA);
            t.IsBackground = true;
            t.Start();
            ready.WaitOne();
            return ui;
        }
    }

    static string PoseFile = Path.Combine(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV"), "haunt_pose.txt");
    static string StatusFile = Path.Combine(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV"), "haunt_status.txt");

    static double[] Pose()
    {
        try
        {
            string text;
            using (var f = new FileStream(PoseFile, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var r = new StreamReader(f)) text = r.ReadToEnd();
            var p = text.Trim().Split(' ');
            var ci = System.Globalization.CultureInfo.InvariantCulture;
            return new[] { double.Parse(p[0], ci), double.Parse(p[1], ci), double.Parse(p[2], ci), double.Parse(p[3], ci) };
        }
        catch { return null; }
    }

    static string StatusValue(string key)
    {
        try
        {
            string text;
            using (var f = new FileStream(StatusFile, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var r = new StreamReader(f)) text = r.ReadToEnd();
            foreach (string line in text.Split('\n'))
                if (line.StartsWith(key + "=")) return line.Substring(key.Length + 1).Trim();
        }
        catch { }
        return null;
    }

    public static void Play(string file, double[] at, double soundVolume, int maxSeconds, Action onDone)
    {
        string vs = StatusValue("volume");
        double gameVol = 0.8;
        if (vs != null) double.TryParse(vs, System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out gameVol);
        Ui().BeginInvoke(new Action(() =>
        {
            var mp = new MediaPlayer();
            var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) };
            DateTime start = DateTime.UtcNow;
            bool done = false;
            Action stop = () =>
            {
                if (done) return;
                done = true; timer.Stop(); mp.Stop(); mp.Close();
                if (onDone != null) System.Threading.Tasks.Task.Run(onDone);
            };
            Action place = () =>
            {
                var pose = Pose();
                if (pose == null) return;
                double dx = at[0] - pose[0], dy = at[1] - pose[1], dz = at[2] - pose[2];
                double dist = Math.Sqrt(dx * dx + dy * dy + dz * dz) / 100.0;   // m
                double rel = (Math.Atan2(dy, dx) * 180 / Math.PI - pose[3]) * Math.PI / 180;   // 0 = ahead, +90 deg = right
                double near = Math.Min(1.0, 2.5 / Math.Max(dist, 0.5));                      // full volume within 2.5 m
                double behind = 0.8 + 0.2 * Math.Cos(rel);                                     // a little duller behind
                mp.Balance = Math.Max(-1, Math.Min(1, Math.Sin(rel) * Math.Min(1, 0.4 + dist / 6)));
                mp.Volume = Math.Max(0, Math.Min(1, 0.9 * gameVol * soundVolume * Math.Max(0.12, near) * behind));
            };
            mp.MediaEnded += (s, e) => stop();
            mp.MediaFailed += (s, e) => { HauntBotLog.Write("Windows could not play " + Path.GetFileName(file) + " (" + (e.ErrorException != null ? e.ErrorException.Message : "unknown error") + "). mp3 and wav always work; ogg needs Windows' free Web Media Extensions."); stop(); };
            timer.Tick += (s, e) =>
            {
                if ((DateTime.UtcNow - start).TotalSeconds > maxSeconds || StatusValue("enabled") == "0") { stop(); return; }
                place();
            };
            mp.Open(new Uri(file));
            place();
            mp.Play();
            timer.Start();
        }));
    }
}

static class HauntBotLog
{
    public static void Write(string s)
    {
        Console.WriteLine(DateTime.Now.ToString("HH:mm:ss ") + s);
    }
}

// Mutes Discord's own sound on this PC (Windows volume mixer, every output device) while a soundboard sound plays
// in the game, then puts each Discord audio session back exactly as it was (a session the player muted stays muted).
// Never touches any other app. Safety: whatever happens, Discord is unmuted 8 s after the last mute began.
static class DiscordMute
{
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumeratorCo { }

    [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator
    {
        [PreserveSig] int EnumAudioEndpoints(int dataFlow, int stateMask, out IMMDeviceCollection devices);
    }

    [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceCollection
    {
        [PreserveSig] int GetCount(out uint count);
        [PreserveSig] int Item(uint index, out IMMDevice device);
    }

    [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice
    {
        [PreserveSig] int Activate(ref Guid iid, int clsCtx, IntPtr activationParams, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
    }

    [ComImport, Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionManager2
    {
        [PreserveSig] int GetAudioSessionControl(IntPtr groupingParam, int flags, out IntPtr control);
        [PreserveSig] int GetSimpleAudioVolume(IntPtr groupingParam, int flags, out IntPtr volume);
        [PreserveSig] int GetSessionEnumerator(out IAudioSessionEnumerator sessions);
    }

    [ComImport, Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionEnumerator
    {
        [PreserveSig] int GetCount(out int count);
        [PreserveSig] int GetSession(int index, out IAudioSessionControl2 session);
    }

    [ComImport, Guid("bfb7ff88-7239-4fc9-8fa2-07c950be9c6d"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioSessionControl2
    {
        [PreserveSig] int GetState(out int state);
        [PreserveSig] int GetDisplayName(out IntPtr name);
        [PreserveSig] int SetDisplayName(IntPtr name, IntPtr ctx);
        [PreserveSig] int GetIconPath(out IntPtr path);
        [PreserveSig] int SetIconPath(IntPtr path, IntPtr ctx);
        [PreserveSig] int GetGroupingParam(out Guid g);
        [PreserveSig] int SetGroupingParam(IntPtr g, IntPtr ctx);
        [PreserveSig] int RegisterAudioSessionNotification(IntPtr n);
        [PreserveSig] int UnregisterAudioSessionNotification(IntPtr n);
        [PreserveSig] int GetSessionIdentifier(out IntPtr id);
        [PreserveSig] int GetSessionInstanceIdentifier(out IntPtr id);
        [PreserveSig] int GetProcessId(out uint pid);
    }

    [ComImport, Guid("87CE5498-68D6-44E5-9215-6F7D5A44B8E8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ISimpleAudioVolume
    {
        [PreserveSig] int SetMasterVolume(float level, ref Guid ctx);
        [PreserveSig] int GetMasterVolume(out float level);
        [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute, ref Guid ctx);
        [PreserveSig] int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
    }

    static readonly object gate = new object();
    static int holds = 0;
    static int generation = 0;
    static List<ISimpleAudioVolume> muted = new List<ISimpleAudioVolume>();
    static Thread worker;
    static readonly Queue<Action> jobs = new Queue<Action>();

    // COM audio objects live on one MTA thread of their own.
    static void Run(Action a)
    {
        lock (jobs)
        {
            jobs.Enqueue(a);
            if (worker == null)
            {
                worker = new Thread(() =>
                {
                    while (true)
                    {
                        Action j;
                        lock (jobs) { while (jobs.Count == 0) Monitor.Wait(jobs); j = jobs.Dequeue(); }
                        try { j(); } catch (Exception e) { HauntBotLog.Write("Discord mute: " + e.Message); }
                    }
                });
                worker.SetApartmentState(ApartmentState.MTA);
                worker.IsBackground = true;
                worker.Start();
            }
            Monitor.Pulse(jobs);
        }
    }

    static List<ISimpleAudioVolume> DiscordSessions()
    {
        var list = new List<ISimpleAudioVolume>();
        var en = (IMMDeviceEnumerator)new MMDeviceEnumeratorCo();
        IMMDeviceCollection devs;
        if (en.EnumAudioEndpoints(0, 1, out devs) != 0) return list;   // render devices, active
        uint n; devs.GetCount(out n);
        Guid iid = typeof(IAudioSessionManager2).GUID;
        for (uint i = 0; i < n; i++)
        {
            IMMDevice dev; if (devs.Item(i, out dev) != 0) continue;
            object o; if (dev.Activate(ref iid, 23, IntPtr.Zero, out o) != 0) continue;   // CLSCTX_ALL
            IAudioSessionEnumerator se; if (((IAudioSessionManager2)o).GetSessionEnumerator(out se) != 0) continue;
            int c; se.GetCount(out c);
            for (int k = 0; k < c; k++)
            {
                IAudioSessionControl2 ctl; if (se.GetSession(k, out ctl) != 0) continue;
                uint pid; if (ctl.GetProcessId(out pid) != 0 || pid == 0) continue;
                string name = "";
                try { name = System.Diagnostics.Process.GetProcessById((int)pid).ProcessName; } catch { }
                if (name.StartsWith("Discord", StringComparison.OrdinalIgnoreCase)) list.Add((ISimpleAudioVolume)ctl);
            }
        }
        return list;
    }

    public static void Hold()
    {
        int gen;
        lock (gate) { holds++; gen = ++generation; }
        Run(() =>
        {
            lock (gate)
            {
                if (holds == 0 || muted.Count > 0) return;
                Guid ctx = Guid.Empty;
                foreach (var v in DiscordSessions())
                {
                    bool was; v.GetMute(out was);
                    if (!was) { v.SetMute(true, ref ctx); muted.Add(v); }
                }
            }
        });
        System.Threading.Tasks.Task.Delay(8000).ContinueWith(t => { lock (gate) { if (generation != gen) return; holds = 0; } Unmute(); });
    }

    public static void Release()
    {
        lock (gate) { if (holds > 0) holds--; if (holds > 0) return; }
        Unmute();
    }

    static void Unmute()
    {
        Run(() =>
        {
            lock (gate)
            {
                if (holds > 0) return;
                Guid ctx = Guid.Empty;
                foreach (var v in muted) { try { v.SetMute(false, ref ctx); } catch { } }
                muted.Clear();
            }
        });
    }
}
