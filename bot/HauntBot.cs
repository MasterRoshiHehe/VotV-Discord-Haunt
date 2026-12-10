// HauntBot: the optional Discord companion of the Haunt mod for Voices of the Void.
//
// What it does: logs in to Discord as YOUR bot, adds the /spook1../spook10, /voice, /haunt-cancel, /haunt-panel, /haunt-status and /haunt-panic
// commands to your server, and when a friend with the Haunter role uses them, it appends one line such as
// "fx flicker from=discord:Bob id=12" to %LOCALAPPDATA%\VotV\haunt_inbox.txt. The Haunt game mod reads that file;
// the game mod itself has no network code. Replies come from %LOCALAPPDATA%\VotV\haunt_status.txt.
//
// Network: only Discord (gateway.discord.gg, discord.com, and cdn.discordapp.com for soundboard sounds and the voice
// clips friends attach), only while this window is open. "Check for updates" (on by default since 1.9.20, untick to
// stop): it asks api.github.com for this project's newest release number and changelog at start and every 6 hours;
// only "Update now" + Yes downloads that release from github.com (HauntBot, and the Haunt mod in the mod manager
// folder it found or you picked, after a backup; both checked against the release's SHA256SUMS.txt). Nothing about you or your PC is sent (no token, no ids, no telemetry). With "Mute Discord during soundboard" on (Haunt menu) it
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
using System.Drawing;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("HauntBot")]
[assembly: System.Reflection.AssemblyDescription("Discord companion for the Haunt mod (Voices of the Void). Writes scare commands to a local file.")]
[assembly: System.Reflection.AssemblyProduct("Haunt")]
[assembly: System.Reflection.AssemblyVersion("1.9.58.0")]

class FatalException : Exception { public FatalException(string m) : base(m) { } }

static partial class HauntBot
{
    internal const string Version = "1.9.88";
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
        new[] { "knock", "Knocking at a door" }, new[] { "email", "Creepy email" },
        new[] { "hunt", "HUNT (the big one)" }, new[] { "lights_out", "Lights out (whole base)" },
        new[] { "trip", "Trip them over" }, new[] { "flashlight_flicker", "Flicker their flashlight" },
        new[] { "tip", "Knock an item off a shelf" }, new[] { "moved", "Move an item while they look away" },
        new[] { "bang", "Loud bang from another room" }, new[] { "cupboard", "Open or slam a cupboard" },
        new[] { "cupboards", "Cupboards and lockers go crazy" },
        new[] { "water", "Turn on a tap or the shower" }, new[] { "light_on", "Switch on a light in a dark room" },
        new[] { "doorside", "Leave something behind a closed door" },
        new[] { "chase", "BIG: it comes for them (chase)" }, new[] { "false_hunt", "BIG: false hunt, then loud knocks" },
        new[] { "lockdown", "POOL: Lockdown: doors jam, alarms, HUNT" }, new[] { "storm", "POOL: Storm reveal (only in a storm)" },
        new[] { "dont_look", "BIG: it stands behind them, don't look" }, new[] { "mannequin", "BIG: mannequin moves when unseen" },
        new[] { "ceiling", "BIG: something in the ceiling (indoors only)" }, new[] { "eyes", "BIG: eyes in the dark" },
        new[] { "presence", "BIG: invisible presence follows them" }, new[] { "fog_hunt", "BIG: fog hunt (fog only)" },
        new[] { "atv_light", "ATV: headlights cut out (while riding)" }, new[] { "atv_moved", "ATV: parked ATV rolls a bit (far away)" },
        new[] { "atv_engine", "ATV: a second engine behind them (while riding)" },
        new[] { "interference", "BIG: something tall watches them (gets closer each time)" }, new[] { "asmongold", "Asmongold (roaches)" },
        new[] { "rearrange", "Moved things (shift while they're away)" }, new[] { "quiet", "Dead quiet, then one noise" },
        new[] { "watcher", "Watcher outside a window (night, indoors)" }, new[] { "vent_doll", "Doll head in a vent above them" },
        new[] { "mimic_steps", "Footsteps that copy theirs" }, new[] { "fake_safe", "Fake safe: scare, long quiet, small scare" },
        new[] { "lights_toward", "Lights go out room by room toward them" }, new[] { "dont_move", "Don't move: heartbeat, moving is punished" },
        new[] { "infrasound", "Infrasound: a low rumble" }, new[] { "red_light", "Red light with uneasy music" },
        new[] { "shadow_corner", "Shadow in the corner (seen only in flickers)" }, new[] { "jerky", "Jerky figure: closer each blink" },
        new[] { "lurker", "Lurker: a far figure comes and goes (10-15 min)" }, new[] { "lurker_now", "Lurker: show it now (lurker running)" },
        new[] { "lurker_end", "Lurker: end it now" }, new[] { "fake_out", "Fake-out: a HUNT build-up, then nothing" },
        new[] { "long_night", "POOL: The Long Night (about 5 min, ends with a HUNT)" }, new[] { "lurker_finale", "POOL: Lurker Finale (it comes for them)" },
        new[] { "nightfall", "POOL: Nightfall (the day turns to night for a while)" }, new[] { "nightfall_lights", "POOL: Lights out + nightfall" },
        new[] { "blackout", "POOL: Blackout (base power breaks down + nightfall)" },
        new[] { "clear_cd", "Clear all cooldowns (alone or with /haunt-pot)" },   // 1.9.65
        new[] { "clatter", "Kitchen clatter (stops when they look)" }, new[] { "cut_off", "Cut-off message (3 emails, the last one stops)" },   // 1.9.38 FNAF batch 1
        new[] { "wake_visitor", "Wake-up visitor (buy while they sleep)" }, new[] { "back_screen", "Back from the screen (while they use a computer)" },   // 1.9.43 FNAF batch 2
        new[] { "wake_steps", "Wake-up footsteps (buy while they sleep)" }, new[] { "screen_breath", "Breath when they leave the screen (while they use a computer)" }, new[] { "echo", "Echo: copies up to 3 sounds they make, from another room" }, new[] { "runner", "Runner: fast steps sprint at them (close a door!)" }, new[] { "echo_once", "Echo (small): copies one sound they make" }, new[] { "runner_past", "Runner going past: fast steps run by and away" }, new[] { "door_breath", "Breathing behind a closed door near them (they open it: lights die)" }, new[] { "hello", "Hello? A laugh, then their flashlight won't work" }, new[] { "door_breath_short", "Breathing behind a door (small, 8 s)" }, new[] { "hello_once", "Hello? A whisper and a laugh (small, no flashlight)" }, new[] { "lying_guide", "Lying guide: a calm email leads them into a trap" }, new[] { "chimes", "Countdown chimes: a light goes out with each chime" }, new[] { "guide_small", "Lying guide (small): an email sends them somewhere, a breath" }, new[] { "chimes_short", "Chimes (small): 3 chimes, 3 lights out" }, new[] { "static_follow", "Static creeps room to room toward them (lights stop it)" }, new[] { "static_short", "Static (small): creeps closer for a bit" }, new[] { "vent_fail", "Vent failure: an alarm, then hallucinations until they reboot it" }, new[] { "ready_beep", "Keep it ready: a computer beeps; it fails if they leave it" }, new[] { "vent_short", "Vent failure (small): alarm, 10 s of hallucinations" }, new[] { "ready_short", "Keep it ready (small): 30 s, lights go if they leave" }, new[] { "toy", "Toy in the dark: it comes closer while the flashlight is off it" }, new[] { "showtime", "Showtime: power out, a tune and eyes in the doorway" }, new[] { "toy_small", "Toy in the dark (small): 30 s, no sting" }, new[] { "showtime_short", "Showtime (small): power out, a short tune, no sting" }, new[] { "night_shift", "POOL: Night shift (3 min, every scare costs 1 less)" }, new[] { "friend_turns", "The friend turns: their Kerfur stares in the dark (needs a Kerfur)" }, new[] { "night_hour", "POOL: Short night shift (90 s, every scare costs 1 less)" }, new[] { "friend_glance", "The friend glances: their Kerfur turns its head to them (needs a Kerfur)" }, new[] { "noise", "Noise meter: their noise fills it, YOU decide when it strikes (5 min)" }, new[] { "shut_in", "BIG: Shut yourself in (knocks, then it searches the base)" }, new[] { "noise_short", "Noise meter (small): 2 min, no HUNT" }, new[] { "shut_short", "Shut yourself in (short): 15-18 s search, a breath if caught" }, new[] { "noise_tap", "Noise meter: tap toward their last noise (noise running)" }, new[] { "noise_unleash", "Noise meter: UNLEASH (from 50 %, HUNT from 75 %)" }, new[] { "noise_end", "Noise meter: end it quietly" },
        // 1.9.57 Sikke (sikke.lua, scares 97-107)
        new[] { "sk_shock", "Sikke: Get a SHOCK (big, base power on)" }, new[] { "sk_peek", "Sikke peeks from a doorway: What?" },
        new[] { "sk_dont", "Sikke: no don't do it (when they pick something up)" }, new[] { "sk_window", "Sikke's face at the window" },
        new[] { "sk_behind", "Sikke behind you: Heeere" }, new[] { "sk_closer", "Sikke: closer every time they look away (SHOCK)" },
        new[] { "sk_screen", "Sikke behind you at the computer (while they use one)" }, new[] { "sk_creep", "Sikke behind you, then closer and closer (SHOCK)" },
        new[] { "sk_hide", "Hide and Sikke (big, in the base)" }, new[] { "sk_field", "Sikke: field trip (big, outside)" },
        new[] { "sk_copy", "Sikke: copycat (lights and doors)" },
        new[] { "cam_watcher", "Camera: a figure stares into their security camera (waits for them to watch one)" },   // 1.9.74
        new[] { "cam_lens", "Camera: Sikke's face at the camera lens (waits for them to watch one)" },
        new[] { "sk_mann", "Sikke takes a mannequin's place behind them (waits for one within 3 m)" },   // 1.9.82
        new[] { "phone", "The phone: their desk phone rings, anything can happen when they answer" },   // 1.9.84
        new[] { "sk_chair", "Sikke sits in a chair they aren't looking at (gone when they look)" },   // 1.9.87
        new[] { "random", "Random scare" },
    };
    // NEW tag (user 2026-12-10): THE one list of spooks that are new, id -> version it was added. Discord, the window and
    // the phone app (PhInfo "new") all read it. Release rule (docs/NEW-SPOOKS.md): scripts/check-new-spooks.ps1 flags
    // entries older than the previous release; remove those, add the spooks this build adds.
    internal static readonly Dictionary<string, string> NewSpooks = new Dictionary<string, string> {
        { "sk_chair", "1.9.87" },
    };
    internal static bool IsNew(string id) { return id != null && NewSpooks.ContainsKey(id); }
    // Discord can't colour text: a yellow square + *NEW* (asterisks shown as typed in buttons/lists; escaped in messages)
    internal const string NewMark = "\U0001F7E8 *NEW* ", NewMarkMd = "\U0001F7E8 **\\*NEW\\*** ";
    internal static string DName(string id, string name) { return IsNew(id) ? NewMark + name : name; }
    static string Cap(string s, int n) { return s.Length > n ? s.Substring(0, n) : s; }
    // Prices (Spook Points) as in the Haunt mod's EFFECTS table; the running game's own values come from
    // haunt_status.txt (cost_<id>=n) and win over these.
    // The game's email senders (enum_emailChars, fixed in the game: no free names), index = value sent to the mod.
    internal static readonly string[] EmailFrom = { "Dr_Bao (the boss, with photo)", "Prof_Lea", "Auto (system messages)", "Dr_Max (with photo)", "Dr_Ken (with photo)",
        "Dr_Ena (with photo)", "Dr_Ula", "Dr_Ler", "user (blank sender)", "Dr_Noa" };
    static readonly Dictionary<string, int> DefaultCost = new Dictionary<string, int> {
        { "bang", 1 }, { "breath", 1 }, { "email", 1 }, { "knock", 1 }, { "sound", 1 }, { "soundboard", 1 },
        { "cupboard", 2 }, { "door", 2 }, { "flashlight_flicker", 2 }, { "flicker", 2 }, { "light_on", 2 }, { "moved", 2 },
        { "spawn", 2 }, { "sting", 3 }, { "switch", 3 }, { "throw", 3 }, { "tip", 2 }, { "voice", 2 },
        { "water", 2 }, { "figure", 3 }, { "ghost", 3 }, { "power", 3 }, { "stalker", 3 }, { "doorside", 4 },
        { "lights_out", 4 }, { "cupboards", 5 }, { "false_hunt", 5 }, { "presence", 6 }, { "ceiling", 6 }, { "dont_look", 6 },
        { "mannequin", 7 }, { "storm", 13 }, { "long_night", 18 }, { "lurker_finale", 16 }, { "nightfall", 15 }, { "nightfall_lights", 18 }, { "blackout", 20 }, { "clatter", 2 }, { "cut_off", 3 }, { "wake_visitor", 6 }, { "back_screen", 7 }, { "wake_steps", 3 }, { "screen_breath", 3 }, { "echo", 8 }, { "runner", 9 }, { "echo_once", 4 }, { "runner_past", 5 }, { "door_breath", 6 }, { "hello", 5 }, { "door_breath_short", 4 }, { "hello_once", 3 }, { "lying_guide", 8 }, { "chimes", 7 }, { "guide_small", 5 }, { "chimes_short", 4 }, { "static_follow", 6 }, { "static_short", 4 }, { "vent_fail", 7 }, { "ready_beep", 9 }, { "vent_short", 4 }, { "ready_short", 5 }, { "toy", 7 }, { "showtime", 10 }, { "toy_small", 4 }, { "showtime_short", 6 }, { "night_shift", 14 }, { "friend_turns", 5 }, { "night_hour", 11 }, { "friend_glance", 2 }, { "noise", 6 }, { "shut_in", 9 }, { "noise_short", 4 }, { "shut_short", 5 }, { "noise_tap", 1 }, { "noise_unleash", 2 }, { "noise_end", 0 }, { "eyes", 8 }, { "fog_hunt", 7 }, { "atv_light", 1 }, { "atv_moved", 1 }, { "atv_engine", 1 }, { "interference", 9 }, { "asmongold", 5 }, { "rearrange", 2 }, { "quiet", 3 }, { "watcher", 3 }, { "vent_doll", 3 }, { "mimic_steps", 4 }, { "fake_safe", 3 }, { "lights_toward", 5 }, { "dont_move", 4 }, { "infrasound", 2 }, { "red_light", 3 }, { "shadow_corner", 4 }, { "jerky", 7 }, { "lurker", 4 }, { "lurker_now", 1 }, { "lurker_end", 1 }, { "fake_out", 4 }, { "hunt", 8 }, { "trip", 8 },
        { "chase", 10 }, { "lockdown", 15 }, { "clear_cd", 10 },
        { "sk_shock", 12 }, { "sk_peek", 4 }, { "sk_dont", 2 }, { "sk_window", 5 }, { "sk_behind", 3 }, { "sk_closer", 7 },   // 1.9.57 Sikke
        { "sk_screen", 4 }, { "sk_creep", 8 }, { "sk_hide", 11 }, { "sk_field", 12 }, { "sk_copy", 10 },
        { "cam_watcher", 3 }, { "cam_lens", 5 }, { "sk_mann", 4 }, { "phone", 5 }, { "sk_chair", 4 } };   // 1.9.74 camera spooks

    static Dictionary<string, int> Prices()
    {
        long age;
        var p = new Dictionary<string, int>(DefaultCost);
        var m = ReadStatus(out age);
        // 1.9.53 (user: a friend's app showed Asmongold at 1, the game charges 5): haunt_status.txt stays on disk after the
        // game closes, so an old file (from a mod older than 1.9.43) kept old prices in the app for good. Its prices count
        // only while the game is running now; otherwise this version's prices (the same as the mod of this version).
        if (age > PriceFreshSeconds) return p;
        foreach (var kv in m)
        {
            int c;
            if (kv.Key.StartsWith("cost_") && int.TryParse(kv.Value, out c)) p[kv.Key.Substring(5)] = c;
        }
        return p;
    }
    const long PriceFreshSeconds = 120;

    // 1.9.53: prices sent to the other players' apps: "id:n,..." for every price that differs from DefaultCost (normally
    // only the teases), with this copy's version (botv) so the receiver knows which DefaultCost they are relative to.
    // 1.9.64: only prices that differ from DefaultCost after the game's price rule (big scares cheaper, heat); before,
    // the 1.9.61 rules changed ~100 prices and the list pushed the wallets and cooldowns out of the 1900-char status message.
    static string CostDiff()
    {
        long age;
        var m = ReadStatus(out age);
        string rule = m.ContainsKey("price_rule") ? m["price_rule"] : null;
        int d;
        return string.Join(",", Prices().Where(kv => !DefaultCost.TryGetValue(kv.Key, out d) || RuleCost(d, rule) != kv.Value).OrderBy(kv => kv.Key).Select(kv => kv.Key + ":" + kv.Value));
    }
    // price_rule=<above> <off %> <heat %> (mod 1.9.64): price above <above> gets <off %> off (rounded up), then x heat %
    internal static int RuleCost(int c, string rule)
    {
        if (string.IsNullOrEmpty(rule) || c <= 0) return c;
        var f = rule.Split(' ');
        double from, off, pct;
        var inv = System.Globalization.CultureInfo.InvariantCulture;
        if (f.Length < 3 || !double.TryParse(f[0], System.Globalization.NumberStyles.Float, inv, out from) ||
            !double.TryParse(f[1], System.Globalization.NumberStyles.Float, inv, out off) ||
            !double.TryParse(f[2], System.Globalization.NumberStyles.Float, inv, out pct)) return c;
        if (c > from && off > 0) c = Math.Max(1, (int)Math.Ceiling(c * (100 - off) / 100 - 1e-9));
        return Math.Max(1, (int)Math.Floor(c * pct / 100 + 0.5));
    }
    // A remote player's prices, as his game charges them (his game is the one that takes the points). Null = his
    // HauntBot is older than 1.9.53 (sends no prices).
    internal static Dictionary<string, int> RemotePrices(Remote r)
    {
        string diff;
        if (r == null || !r.Kv.TryGetValue("costs", out diff)) return null;
        var p = new Dictionary<string, int>(DefaultCost);   // a different botv: prices it didn't send are this version's (best guess)
        string rule;   // 1.9.64: prices it didn't send follow its price rule
        if (r.Kv.TryGetValue("price_rule", out rule)) foreach (var k in p.Keys.ToList()) p[k] = RuleCost(p[k], rule);
        foreach (var e in diff.Split(','))
        {
            int i = e.LastIndexOf(':'), c;
            if (i > 0 && int.TryParse(e.Substring(i + 1), out c)) p[e.Substring(0, i)] = c;
        }
        foreach (var kv in r.Kv) { int c; if (kv.Key.StartsWith("cost_payoff_") && int.TryParse(kv.Value, out c)) p[kv.Key.Substring(5)] = c; }
        return p;
    }

    // { id, "Name (n pts)" }, cheapest first, ties by name, "Random scare (varies)" last.
    static List<string[]> PricedScares(Dictionary<string, int> p)
    {
        var list = Scares.Where(s => s[0] != "random")
            .Select(s => { int c; return new { s = s, c = p.TryGetValue(s[0], out c) ? c : int.MaxValue }; })
            .OrderBy(x => x.c).ThenBy(x => x.s[1], StringComparer.OrdinalIgnoreCase)
            .Select(x => new[] { x.s[0], x.s[1] + " (" + (x.c == int.MaxValue ? "?" : x.c + (x.c == 1 ? " pt" : " pts")) + ")" })
            .ToList();
        list.Add(new[] { "random", "Random scare (varies)" });
        return list;
    }

    // 1.9.15 (user): one command per price, /spook1 ... /spook10, each with its scares as a plain list (Discord shows up
    // to 25 choices per option, so a price with more than 25 scares gets /spook2b, /spook2c ...). Random: /spook-random.
    static List<KeyValuePair<string, List<string[]>>> Tiers(Dictionary<string, int> p)
    {
        var res = new List<KeyValuePair<string, List<string[]>>>();
        var groups = Scares.Where(s => s[0] != "random" && !Pooled.Contains(s[0]))
            .GroupBy(s => { int c; return p.TryGetValue(s[0], out c) ? c : -1; }).OrderBy(g => g.Key);
        foreach (var g in groups)
        {
            var list = g.OrderBy(s => s[1], StringComparer.OrdinalIgnoreCase).ToList();
            string name = g.Key >= 0 ? "spook" + g.Key : "spook-other";
            for (int i = 0; i * 25 < list.Count; i++)
                res.Add(new KeyValuePair<string, List<string[]>>(name + (i == 0 ? "" : ((char)('a' + i)).ToString()), list.Skip(i * 25).Take(25).ToList()));
        }
        return res;
    }
    static bool IsSpook(string name) { return name != null && name.StartsWith("spook"); }
    // 1.9.33 search (Discord /spook and the window): each typed word scores against the scare's name and id. Word start 3,
    // inside 2, letters in order or one typo ("flshlight", "ghsot") 1, no match 0. Returns words matched * 10 + score.
    internal static int SearchScore(string query, string label, string id)
    {
        var words = (query ?? "").ToLowerInvariant().Split(new[] { ' ', ',', '_', '-' }, StringSplitOptions.RemoveEmptyEntries);
        if (words.Length == 0) return 1;
        string text = (label + " " + id.Replace('_', ' ')).ToLowerInvariant();
        var parts = text.Split(new[] { ' ', ',', '_', '-', '(', ')', ':', '+' }, StringSplitOptions.RemoveEmptyEntries);
        int matched = 0, score = 0;
        foreach (var w in words)
        {
            int best = parts.Any(p => p.StartsWith(w)) ? 3 : text.Contains(w) ? 2
                : w.Length >= 3 && parts.Any(p => OneTypo(w, p.Length > w.Length + 1 ? p.Substring(0, w.Length) : p) || InOrder(w, p)) ? 1 : 0;
            if (best > 0) { matched++; score += best; }
        }
        return matched == 0 ? 0 : matched * 10 + score;
    }
    static bool InOrder(string w, string p) { int i = 0; foreach (char c in p) if (i < w.Length && c == w[i]) i++; return i == w.Length && p.Length <= w.Length * 2; }
    static bool OneTypo(string a, string b)
    {
        if (Math.Abs(a.Length - b.Length) > 1) return false;
        int i = 0, j = 0, d = 0;
        while (i < a.Length && j < b.Length)
        {
            if (a[i] == b[j]) { i++; j++; continue; }
            if (++d > 1) return false;
            if (a.Length > b.Length) i++; else if (b.Length > a.Length) j++;
            else if (i + 1 < a.Length && j + 1 < b.Length && a[i] == b[j + 1] && a[i + 1] == b[j]) { i += 2; j += 2; }   // swapped letters
            else { i++; j++; }
        }
        return d + (a.Length - i) + (b.Length - j) <= 1;
    }
    // every scare a friend can buy with /spook (all prices, teases too; not pot-only ones, voice or soundboard), "Name (n pts)", cheapest first
    static List<string[]> SpookSearchList(Dictionary<string, int> p)
    {
        int c = 0;
        var l = PricedScares(p).Where(x => !Pooled.Contains(x[0]) && x[0] != "voice" && x[0] != "soundboard" && x[0] != "random").ToList();
        l.AddRange(Teases.Select(x => new[] { x[0], x[1] + " (" + (p.TryGetValue(x[0], out c) ? c + (c == 1 ? " pt" : " pts") : "?") + ")" }));
        l.Add(new[] { "random", "Random scare (varies)" });
        return l;
    }
    // 1.9.17 pool-only spooks (cost 13-18): only through /haunt-pot, a second friend confirms, the mod runs one at a time
    internal static readonly string[] Pooled = { "long_night", "lurker_finale", "lockdown", "storm", "nightfall", "nightfall_lights", "blackout", "night_shift", "night_hour" };   // 1.9.34 nightfalls
    // 1.9.29 teases (mod tease.lua, docs/TEASES.md): tease_<theme> = a harmless sound from one of the base's machines
    // (sometimes the real scare follows), payoff_<theme> = that real scare (cheaper while the theme is armed),
    // spook_<theme> = both in one purchase. Own commands /spook-tease, /spook-payoff, /spook-bundle, not /spook1..10:
    // payoff prices change while a theme is armed, which must not re-register the commands (PriceKey skips them).
    internal static readonly string[] TeaseThemes = { "servers", "terminal", "clock", "kitchen", "door", "atv", "insanity" };
    static readonly Dictionary<string, string> TeaseWhat = new Dictionary<string, string> {
        { "servers", "the server hum dips" }, { "terminal", "clicks at an empty computer" }, { "clock", "a clock ticks where there is none" }, { "kitchen", "a fridge door slams" },
        { "door", "a knock, then the door tries to open" }, { "atv", "a second ATV engine far behind" }, { "insanity", "a hallucination sound" } };
    static readonly Dictionary<string, string> PayoffWhat = new Dictionary<string, string> {
        { "servers", "power cut" }, { "terminal", "power cut" }, { "clock", "a bang" }, { "kitchen", "a tap turns on" },
        { "door", "something left behind a door" }, { "atv", "ATV scare" }, { "insanity", "footsteps walk up behind them" } };
    internal static readonly string[][] Teases = TeaseThemes.SelectMany(t => new[] {
        new[] { "tease_" + t, "Tease: " + TeaseWhat[t] },
        new[] { "payoff_" + t, "Payoff (" + t + "): " + PayoffWhat[t] },
        new[] { "spook_" + t, "Tease + payoff (" + t + "): " + TeaseWhat[t] + ", later " + PayoffWhat[t] } }).ToArray();
    static bool IsTease(string id) { return id != null && (id.StartsWith("tease_") || id.StartsWith("payoff_") || id.StartsWith("spook_")); }
    static bool Known(string id) { return Scares.Any(x => x[0] == id) || Teases.Any(x => x[0] == id); }

    static string PriceKey(Dictionary<string, int> p) { return string.Join(",", p.Where(k => !IsTease(k.Key)).OrderBy(k => k.Key).Select(k => k.Key + "=" + k.Value)); }

    // Servers whose commands are registered, and the prices they show. Checked once a minute: new prices -> register again.
    static readonly Dictionary<string, string> guildNames = new Dictionary<string, string>();
    static string registeredPrices = null;
    static Thread priceThread;
    // 1.9.12 missions: the mod posts mission=<n>|<until unix>|<pay>|<id>|<text>; each new one goes by DM to friends who
    // typed /haunt-notify (never to whoever /haunt-iam linked to this PC's player). Nothing in the window log.
    static void MissionLoop()
    {
        string told = null;
        while (true)
        {
            Thread.Sleep(15000);
            try
            {
                if (!running) continue;
                long age;
                var m = ReadStatus(out age);
                if (age > 15) continue;
                var f = m.ContainsKey("mission") ? m["mission"].Split(new[] { '|' }, 5) : new string[0];
                string cur = f.Length < 5 ? "" : f[0] + f[1];
                if (cur == told) continue;
                bool first = told == null;
                told = cur;
                // a mission already up at HauntBot's first look was sent before (or is old); one posted later is new
                if (first || cur == "") continue;
                long till; long.TryParse(f[1], out till);
                string mfree = m.ContainsKey("mission_free") ? m["mission_free"] : "0";   // 1.9.61: the mission scare is free up to this
                string text = "\U0001F3AF **Mission for " + Me + "**: scare them while they " + f[4] + ". The first friend whose scare lands then gets **+" + f[2] + "** Spook Points" +
                    (mfree != "0" ? ", and that scare is **free up to " + mfree + " points** (a bigger one gets " + mfree + " off)" : "") + ". Ends <t:" + till + ":R>. Any scare counts (/spook1 to /spook10, the panel).";
                PhMission(cur, "Scare " + Me + " while they " + f[4] + ". The first scare that lands gets +" + f[2] + " Spook Points" + (mfree != "0" ? " and is free up to " + mfree : "") + ".");   // 1.9.85 phone alert
                if (!Linked()) { DmHint(); continue; }
                foreach (var u in KvFile(NotifyFile, null, null).Keys)
                {
                    if (IsMe(u)) continue;
                    try
                    {
                        string ch = Str(Json.DeserializeObject(Http("POST", Api + "/users/@me/channels", Json.Serialize(new Dictionary<string, object> { { "recipient_id", u } }), true)) as Dictionary<string, object>, "id");
                        Http("POST", Api + "/channels/" + ch + "/messages", Json.Serialize(new Dictionary<string, object> { { "content", text }, { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } }), true);
                    }
                    catch { }
                }
            }
            catch { }
        }
    }

    static void PriceLoop()
    {
        while (true)
        {
            Thread.Sleep(30000);
            if (!running) continue;
            List<KeyValuePair<string, string>> gs;
            lock (guildNames) gs = guildNames.ToList();
            if (IsKeeper())
            {
                var want = PresentPlayers();
                foreach (var g in gs)
                    try
                    {
                        var have = ServerPlayers(g.Key);
                        if (SamePlayers(have, want)) continue;
                        Log("Players online changed: the /spook player: list in '" + g.Value + "' is now " + (want.Count > 0 ? string.Join(", ", want) : "(nobody)") + " and everyone (was " + (have == null ? "none" : string.Join(", ", have)) + ").");
                        RegisterCommands(g.Key, g.Value, want);
                    }
                    catch (Exception e) { Log("Could not update the player list: " + e.Message); }
            }
            string key = PriceKey(Prices());
            if (key == registeredPrices) continue;
            Log("Scare prices changed in the game: updating the /spook commands in " + gs.Count + " server(s).");
            foreach (var g in gs) try { RegisterCommands(g.Key, g.Value); } catch (Exception e) { Log("Could not update the /spook commands: " + e.Message); }
        }
    }

    static string token = "";
    static string roleName = "Haunter";
    static int cooldown = 10;
    static int sbCooldown = 3;          // seconds between one friend's soundboard sounds reaching the game
    static string voiceChannel = "";    // only soundboard sounds from this voice channel id (empty = any channel)
    static int maxClipMb = 8;
    static int maxDelay = 600;          // seconds; friends may delay a scare up to this (Discord lets the bot answer for 15 min)
    static int perFriend = 3;           // waiting scares per friend
    static string appId = null;
    static object seq = null;
    static bool acked = true;
    static readonly Dictionary<string, string> haunterRole = new Dictionary<string, string>();   // guild -> role id
    static readonly Dictionary<string, DateTime> lastUse = new Dictionary<string, DateTime>();
    static int requestId = (int)(DateTime.UtcNow.Ticks % 100000) * 10;
    static readonly SemaphoreSlim sendLock = new SemaphoreSlim(1, 1);
    static readonly object fileLock = new object();

    public static event Action<string> LogLine;      // the window shows these
    public static event Action<string> StateChanged;
    public static event Action<string, string, bool> LiveLine;   // 1.9.57 live debug log window: source, line, spoiler
    public static bool LiveLog = false;                          // 1.9.57 "Live debug log" (live_log), off by default
    public static bool ShowSales = true;                         // 1.9.69 Pick a scare: show discounts (show_discounts); off = base prices
    public static bool HideNames = true;              // 1.9.52 surprise / no spoilers: friends' scare activity (who, what, when, queued) stays out of the window, full detail only in hauntbot.log
    public static string BotName = null;
    public static string BotId = null;
    public static bool HasToken { get { return token != ""; } }
    public static string Role { get { return roleName; } }
    public static bool Running { get { return running; } }
    static volatile bool running = false;
    static ClientWebSocket current = null;

    internal static void Log(string s)
    {
        string line = DateTime.Now.ToString("HH:mm:ss ") + s;
        var h = LogLine; if (h != null) try { h(line); } catch { }
        var lv = LiveLine; if (lv != null) try { lv("bot", line, false); } catch { }
        try { lock (fileLock) File.AppendAllText(LogFile, line + Environment.NewLine); } catch { }
    }

    // 1.9.52: friends' scare activity. Full detail always goes to hauntbot.log; the window shows it only with Surprise off.
    internal static void LogSpoiler(string s)
    {
        string line = DateTime.Now.ToString("HH:mm:ss ") + s;
        if (!HideNames) { var h = LogLine; if (h != null) try { h(line); } catch { } }
        var lv = LiveLine; if (lv != null) try { lv("bot", line, true); } catch { }
        try { lock (fileLock) File.AppendAllText(LogFile, line + Environment.NewLine); } catch { }
    }

    // 1.9.66: who and from which Discord server, never which scare. Window only, and only with Surprise on (with Surprise
    // off the full LogSpoiler line, server included, is already there; hauntbot.log always has the full line).
    internal static void LogWho(string s)
    {
        if (!HideNames) return;
        string line = DateTime.Now.ToString("HH:mm:ss ") + s;
        var h = LogLine; if (h != null) try { h(line); } catch { }
    }
    // the server's name as HauntBot saw it when it joined (GUILD_CREATE); "a server" when unknown
    internal static string GName(string gid)
    {
        string n;
        if (gid != null) lock (guildNames) if (guildNames.TryGetValue(gid, out n) && !string.IsNullOrEmpty(n)) return n;
        return "a server";
    }
    // the inbox part that tells the game mod the server: srv=<server id>:<name, spaces as _>
    static string Srv(string gid) { return gid == null ? "" : " srv=" + gid + ":" + Safe(GName(gid)); }
    static string WhoAt(string uname, string gid) { return uname + " (" + GName(gid) + ")"; }

    // ---------------------------------------------------------------- 1.9.67 blocks (per PC: each player decides for their own game)
    // haunt_blocked.txt: u<user id>=name|date (one friend, every server) and g<server id>=name|date (everyone in that server)
    static readonly string BlockFile = Path.Combine(Dir, "haunt_blocked.txt");
    internal const string BlockedText = "You can't haunt this player.";
    internal static bool IsBlocked(string uid, string gid)
    {
        var b = KvFile(BlockFile, null, null);
        return (uid != null && b.ContainsKey("u" + uid)) || (gid != null && b.ContainsKey("g" + gid));
    }
    internal static List<string[]> BlockList()   // { key, name, date }
    {
        return KvFile(BlockFile, null, null).Select(kv => { var v = kv.Value.Split('|'); return new[] { kv.Key, v[0], v.Length > 1 ? v[1] : "" }; })
            .OrderBy(x => x[0]).ToList();
    }
    // key = u<user id> or g<server id>. Takes effect at once: waiting scares of that friend/server are cancelled here, and
    // the game drops the ones it holds (asleep/paused).
    internal static void Block(string key, string name)
    {
        if (key == null || key.Length < 2) return;
        name = (name ?? "?").Replace("|", " ").Replace("=", " ").Replace("\r", " ").Replace("\n", " ");
        KvFile(BlockFile, key, name + "|" + DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
        string id = key.Substring(1);
        bool user = key[0] == 'u';
        List<Waiting> gone;
        lock (queue) { gone = queue.Where(w => user ? w.Uid == id : w.Gid == id).ToList(); foreach (var w in gone) queue.Remove(w); }
        if (gone.Count > 0) QueueEvent();
        foreach (var w in gone) { var t = w.Tok; ThreadPool.QueueUserWorkItem(_ => Answer(t, "Your waiting scare was cancelled.", true)); }
        WriteInbox("drop " + key);
        lock (roleCache) roleCache.Clear();
        Log((user ? "Blocked " + name + ": they can't scare you from any server" : "Blocked the server '" + name + "': nobody there can scare you") +
            (gone.Count > 0 ? " (" + gone.Count + " waiting scare" + (gone.Count == 1 ? "" : "s") + " cancelled)" : "") + ". Unblock: Servers and blocks.");
    }
    internal static void Unblock(string key)
    {
        string v;
        if (!KvFile(BlockFile, null, null).TryGetValue(key, out v)) return;
        KvFile(BlockFile, key, null);
        Log("Unblocked " + (key[0] == 'u' ? "" : "the server ") + "'" + v.Split('|')[0] + "'.");
    }
    // friends who tried to scare this player lately (name, server, time; never the scare), for Block buttons
    internal class Seen { public string Uid, Name, Gid; public DateTime At; }
    static readonly List<Seen> recent = new List<Seen>();
    static void NoteHaunter(string uid, string uname, string gid)
    {
        if (uid == null) return;
        lock (recent)
        {
            recent.RemoveAll(x => x.Uid == uid && x.Gid == gid);
            recent.Insert(0, new Seen { Uid = uid, Name = uname ?? "friend", Gid = gid, At = DateTime.Now });
            if (recent.Count > 40) recent.RemoveAt(recent.Count - 1);
        }
    }
    internal static List<Seen> RecentHaunters() { lock (recent) return recent.ToList(); }
    // the server-side answer for a refused friend; true = refused
    static bool BlockedFail(string id, string tok, string uid, string gid, string target)
    {
        string why = Refusal(uid, gid);
        if (why == null) return false;
        Fail(id, tok, why, target);
        return true;
    }
    // null = may go on; else the friend's answer (blocked, or this server is Off for this player)
    static string Refusal(string uid, string gid)
    {
        if (IsBlocked(uid, gid)) return BlockedText;
        if (gid != null && ServerMode(gid) == "off") return "Haunting from this server is off for " + Me + ".";
        return null;
    }

    // ---------------------------------------------------------------- 1.9.68 servers: mode and home, per PC
    // haunt_servers.txt: <server id>=<mode>|<home 1/0>|<name>. mode: friends (Haunter role; default), open (anyone in the
    // server), off (nobody). Home servers: their admins have admin powers (scare without the role or cooldown, panel, PANIC,
    // /haunt-block). Servers known at the first start of 1.9.68 are home; servers the bot joins later are not.
    static readonly string ServersFile = Path.Combine(Dir, "haunt_servers.txt");
    static bool serversFresh = !File.Exists(Path.Combine(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV"), "haunt_servers.txt"));
    static string[] ServerRow(string gid)
    {
        string v;
        if (gid == null || !KvFile(ServersFile, null, null).TryGetValue(gid, out v)) return null;
        var p = v.Split(new[] { '|' }, 3);
        return new[] { p[0], p.Length > 1 ? p[1] : "0", p.Length > 2 ? p[2] : "" };
    }
    internal static string ServerMode(string gid) { var r = ServerRow(gid); return r == null ? "friends" : r[0]; }
    internal static bool IsHome(string gid) { var r = ServerRow(gid); return r != null && r[1] == "1"; }
    static void ServerKnown(string gid, string gname)
    {
        var r = ServerRow(gid);
        if (r == null)
        {
            r = new[] { "friends", serversFresh ? "1" : "0", "" };
            Log(serversFresh ? "Server '" + gname + "' set as a home server (it was already there before 1.9.68)."
                             : "New server '" + gname + "': Friends mode (Haunter role needed), not a home server. Change it in Servers and blocks.");
        }
        KvFile(ServersFile, gid, r[0] + "|" + r[1] + "|" + (gname ?? "").Replace("|", " ").Replace("\r", " ").Replace("\n", " "));
        Log("Server '" + gname + "': " + ModeText(r[0]) + (r[1] == "1" ? " Home server: its admins have admin powers." : ""));
    }
    internal static string ModeText(string mode)
    {
        return mode == "open" ? "Open, anyone in it can scare you (no role needed)." : mode == "off" ? "Off, nobody there can scare you."
             : "Friends, only people with the '" + roleName + "' role can scare you.";
    }
    internal static void SetServerMode(string gid, string mode)
    {
        var r = ServerRow(gid) ?? new[] { "friends", "0", GName(gid) };
        KvFile(ServersFile, gid, mode + "|" + r[1] + "|" + r[2]);
        lock (roleCache) roleCache.Clear();
        int n = 0;
        if (mode == "off")
        {
            List<Waiting> gone;
            lock (queue) { gone = queue.Where(w => w.Gid == gid).ToList(); foreach (var w in gone) queue.Remove(w); }
            if (gone.Count > 0) QueueEvent();
            foreach (var w in gone) { var t = w.Tok; ThreadPool.QueueUserWorkItem(_ => Answer(t, "Your waiting scare was cancelled.", true)); }
            n = gone.Count;
            WriteInbox("drop g" + gid);
        }
        Log("Server '" + GName(gid) + "' is now " + ModeText(mode) + (n > 0 ? " " + n + " waiting scare(s) from there cancelled." : ""));
    }
    internal static void SetHome(string gid, bool home)
    {
        var r = ServerRow(gid) ?? new[] { "friends", "0", GName(gid) };
        KvFile(ServersFile, gid, r[0] + "|" + (home ? "1" : "0") + "|" + r[2]);
        Log("Server '" + GName(gid) + "' " + (home ? "is a home server now: its admins can scare without the role, post the panel, PANIC and block." : "is no longer a home server: its admins are normal haunters there."));
    }
    internal static List<string[]> ServerList()   // { id, name, mode, home, role found }
    {
        List<KeyValuePair<string, string>> gs;
        lock (guildNames) gs = guildNames.ToList();
        return gs.Select(g => new[] { g.Key, g.Value, ServerMode(g.Key), IsHome(g.Key) ? "1" : "0", haunterRole.ContainsKey(g.Key) ? "1" : "0" }).OrderBy(x => x[1]).ToList();
    }
    // Haunter role needed (Friends), or not (Open), or nobody (Off)
    static bool MayRole(Dictionary<string, object> member, string gid)
    {
        string m = ServerMode(gid);
        return m == "open" || (m == "friends" && member != null && HasRole(member, gid));
    }

    // 1.9.13 "Start with the game": a visible Windows startup entry (HKCU Run, shown in Task Manager > Startup apps)
    // runs "HauntBot.exe --tray". Tray mode waits hidden and stays connected to Discord (1.9.86: also while the game is closed, so commands get an answer).
    public static bool StartWithGame = false, Tray = false, StartupNew = false;
    // 1.9.86: true after the user pressed Stop (window or phone); tray mode then doesn't reconnect on its own
    public static bool UserStopped = false;
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    internal static void ApplyStartup()
    {
        if (Path.GetFileName(Application.ExecutablePath).Equals("HauntBot.old.exe", StringComparison.OrdinalIgnoreCase)) return;
        try
        {
            using (var k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(RunKey))
            {
                if (StartWithGame) k.SetValue("HauntBot", "\"" + Application.ExecutablePath + "\" --tray");
                else k.DeleteValue("HauntBot", false);
            }
        }
        catch (Exception x) { Log("Could not change the Windows startup entry: " + x.Message); }
    }
    internal static bool GameRunning()
    {
        foreach (string n in new[] { "VotV-Win64-Shipping", "VotV" })
        {
            var ps = System.Diagnostics.Process.GetProcessesByName(n);
            foreach (var x in ps) x.Dispose();
            if (ps.Length > 0) return true;
        }
        return false;
    }

    [STAThread]
    static int Main(string[] args)
    {
        Tray = args.Any(a => a == "--tray");
        // one HauntBot per PC: a second start shows the running one (an update's restart waits for the old one to quit)
        bool mine;
        var single = new Mutex(true, "HauntBot.single", out mine);
        var showEv = new EventWaitHandle(false, EventResetMode.AutoReset, "HauntBot.show");
        if (!mine)
        {
            showEv.Set();
            try { mine = single.WaitOne(8000); } catch (AbandonedMutexException) { mine = true; }
            if (!mine) return 0;
        }
        ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
        Directory.CreateDirectory(Dir);
        // left behind by "Update now" (a running exe can be renamed but not deleted)
        string oldExe = Path.Combine(Path.GetDirectoryName(Application.ExecutablePath), "HauntBot.old.exe");
        if (!Application.ExecutablePath.Equals(oldExe, StringComparison.OrdinalIgnoreCase)) try { if (File.Exists(oldExe)) File.Delete(oldExe); } catch { }
        LoadConfig();
        if (StartupNew) try { SaveConfig(); } catch { }
        ApplyStartup();
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        var form = new HauntForm();
        new Thread(() => { while (true) { showEv.WaitOne(); try { form.BeginInvoke((Action)form.ShowMe); } catch { } } }) { IsBackground = true }.Start();
        Application.Run(form);
        Stop();
        GC.KeepAlive(single);
        return 0;
    }

    static void State(string s) { var h = StateChanged; if (h != null) try { h(s); } catch { } }

    public static void Start()
    {
        if (running || token == "") return;
        running = true;
        // Stop(); Start() (Save name, settings) used to leave the old loop alive: it saw running == true again and
        // reconnected, so two Discord connections handled every scare twice. Each loop now runs only for its own start.
        int gen = Interlocked.Increment(ref loopGen);
        var t = new Thread(() => Loop(gen));
        t.IsBackground = true;
        t.Start();
    }

    public static void Stop()
    {
        if (!running) return;
        running = false;
        var ws = current;
        if (ws != null) try { ws.Abort(); } catch { }
        Log("Stopped. Friends can't scare you through Discord until you press Start.");
        State("Stopped");
    }

    static int loopGen = 0;
    static void Loop(int gen)
    {
        Func<bool> mine = () => running && gen == loopGen;
        while (mine())
        {
            try
            {
                State("Connecting to Discord...");
                RunAsync().Wait();
                if (mine()) { Log("Disconnected from Discord, reconnecting in 5 s."); State("Reconnecting..."); }
            }
            catch (Exception e)
            {
                Exception x = e is AggregateException ? e.GetBaseException() : e;
                if (x is FatalException) { if (gen == loopGen) { Log(x.Message); running = false; State("Stopped: see the log"); } return; }
                if (mine()) { Log("Connection problem (" + x.Message + "), reconnecting in 5 s."); State("Reconnecting..."); }
            }
            for (int i = 0; i < 50 && mine(); i++) Thread.Sleep(100);
        }
    }

    // Checks a token with Discord; on success it is saved (this PC only). Returns the bot's name, throws with a
    // plain-words message otherwise.
    public static string TrySetToken(string t)
    {
        t = (t ?? "").Trim().Trim('"');
        if (t.StartsWith("Bot ")) t = t.Substring(4).Trim();
        if (t == "") throw new Exception("Nothing pasted yet. In the Developer Portal: Bot > Reset Token > Copy, then press Paste here.");
        string old = token;
        token = t;
        try
        {
            var me = Json.DeserializeObject(Http("GET", Api + "/users/@me", null, true)) as Dictionary<string, object>;
            BotName = Str(me, "username");
            BotId = Str(me, "id");
            SaveConfig();
            Log("Token works: your bot is called " + BotName + ". Saved on this PC only.");
            return BotName;
        }
        catch (Exception e)
        {
            token = old;
            if (e.Message.Contains("401")) throw new Exception("Discord says that is not a valid token. Click Reset Token again, Copy, and paste the NEW one.");
            throw new Exception("Could not reach Discord to check the token (" + e.Message + ").");
        }
    }

    public static string InviteUrl()
    {
        string id = appId ?? BotId;
        return id == null ? null : "https://discord.com/oauth2/authorize?client_id=" + id + "&scope=bot%20applications.commands&permissions=0";
    }

    public static void Panic() { WriteInbox("panic from=hauntbot"); ClearQueue("PANIC"); Log("PANIC sent: everything stopped and the Haunt mod turned off."); }

    public static Dictionary<string, string> GameStatus(out long age) { return ReadStatus(out age); }

    // Changes one Haunt mod setting in haunt_settings.txt (the mod re-reads it within 2 s; both menus show it).
    public static void SetGameSetting(string key, string value)
    {
        string f = Path.Combine(Dir, "haunt_settings.txt");
        var lines = File.Exists(f) ? File.ReadAllLines(f).ToList() : new List<string> { "# Haunt settings" };
        bool found = false;
        for (int i = 0; i < lines.Count; i++)
            if (lines[i].Trim().StartsWith(key + "=")) { lines[i] = key + "=" + value; found = true; }
        if (!found) lines.Add(key + "=" + value);
        File.WriteAllLines(f, lines.ToArray());
    }

    public static string GameSetting(string key)
    {
        try
        {
            foreach (string l in File.ReadAllLines(Path.Combine(Dir, "haunt_settings.txt")))
                if (l.Trim().StartsWith(key + "=")) return l.Trim().Substring(key.Length + 1).Trim();
        }
        catch { }
        return null;
    }

    public static void OpenUrl(string url)
    {
        try { System.Diagnostics.Process.Start(url); } catch (Exception e) { Log("Could not open the browser (" + e.Message + "). Open this link yourself: " + url); }
    }

    // ---------------------------------------------------------------- updates (opt-in, off by default)
    // Check: one GET of this project's public "latest release" on api.github.com (version number, changelog, file
    // links). Update now (after the user confirms): downloads the release's HauntBot-<ver>.zip and SHA256SUMS.txt,
    // checks the zip and the exe inside against that list, renames the running exe to HauntBot.old.exe and puts the
    // new one in its place. Nothing runs until the user presses the button and says Yes.
    // shortcut: the hash list comes from the same release, so it catches broken/swapped downloads, not a hijacked
    // GitHub account; code signing would cover that (docs/DISTRIBUTION.md).
    const string Repo = "MasterRoshiHehe/VotV-Discord-Haunt";
    public static bool CheckUpdates = true;
    public static string AppVersion { get { return Version; } }
    public static string FilesDir { get { return Dir; } }
    public class UpdateInfo { public string Version, Notes, Page, ZipName, ZipUrl, SumsUrl, ModZipName, ModZipUrl, ModDir, ModVer; public bool BotOld; }

    // ---- the Haunt mod's folder in a mod manager profile (has Scripts\main.lua with VERSION = "haunt x.y.z")
    public static string ModDir = "";   // config mod_folder; empty = found automatically
    public static string ModVersion(string dir)
    {
        try
        {
            string t = File.ReadAllText(Path.Combine(Path.Combine(dir, "Scripts"), "main.lua"));
            int i = t.IndexOf("VERSION = \"haunt ");
            if (i < 0) return null;
            i += 17;
            int j = t.IndexOf('"', i);
            return j > i ? t.Substring(i, j - i) : null;
        }
        catch { return null; }
    }
    // Haunt mod folders under root: root itself, root\*, root\mod\*, root\shimloader\mod\*, root\profiles\*\shimloader\mod\*
    public static List<string> FindModDirs(string root)
    {
        var res = new List<string>();
        Action<string> look = d => { if (ModVersion(d) != null && !res.Contains(d)) res.Add(d); };
        Action<string> kids = d => { try { if (Directory.Exists(d)) foreach (var x in Directory.GetDirectories(d)) look(x); } catch { } };
        look(root); kids(root); kids(Path.Combine(root, "mod")); kids(Path.Combine(Path.Combine(root, "shimloader"), "mod"));
        try { if (Directory.Exists(Path.Combine(root, "profiles"))) foreach (var pr in Directory.GetDirectories(Path.Combine(root, "profiles"))) kids(Path.Combine(Path.Combine(pr, "shimloader"), "mod")); } catch { }
        return res;
    }
    // the most recently changed one of a list (several profiles: the one in use)
    public static string Newest(List<string> dirs)
    {
        return dirs.OrderByDescending(d => { try { return File.GetLastWriteTimeUtc(Path.Combine(Path.Combine(d, "Scripts"), "main.lua")); } catch { return DateTime.MinValue; } }).FirstOrDefault();
    }
    // r2modman's and Thunderstore Mod Manager's default data folders
    public static string AutoModDir()
    {
        string ad = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        var all = new List<string>();
        foreach (var r in new[] { Path.Combine(Path.Combine(ad, "r2modmanPlus-local"), "VotV"), Path.Combine(Path.Combine(Path.Combine(ad, "Thunderstore Mod Manager"), "DataFolder"), "VotV") })
            all.AddRange(FindModDirs(r));
        return Newest(all);
    }
    public static string CurrentModDir() { return ModDir != "" && ModVersion(ModDir) != null ? ModDir : AutoModDir(); }
    static bool Older(string have, System.Version latest) { System.Version v; return have != null && System.Version.TryParse(have, out v) && v < latest; }
    static bool Official(string url) { return url != null && url.StartsWith("https://github.com/" + Repo + "/releases/download/", StringComparison.OrdinalIgnoreCase); }

    static byte[] Download(string url)
    {
        var req = WebRequest.Create(url);
        var http = req as HttpWebRequest;
        if (http != null) http.UserAgent = "HauntBot-update-check";   // GitHub requires one; no other data is sent
        req.Timeout = 30000;
        using (var resp = req.GetResponse())
        using (var s = resp.GetResponseStream())
        using (var ms = new MemoryStream()) { s.CopyTo(ms); return ms.ToArray(); }
    }

    static string Sha256(byte[] b)
    {
        using (var h = System.Security.Cryptography.SHA256.Create())
            return BitConverter.ToString(h.ComputeHash(b)).Replace("-", "").ToLowerInvariant();
    }

    // Newer release than this HauntBot or than the Haunt mod in the mod manager folder, or null when both are the newest.
    public static UpdateInfo CheckForUpdate()
    {
        var r = Json.DeserializeObject(Encoding.UTF8.GetString(Download("https://api.github.com/repos/" + Repo + "/releases/latest"))) as Dictionary<string, object>;
        System.Version latest;
        if (!System.Version.TryParse((Str(r, "tag_name") ?? "").TrimStart('v', 'V'), out latest)) return null;
        string md = CurrentModDir(), mv = md != null ? ModVersion(md) : null;
        bool botOld = latest > new System.Version(Version), modOld = Older(mv, latest);
        if (!botOld && !modOld) return null;
        var u = new UpdateInfo { Version = latest.ToString(), Notes = Str(r, "body") ?? "", Page = Str(r, "html_url") ?? "https://github.com/" + Repo + "/releases",
                                 BotOld = botOld, ModDir = modOld ? md : null, ModVer = mv };
        foreach (object o in (r.ContainsKey("assets") ? r["assets"] as object[] : null) ?? new object[0])
        {
            var a = o as Dictionary<string, object>;
            string name = Str(a, "name") ?? "", url = Str(a, "browser_download_url");
            if (!Official(url)) continue;   // only files of this project's own GitHub release
            if (name.Equals("SHA256SUMS.txt", StringComparison.OrdinalIgnoreCase)) u.SumsUrl = url;
            else if (name.StartsWith("HauntBot-", StringComparison.OrdinalIgnoreCase) && name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase)) { u.ZipName = name; u.ZipUrl = url; }
            else if (name.StartsWith("VotV_Haunt-", StringComparison.OrdinalIgnoreCase) && name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase)) { u.ModZipName = name; u.ModZipUrl = url; }
        }
        return u;
    }

    static Dictionary<string, string> Sums(UpdateInfo u)
    {
        var want = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (string l in Encoding.ASCII.GetString(Download(u.SumsUrl)).Split('\n'))
        {
            string[] p = l.Trim().Split(new[] { ' ' }, 2, StringSplitOptions.RemoveEmptyEntries);
            if (p.Length == 2) want[p[1].Trim().TrimStart('*')] = p[0].ToLowerInvariant();
        }
        return want;
    }

    // The Haunt mod: download VotV_Haunt-<ver>.zip, check it against SHA256SUMS.txt, copy the mod folder to
    // %LOCALAPPDATA%\VotV\haunt_mod_backup\<old version>_<time>, then write the zip's mod\ files over it (enabled.txt
    // is left alone). If writing fails half way, the backup is copied back. Returns the backup folder.
    public static string InstallMod(UpdateInfo u)
    {
        var want = Sums(u);
        byte[] zip = Download(u.ModZipUrl);
        string h;
        if (!want.TryGetValue(u.ModZipName, out h) || Sha256(zip) != h) throw new Exception("the mod download does not match the release's SHA256SUMS.txt");
        var files = new List<KeyValuePair<string, byte[]>>();
        using (var za = new System.IO.Compression.ZipArchive(new MemoryStream(zip)))
            foreach (var e in za.Entries)
            {
                string n = e.FullName.Replace('\\', '/');   // PowerShell 5's Compress-Archive writes backslashes
                if (!n.StartsWith("mod/", StringComparison.OrdinalIgnoreCase) || n.EndsWith("/")) continue;
                n = n.Substring(4);
                if (n.Contains("..") || n.Contains(":") || n.StartsWith("/") || n.Equals("enabled.txt", StringComparison.OrdinalIgnoreCase)) continue;
                using (var st = e.Open()) using (var ms = new MemoryStream()) { st.CopyTo(ms); files.Add(new KeyValuePair<string, byte[]>(n.Replace('/', Path.DirectorySeparatorChar), ms.ToArray())); }
            }
        if (!files.Any(f => f.Key.Equals(Path.Combine("Scripts", "main.lua"), StringComparison.OrdinalIgnoreCase))) throw new Exception("the mod download has no Scripts\\main.lua");
        string dir = u.ModDir;
        string bak = Path.Combine(Path.Combine(Dir, "haunt_mod_backup"), (u.ModVer ?? "old") + "_" + DateTime.Now.ToString("yyyyMMdd-HHmmss"));
        CopyDir(dir, bak);
        try
        {
            foreach (var f in files)
            {
                string to = Path.Combine(dir, f.Key);
                Directory.CreateDirectory(Path.GetDirectoryName(to));
                File.WriteAllBytes(to, f.Value);
            }
        }
        catch { try { CopyDir(bak, dir); } catch { } throw; }
        Log("Haunt mod updated to " + u.Version + " in " + dir + " (SHA-256 " + h.Substring(0, 12) + ", matches the release list). Old files kept in " + bak + ". Restart the game to use it.");
        return bak;
    }
    static void CopyDir(string from, string to)
    {
        Directory.CreateDirectory(to);
        foreach (var f in Directory.GetFiles(from)) File.Copy(f, Path.Combine(to, Path.GetFileName(f)), true);
        foreach (var d in Directory.GetDirectories(from)) CopyDir(d, Path.Combine(to, Path.GetFileName(d)));
    }

    public static void InstallUpdate(UpdateInfo u)
    {
        var want = Sums(u);
        byte[] zip = Download(u.ZipUrl);
        string h;
        if (!want.TryGetValue(u.ZipName, out h) || Sha256(zip) != h) throw new Exception("the download does not match the release's SHA256SUMS.txt");
        byte[] exe = null;
        using (var za = new System.IO.Compression.ZipArchive(new MemoryStream(zip)))
            foreach (var e in za.Entries)
                if (e.FullName.Equals("HauntBot.exe", StringComparison.OrdinalIgnoreCase))
                    using (var s = e.Open()) using (var ms = new MemoryStream()) { s.CopyTo(ms); exe = ms.ToArray(); }
        if (exe == null || !want.TryGetValue("HauntBot.exe", out h) || Sha256(exe) != h) throw new Exception("HauntBot.exe in the download does not match the release's SHA256SUMS.txt");
        string me = Application.ExecutablePath, dir = Path.GetDirectoryName(me);
        string old = Path.Combine(dir, "HauntBot.old.exe"), fresh = Path.Combine(dir, "HauntBot.new.exe");
        File.WriteAllBytes(fresh, exe);
        if (File.Exists(old)) File.Delete(old);
        File.Move(me, old);
        try { File.Move(fresh, me); } catch { File.Move(old, me); throw; }
        Log("Downloaded HauntBot " + u.Version + " (SHA-256 " + h.Substring(0, 12) + ", matches the release list).");
    }

    // ---------------------------------------------------------------- config
    static void LoadConfig()
    {
        StartupNew = true;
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
            else if (k == "max_delay") { int c; if (int.TryParse(v, out c)) maxDelay = Math.Max(0, Math.Min(840, c)); }
            else if (k == "queue_per_friend") { int c; if (int.TryParse(v, out c)) perFriend = Math.Max(1, c); }
            else if (k == "hide_names") HideNames = v != "0";
            else if (k == "live_log") LiveLog = v == "1";
            else if (k == "show_discounts") ShowSales = v != "0";
            else if (k == "update_check") CheckUpdates = v != "0";   // 1.9.20: on by default (the old check_updates key is ignored)
            else if (k == "mod_folder") ModDir = v;
            else if (k == "player") PlayerName = v;
            else if (k == "player_id") pid = v;
            else if (k == "start_with_game") { StartWithGame = v != "0"; StartupNew = false; }
        }
        // 1.9.65: off by default for new installs; with no saved choice, an existing Windows startup entry is kept
        if (StartupNew) try { using (var rk = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(RunKey)) StartWithGame = rk != null && rk.GetValue("HauntBot") != null; } catch { }
        Log("Settings from " + ConfigFile + ": role=" + roleName + ", cooldown=" + cooldown + " s per friend, longest delay " + maxDelay + " s, " + perFriend + " waiting scares per friend, token " + (token == "" ? "missing" : "set"));
    }

    public static void SaveConfig()
    {
        File.WriteAllText(ConfigFile,
            "# HauntBot settings. Keep this file private: the token logs in as your bot.\r\n" +
            "token=" + token + "\r\nrole=" + roleName + "\r\ncooldown=" + cooldown + "\r\nsoundboard_cooldown=" + sbCooldown +
            "\r\nhide_names=" + (HideNames ? 1 : 0) +
            "\r\n# live_log=1: open the live debug log window with HauntBot (local files only)\r\nlive_log=" + (LiveLog ? 1 : 0) +
            "\r\n# show_discounts=0: Pick a scare shows base prices (before big-scare and heat discounts)\r\nshow_discounts=" + (ShowSales ? 1 : 0) +
            "\r\n# update_check=1: ask github.com for the newest version at start and every 6 hours (nothing about you is sent)\r\nupdate_check=" + (CheckUpdates ? 1 : 0) +
            "\r\n# mod_folder: the Haunt mod's folder in your mod manager profile (empty = found automatically)\r\nmod_folder=" + ModDir +
            "\r\n# start_with_game=1: a Windows startup entry starts HauntBot hidden in the tray; it stays connected to Discord (answers \"game not running\" while the game is closed)\r\nstart_with_game=" + (StartWithGame ? 1 : 0) +
            "\r\n# several players, one bot: player = this PC's player name; player_id = this PC's fixed id (renaming keeps it, so friends never see the old name)\r\nplayer=" + PlayerName + "\r\nplayer_id=" + pid +
            "\r\n# max_delay: longest delay friends may give a scare, in seconds (at most 840)\r\nmax_delay=" + maxDelay + "\r\nqueue_per_friend=" + perFriend + "\r\n# voice_channel=<channel id>: only soundboard sounds played in that voice channel (empty = any)\r\nvoice_channel=" + voiceChannel + "\r\n");
    }

    // ---------------------------------------------------------------- REST
    static string Http(string method, string url, string body, bool auth)
    {
        if (PhoneUrl(url)) return PhRoute(method, url, body);   // phone app requests answer through the relay (PhoneGate.cs)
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
        var data = new Dictionary<string, object> { { "content", Tag(text) } };
        if (hidden) data["flags"] = 64;
        if (!TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", data } }))) Answer(tok, text, true);
    }

    // A refusal that is the same on every PC (role, cooldown, bad input): for "everyone" only the first copy says it.
    static void Fail(string id, string tok, string text, string target)
    {
        if (target != null && target.Equals("everyone", StringComparison.OrdinalIgnoreCase))
            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "content", text }, { "flags", 64 } } } }));
        else Reply(id, tok, text, true);
    }

    // Answers Discord's first call for this command. False when another copy of the bot (another player's PC) already did.
    static bool TryCallback(string id, string tok, string json)
    {
        try { Http("POST", Api + "/interactions/" + id + "/" + tok + "/callback", json, false); return true; }
        catch { return false; }
    }

    // ---------------------------------------------------------------- player board (1.9.4)
    // Every HauntBot logs in as the same bot, so the copies talk through one private text channel named "haunt-bus"
    // that the server owner makes (only admins and the bot can see it). Each copy keeps ONE message there up to date
    // with its player's game (online, Haunt on/off, Spook Points, cooldowns, asleep/paused, waiting scares). The board in
    // the window sends a scare as a short "cmd" message; the named player's copy runs it like a Discord scare and
    // answers with a "res" message; the sender deletes both. The bot reads its own messages, so no Message Content
    // intent is needed. Nothing else travels: no token, no file paths, no Discord user data.
    public const string BusName = "haunt-bus";
    static string busChannel, botId, statusMsgId;
    static Thread busThread;
    static bool busHinted, busErrLogged;
    internal class Remote { public string Name, Id, MsgId; public Dictionary<string, string> Kv = new Dictionary<string, string>(); public DateTime Seen; }
    // 1.9.33 (user: renamed in the app, the old name stayed in the app and in Discord): the board is keyed by each PC's
    // fixed id (player_id), not its name, so a rename replaces the entry; and only players whose HauntBot wrote in the
    // last 40 s count as there (Publish runs every 10 s). Before 1.9.33 copies have no id: keyed by name.
    static string pid = "";
    public static string PlayerId { get { if (pid == "") { pid = Guid.NewGuid().ToString("N").Substring(0, 12); try { SaveConfig(); } catch { } } return pid; } }
    internal const int OnlineSeconds = 40;
    internal static bool IsOnline(Remote r) { return (DateTime.UtcNow - r.Seen).TotalSeconds < OnlineSeconds; }
    static string Key(Remote r) { return r.Id != null ? "id:" + r.Id : "n:" + Nm(r.Name).ToLowerInvariant(); }
    static bool IsMine(Remote r) { return r.Id != null ? r.Id == PlayerId : Nm(r.Name).Equals(Nm(Me), StringComparison.OrdinalIgnoreCase); }
    // the players there right now (this PC first when it has a name), as friends see them in /spook player: and on the board
    internal static List<Remote> OnlinePlayers(int secs = OnlineSeconds)
    {
        lock (Board) return Board.Values.Where(r => (DateTime.UtcNow - r.Seen).TotalSeconds < secs && !IsMine(r)).GroupBy(r => r.Name, StringComparer.OrdinalIgnoreCase).Select(g => g.OrderByDescending(r => r.Seen).First()).OrderBy(r => r.Name, StringComparer.OrdinalIgnoreCase).ToList();
    }
    internal static Remote FindOnline(string name)
    {
        lock (Board) return Board.Values.Where(r => IsOnline(r) && r.Name.Equals(name ?? "", StringComparison.OrdinalIgnoreCase)).OrderByDescending(r => r.Seen).FirstOrDefault();
    }
    static void BoardPut(Remote r)
    {
        lock (Board)
        {
            Board[Key(r)] = r;
            // the same status message under another key = that PC renamed (or got its id with 1.9.33): drop the old entry
            if (r.MsgId != null) foreach (var k in Board.Where(kv => kv.Key != Key(r) && kv.Value.MsgId == r.MsgId).Select(kv => kv.Key).ToList()) Board.Remove(k);
        }
    }
    internal static readonly Dictionary<string, Remote> Board = new Dictionary<string, Remote>(StringComparer.OrdinalIgnoreCase);
    static readonly HashSet<string> busDone = new HashSet<string>();
    static readonly HashSet<string> myCmds = new HashSet<string>();
    public static event Action<string> BoardResult;
    public static bool BusReady { get { return busChannel != null; } }
    public static string Me { get { return PlayerName != "" ? PlayerName : "player"; } }
    // " name=<hex UTF-8>" for the mod's out-of-date popup, which starts with the player's name (1.9.37)
    public static string NameArg { get { return PlayerName == "" ? "" : " name=" + BitConverter.ToString(Encoding.UTF8.GetBytes(PlayerName)).Replace("-", ""); } }
    static string Nm(string n) { return (n ?? "").Trim().Replace(' ', '_'); }
    static void BoardSay(string t) { var h = BoardResult; if (h != null) try { h(t); } catch { } }
    static string BusUrl(string tail) { return Api + "/channels/" + busChannel + "/messages" + tail; }
    // new posts go out silent (flag 4096), so a player whose channel is set to "All messages" gets no notification;
    // edits leave flags out (Discord only lets an edit change the embeds flag)
    static string BusText(string content, bool post = true)
    {
        var d = new Dictionary<string, object> { { "content", content }, { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } };
        if (post) d["flags"] = 4096;
        return Json.Serialize(d);
    }

    static void BusFind(Dictionary<string, object> guild)
    {
        if (busChannel != null) return;
        var chans = guild.ContainsKey("channels") ? guild["channels"] as object[] : null;
        var c = chans == null ? null : chans.OfType<Dictionary<string, object>>().FirstOrDefault(x => Str(x, "name") == BusName && Str(x, "type") == "0");
        if (c == null)
        {
            if (!busHinted) Log("Player board: no #" + BusName + " channel yet, so the board only shows this PC. To see your friends there: make a private text channel named " + BusName + " and add the bot to it (View Channel, Send Messages, Read Message History).");
            busHinted = true;
            return;
        }
        busChannel = Str(c, "id");
        Log("Player board: using #" + BusName + " in '" + Str(guild, "name") + "'.");
        if (busThread == null) { busThread = new Thread(BusLoop) { IsBackground = true, Name = "player board" }; busThread.Start(); }
    }

    static void BusLoop()
    {
        try
        {
            // what is already there: everyone's last status, this copy's own message to reuse, old cmd/res to remove
            var old = Json.DeserializeObject(Http("GET", BusUrl("?limit=50"), null, true)) as object[];
            foreach (var m in (old ?? new object[0]).OfType<Dictionary<string, object>>())
            {
                var a = m["author"] as Dictionary<string, object>;
                if (a == null || Str(a, "id") != botId) continue;
                string c = Str(m, "content") ?? "", mid = Str(m, "id");
                if (c.StartsWith("HB1 st "))
                {
                    var r = ParseStatus(c);
                    if (r == null) continue;
                    r.MsgId = mid;
                    DateTime when;
                    r.Seen = DateTime.TryParse(Str(m, "edited_timestamp") ?? Str(m, "timestamp") ?? "", null, System.Globalization.DateTimeStyles.AdjustToUniversal, out when) ? when : DateTime.MinValue;
                    // this PC's message (by id, or by name before 1.9.33): reuse one, remove the rest
                    if (IsMine(r) || (r.Id == null && Nm(r.Name).Equals(Nm(Me), StringComparison.OrdinalIgnoreCase))) { if (statusMsgId == null) statusMsgId = mid; else try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { } }
                    // 1.9.33: a HauntBot that has not written for 6 hours is gone (renamed, uninstalled): remove its message so
                    // no copy shows it again. If it comes back, it writes a new one (its edit gets 404 -> new message).
                    else if ((DateTime.UtcNow - r.Seen).TotalHours > 6) { try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { } }
                    else lock (Board) if (!Board.ContainsKey(Key(r)) || Board[Key(r)].Seen < r.Seen) BoardPut(r);
                }
                else if (c.StartsWith("HB1 wal "))   // 1.9.36 Spook Points wallets: reuse this PC's message, take newer wallets
                {
                    if (WalPid(c) == PlayerId) { if (walMsgId == null) walMsgId = mid; else try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { } }
                    else OnWallets(c);
                }
                else if (c.StartsWith("HB1 cmd ") || c.StartsWith("HB1 res ")) try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { }
            }
        }
        catch (Exception e) { Log("Player board: could not read #" + BusName + " (" + e.Message + ")."); }
        while (true)
        {
            if (running) try { Publish(); PublishWallets(); busErrLogged = false; }
                catch (Exception e)
                {
                    if (e.Message.Contains("HTTP 404")) statusMsgId = null;   // someone deleted it: a new one next time
                    else if (!busErrLogged) { busErrLogged = true; Log("Player board: could not write in #" + BusName + " (" + e.Message + "). The bot needs View Channel, Send Messages and Read Message History there."); }
                }
            Thread.Sleep(10000);
        }
    }

    // This player's game, as the board shows it (only what /haunt-status shows, plus asleep/paused and waiting scares).
    static void Publish()
    {
        long age;
        var m = ReadStatus(out age);
        try { Presence(age <= 15 ? m : null); } catch (Exception e) { Log("Discord status: " + e.Message); }   // 1.9.56
        var sb = new StringBuilder("HB1 st " + Me + "\npid=" + PlayerId + "\ngame=" + (age <= 15 ? "1" : "0") + "\n");
        foreach (var k in new[] { "enabled", "allow_discord", "budget", "budget_max", "state", "held", "version", "last" })
            if (m.ContainsKey(k)) { string v = m[k].Replace("\n", " "); sb.Append(k + "=" + (v.Length > 160 ? v.Substring(0, 160) : v) + "\n"); }
        sb.Append("botv=" + Version + "\n");   // costs= goes last (1.9.64), it can be long
        foreach (var kv in m.Where(kv => kv.Key.StartsWith("pool_discord:board-") || kv.Key.StartsWith("day_discord:board-") || kv.Key.StartsWith("streak_discord:board-") ||
                                         kv.Key.StartsWith("pool_u") || kv.Key.StartsWith("day_u") || kv.Key.StartsWith("streak_u") ||
                                         kv.Key.StartsWith("held_") || kv.Key == "queue_min" || kv.Key == "mission" || kv.Key == "mission_last" || kv.Key == "mission_free" || kv.Key == "heat_price" || kv.Key == "price_rule" || kv.Key == "lurker" || kv.Key == "pooled" || kv.Key == "screen" || kv.Key == "armed_fnaf" || kv.Key == "nightshift" || kv.Key == "noise" ||
                                         kv.Key == "bonus" || kv.Key == "today" || kv.Key == "daily_free" || kv.Key == "heat" || kv.Key == "heat_on" || kv.Key == "heat_band" || kv.Key == "caught_on" || kv.Key == "caught_last" ||
                                         kv.Key == "where_on" || kv.Key == "gtime" || kv.Key == "where" || kv.Key == "doing" || kv.Key == "weather")) sb.Append(kv.Key + "=" + kv.Value + "\n");   // 1.9.56 where/doing
        lock (queue) { int wi = 0; foreach (var w in queue) sb.Append("wait_" + (++wi) + "=" + w.Scare.Split(' ')[0] + " " + (long)Math.Max(0, (w.Due - DateTime.UtcNow).TotalSeconds) + " " + w.Name.Replace("\n", " ") + "\n"); }
        foreach (var l in PotBus()) sb.Append(l + "\n");
        foreach (var kv in m.Where(kv => kv.Key.StartsWith("cd_") || kv.Key == "big_left"))   // 1.9.64 big_left: big-scare gap
        {
            long left;
            if (long.TryParse(kv.Value, out left) && left - age > 0) sb.Append(kv.Key + "=" + (left - age) + "\n");
        }
        // 1.9.33 parity: armed teases (payoff cheaper now), seconds left as of now
        foreach (var kv in m.Where(kv => kv.Key.StartsWith("armed_")))
        {
            var f = kv.Value.Split(' ');
            long left;
            if (f.Length >= 2 && long.TryParse(f[1], out left) && left - age > 0) sb.Append(kv.Key + "=" + f[0] + " " + (left - age) + "\n");
        }
        foreach (var kv in m.Where(kv => kv.Key.StartsWith("cost_payoff_"))) sb.Append(kv.Key + "=" + kv.Value + "\n");
        // 1.9.64: this game's prices last, cut at a whole entry so wallets and cooldowns above always fit (prices not sent
        // follow price_rule on the other side)
        string costs = "costs=" + CostDiff();   // 1.9.53 this game's prices for the other players' apps
        int room = 1900 - sb.Length - 1;
        if (costs.Length > room) { int cut = room > 6 ? costs.LastIndexOf(',', Math.Min(room, costs.Length - 1)) : -1; costs = cut > 6 ? costs.Substring(0, cut) : "costs="; }
        if (room > 6) sb.Append(costs + "\n");
        string body = sb.Length > 1900 ? sb.ToString(0, 1900) : sb.ToString();
        if (statusMsgId != null) Http("PATCH", BusUrl("/" + statusMsgId), BusText(body, false), true);
        else statusMsgId = Str(Json.DeserializeObject(Http("POST", BusUrl(""), BusText(body), true)) as Dictionary<string, object>, "id");
    }

    // ---------------------------------------------------------------- Spook Points wallets (1.9.36)
    // One wallet per haunter for every player (user 2026-12-04). The game mod keeps the wallets in haunt_wallets.txt
    // (key=points next_point_time version day). Each copy posts them in ONE "HB1 wal <player_id>" message in #haunt-bus
    // when they change; a copy that sees a newer version (higher v) of a wallet writes "wallet <key> ..." into its
    // game's inbox, and the mod takes it. The player's own "host" wallet is never shared.
    static string walMsgId, walLast;
    static readonly Dictionary<string, long> walSent = new Dictionary<string, long>();
    static Dictionary<string, string[]> ReadWallets(string text)
    {
        var d = new Dictionary<string, string[]>();
        foreach (string raw in text.Split('\n'))
        {
            string l = raw.Trim();
            int eq = l.IndexOf('=');
            if (eq <= 0 || l.StartsWith("#") || l.StartsWith("HB1")) continue;
            string[] f = l.Substring(eq + 1).Split(' ');
            long n;
            if (f.Length < 4 || !long.TryParse(f[0], out n) || !long.TryParse(f[1], out n) || !long.TryParse(f[2], out n)) continue;
            string k = l.Substring(0, eq);
            if (k == "host" || k.Contains(" ")) continue;
            d[k] = f.Take(4).ToArray();
        }
        return d;
    }
    static Dictionary<string, string[]> LocalWallets()
    {
        try
        {
            string f = Path.Combine(Dir, "haunt_wallets.txt");
            return File.Exists(f) ? ReadWallets(File.ReadAllText(f)) : new Dictionary<string, string[]>();
        }
        catch { return new Dictionary<string, string[]>(); }
    }
    static string WalPid(string c) { int nl = c.IndexOf('\n'); string h = nl < 0 ? c : c.Substring(0, nl); return h.Length > 8 ? h.Substring(8).Trim() : ""; }
    static void PublishWallets()
    {
        var w = LocalWallets();
        if (w.Count == 0) return;
        var sb = new StringBuilder("HB1 wal " + PlayerId + "\n");
        foreach (var kv in w.OrderByDescending(kv => long.Parse(kv.Value[2])))
        {
            string l = kv.Key + "=" + string.Join(" ", kv.Value) + "\n";
            if (sb.Length + l.Length > 1900) break;
            sb.Append(l);
        }
        string body = sb.ToString();
        if (body == walLast) return;
        try
        {
            if (walMsgId != null) Http("PATCH", BusUrl("/" + walMsgId), BusText(body, false), true);
            else walMsgId = Str(Json.DeserializeObject(Http("POST", BusUrl(""), BusText(body), true)) as Dictionary<string, object>, "id");
            walLast = body;
        }
        catch (Exception e) { if (e.Message.Contains("HTTP 404")) walMsgId = null; else throw; }
    }
    static void OnWallets(string c)
    {
        if (WalPid(c) == "" || WalPid(c) == PlayerId) return;
        var mine = LocalWallets();
        int n = 0;
        foreach (var kv in ReadWallets(c))
        {
            long v = long.Parse(kv.Value[2]), have = -1, sent;
            string[] l;
            if (mine.TryGetValue(kv.Key, out l)) long.TryParse(l[2], out have);
            if (v <= have) continue;
            lock (walSent)
            {
                if (walSent.TryGetValue(kv.Key, out sent) && sent >= v) continue;
                walSent[kv.Key] = v;
            }
            WriteInbox("wallet " + kv.Key + " " + string.Join(" ", kv.Value));
            n++;
        }
        if (n > 0) Log("Spook Points: " + n + " wallet(s) updated from another player's game.");
    }

    static Remote ParseStatus(string c)
    {
        var lines = c.Split('\n');
        if (lines[0].Length <= 7) return null;
        var r = new Remote { Name = lines[0].Substring(7).Trim(), Seen = DateTime.UtcNow };
        foreach (var l in lines.Skip(1)) { int eq = l.IndexOf('='); if (eq > 0) r.Kv[l.Substring(0, eq)] = l.Substring(eq + 1); }
        string id;
        if (r.Kv.TryGetValue("pid", out id) && id != "") r.Id = id;
        return r;
    }

    // MESSAGE_CREATE / MESSAGE_UPDATE in #haunt-bus written by this bot (any copy)
    static void OnBus(string t, Dictionary<string, object> d)
    {
        if (busChannel == null || Str(d, "channel_id") != busChannel) return;
        var a = d.ContainsKey("author") ? d["author"] as Dictionary<string, object> : null;
        string c = Str(d, "content"), mid = Str(d, "id");
        if (a == null || Str(a, "id") != botId || c == null) return;
        if (c.StartsWith("HB1 st ")) { var r = ParseStatus(c); if (r != null) { r.MsgId = mid; BoardPut(r); } return; }
        if (c.StartsWith("HB1 wal ")) { try { OnWallets(c); } catch (Exception e) { Log("Spook Points: " + e.Message); } return; }
        if (t != "MESSAGE_CREATE") return;
        ThreadPool.QueueUserWorkItem(_ =>
        {
            try
            {
                int nl = c.IndexOf('\n');
                string[] h = (nl < 0 ? c : c.Substring(0, nl)).Split(' ');
                string rest = nl < 0 ? "" : c.Substring(nl + 1).Trim();
                if (h.Length >= 5 && h[1] == "cmd")   // HB1 cmd <rid> <target> <from>
                {
                    if (Nm(h[3]) != Nm(Me) && h[3] != "everyone") return;
                    lock (busDone) if (!busDone.Add(h[2])) return;
                    string text = RunBoard(rest, h[4], h.Length >= 6 ? h[5] : null, h[2]);   // h[5]: the sender's Discord id (1.9.37)
                    Http("POST", BusUrl(""), BusText("HB1 res " + h[2] + " " + Nm(Me) + "\n" + text), true);
                }
                else if (h.Length >= 4 && h[1] == "res")   // HB1 res <rid> <player>
                {
                    lock (myCmds) if (!myCmds.Contains(h[2])) return;
                    BoardSay("[" + h[3] + "] " + rest);
                    try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { }
                }
            }
            catch (Exception e) { Log("Player board: " + e.Message); }
        });
    }

    // A board command for this PC's game: the same path as a friend's /scare (budget, cooldowns, waiting while asleep).
    static string RunBoard(string line, string from, string uid = null, string busRid = null)
    {
        // trust boundary: one line, a known scare, arguments only hex (the email words)
        if (!System.Text.RegularExpressions.Regex.IsMatch(line, "^[a-z0-9_]+( [0-9A-F]{0,2000}){0,3}( skip=1)?$")) return "Not a scare I know.";   // 1.9.65 skip the wait   // 1.9.33: email sender = 3rd
        long age;
        ReadStatus(out age);
        if (age > 15) return "The game is not running (or the Haunt mod is not loaded) right now.";
        if (line == "panic")
        {
            WriteInbox("panic from=board:" + Safe(from));
            ClearQueue("PANIC");
            Log(from + " pressed PANIC on the player board.");
            return "PANIC: everything stopped and the Haunt mod is off.";
        }
        if (!Known(line.Split(' ')[0])) return "Not a scare I know.";
        int rid = Interlocked.Increment(ref requestId);
        string payer = uid != null && System.Text.RegularExpressions.Regex.IsMatch(uid, "^[0-9]{5,25}$") ? "discord:" + Safe(from) + "#" + uid : BoardKey(from);
        WriteInbox("fx " + line + " from=" + payer + " id=" + rid);   // the board user's own Spook Points (their Discord wallet once linked)
        string answer = null;
        for (int i = 0; i < 16 && answer == null; i++) { Thread.Sleep(250); answer = FindResult(rid); }
        string text = answer ?? "Sent, but the game did not answer yet (loading or a long pause?).";
        if (busRid != null && text.StartsWith("Waiting:")) WatchHeld(rid, null, busRid, line.Split(' ')[0], from);
        PhScared(line.Split(' ')[0], uid, from, text);   // 1.9.85 phone alerts
        LogSpoiler(from + " -> " + line.Split(' ')[0] + " (player board): " + text);
        return text;
    }

    // From the window: line = "<scare>", "email <hex> <hex>" or "panic"; target = a player name or "everyone".
    public static void SendBoard(string target, string line)
    {
        if (busChannel == null || !running) { BoardSay("Not sent: " + (running ? "there is no #" + BusName + " channel (see the log)." : "HauntBot is not connected (step 2: Start).")); return; }
        string rid = Guid.NewGuid().ToString("N").Substring(0, 10);
        if (line.Length > 1900) { BoardSay("Not sent: too long for one Discord message. Make the email shorter."); return; }
        lock (myCmds) myCmds.Add(rid);
        ThreadPool.QueueUserWorkItem(_ =>
        {
            string mid = null;
            try { mid = Str(Json.DeserializeObject(Http("POST", BusUrl(""), BusText("HB1 cmd " + rid + " " + Nm(target) + " " + Nm(Me) + (MyWalletKey().StartsWith("u") ? " " + MyWalletKey().Substring(1) : "") + "\n" + line), true)) as Dictionary<string, object>, "id"); }
            catch (Exception e) { BoardSay("Not sent: " + e.Message); }
            Thread.Sleep(30000);   // answers come within a few seconds; then the command is removed from the channel
            if (mid != null) try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { }
            Thread.Sleep(15 * 60000);   // 1.9.55: a waiting scare (player asleep/paused) answers again when it plays, up to 10 min later
            lock (myCmds) myCmds.Remove(rid);
        });
    }

    internal static string BoardKey(string player) { return "discord:board-" + Safe(player); }
    // 1.9.22 (user): the board's scare list uses the same price groups as /spook1../spook10 (Tiers, this game's prices);
    // Discord's /spook2b splits are merged back into one price. Pool-only spooks need a pot, so they are not here.
    // 1.9.53: the prices of the game the scare goes to (a friend's game charges its own prices), else this game's
    internal static Dictionary<string, int> BoardPrices(string target)
    {
        if (target == null || target == "everyone" || target.Equals(Me, StringComparison.OrdinalIgnoreCase)) return Prices();
        return RemotePrices(FindOnline(target)) ?? Prices();
    }
    // 1.9.69 (user 2026-12-08): base prices, before the big-scare half price and the heat price, for "Show discounts" in
    // Pick a scare. The running game writes base_<id> (mod 1.9.69); else this version's DefaultCost. A friend's teases:
    // this game's tease base if known, else his price (no discount shown).
    internal static Dictionary<string, int> BoardBasePrices(string target)
    {
        var cur = BoardPrices(target);
        var p = new Dictionary<string, int>(cur);
        foreach (var kv in DefaultCost) p[kv.Key] = kv.Value;
        long age;
        var m = ReadStatus(out age);
        bool local = target == null || target == "everyone" || target.Equals(Me, StringComparison.OrdinalIgnoreCase);
        if (age <= PriceFreshSeconds)
            foreach (var kv in m)
            {
                int c;
                if (!kv.Key.StartsWith("base_") || !int.TryParse(kv.Value, out c)) continue;
                string id = kv.Key.Substring(5);
                if (local || IsTease(id)) p[id] = c;
            }
        return p;
    }
    internal static string BoardPriceKey(string target) { return string.Join(",", BoardPrices(target).OrderBy(k => k.Key).Select(k => k.Key + "=" + k.Value)); }
    internal static List<KeyValuePair<int, List<string[]>>> BoardTiers(string target = null, bool sale = true)
    {
        var p = sale ? BoardPrices(target) : BoardBasePrices(target);   // 1.9.69 sale=false: base prices
        int c = 0;
        // user 2026-12-07: the list stopped at 12 points; the 13+ pool spooks (bought together with /haunt-pot) show too
        var pooled = Scares.Where(s => Pooled.Contains(s[0])).Select(s => new[] { s[0], s[1] + " [pool: /haunt-pot]" });
        return Tiers(p).SelectMany(t => t.Value).Concat(pooled).Concat(Teases).Where(x => x[0] != "voice" && x[0] != "soundboard")   // 1.9.29 teases too
            .GroupBy(x => p.TryGetValue(x[0], out c) ? c : -1).OrderBy(g => g.Key)
            .Select(g => new KeyValuePair<int, List<string[]>>(g.Key, g.ToList())).ToList();
    }
    internal static string Pts(int c) { return c < 0 ? "?" : c + (c == 1 ? " pt" : " pts"); }
    internal static string Label(string scare) { var s = Scares.FirstOrDefault(x => x[0] == scare) ?? Teases.FirstOrDefault(x => x[0] == scare); return s != null ? s[1] : scare; }

    // ---------------------------------------------------------------- ritual (scare 46, 1.9.6)
    // /haunt-ritual posts a message everyone in the channel sees, with a Join button. Friends with the Haunter role
    // join within 30 s. Enough of them (ritual_min from the game, default 2): HauntBot sends "fx ritual <n>" and the
    // mod picks the big scare (4+ = the HUNT). It costs nobody Spook Points; the mod gives it its own cooldown. Which
    // scare it was stays a surprise in the channel. Too few: "the ritual failed" and 5 min before the next one.
    internal class Ritual { public string Rid, Tok; public HashSet<string> Uids = new HashSet<string>(); public List<string> Names = new List<string>(); }
    static readonly Dictionary<string, Ritual> rituals = new Dictionary<string, Ritual>();
    static DateTime ritualFailUntil = DateTime.MinValue;
    const int RitualSeconds = 30;

    static int RitualMin()
    {
        long a;
        var m = ReadStatus(out a);
        int n;
        return m.ContainsKey("ritual_min") && int.TryParse(m["ritual_min"], out n) ? Math.Max(2, n) : 2;
    }

    static string RitualText(Ritual r, int need)
    {
        string who;
        lock (r) who = string.Join(", ", r.Names);
        return "\U0001F56F️ **A ritual has begun" + (PlayerName != "" ? " for " + PlayerName : "") + ".** Press **Join** within " + RitualSeconds +
               " s. It needs " + need + " friends.\nJoined (" + r.Uids.Count + "): " + who;
    }

    static object[] RitualButton(Ritual r)
    {
        return new object[] { new Dictionary<string, object> { { "type", 1 }, { "components", new object[] {
            new Dictionary<string, object> { { "type", 2 }, { "style", 1 }, { "label", "Join the ritual" }, { "custom_id", "ritual:" + r.Rid + ":" + Nm(Me) } } } } } };
    }

    static void RitualStart(string id, string tok, string uid, string uname)
    {
        long age;
        var st = ReadStatus(out age);
        if (age > 15) { Reply(id, tok, "The player's game is not running (or the Haunt mod is not loaded) right now.", true); return; }
        long cdl;
        if (st.ContainsKey("cd_ritual") && long.TryParse(st["cd_ritual"], out cdl) && cdl > 0) { Reply(id, tok, "The spirits are resting. Next ritual in " + Span((int)cdl) + ".", true); return; }
        lock (rituals)
        {
            if (rituals.Count > 0) { Reply(id, tok, "A ritual is already running. Press Join on it.", true); return; }
            if (DateTime.UtcNow < ritualFailUntil) { Reply(id, tok, "The last ritual failed. Try again in " + Span((int)Math.Ceiling((ritualFailUntil - DateTime.UtcNow).TotalSeconds)) + ".", true); return; }
        }
        var r = new Ritual { Rid = Guid.NewGuid().ToString("N").Substring(0, 8), Tok = tok };
        r.Uids.Add(uid); r.Names.Add(uname);
        int need = RitualMin();
        bool acked = TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> {
            { "content", RitualText(r, need) }, { "components", RitualButton(r) }, { "flags", 4096 }, { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } } } }));
        if (!acked) return;   // another copy took it
        lock (rituals) rituals[r.Rid] = r;
        LogSpoiler(uname + " started a ritual.");
        PhTeam("rit:" + r.Rid, "Ritual for " + Me, uname + " started a ritual against " + Me + ". Join it: it needs " + need + " friends.", uid);   // 1.9.85 phone alert
        new Thread(() =>
        {
            Thread.Sleep(RitualSeconds * 1000);
            lock (rituals) rituals.Remove(r.Rid);
            int n = r.Uids.Count;
            need = RitualMin();
            string text;
            if (n < need)
            {
                ritualFailUntil = DateTime.UtcNow.AddMinutes(5);
                text = "\U0001F56F️ The ritual failed: only " + n + " of " + need + " joined. Next try in 5 min.";
                LogSpoiler("The ritual failed (" + n + " of " + need + ").");
            }
            else
            {
                int rid = Interlocked.Increment(ref requestId);
                WriteInbox("fx ritual " + n + " from=discord:ritual id=" + rid);
                string answer = null;
                for (int i = 0; i < 16 && answer == null; i++) { Thread.Sleep(250); answer = FindResult(rid); }
                // the channel never learns which scare it was (surprise); a refusal reason is fine to show
                text = answer == null ? "\U0001F56F️ The ritual is done, but the game did not answer yet."
                     : answer.StartsWith("Done") ? "\U0001F56F️ The ritual worked (" + n + " joined). Something big is coming."
                     : answer.StartsWith("Waiting") ? "\U0001F56F️ The ritual worked (" + n + " joined). It strikes as soon as the player is awake and playing."
                     : "\U0001F56F️ The ritual was heard, but nothing could happen: " + answer.Replace("Did not happen: ", "");
                LogSpoiler("Ritual of " + n + ": " + (answer ?? "no answer"));
            }
            try { Http("PATCH", Api + "/webhooks/" + appId + "/" + r.Tok + "/messages/@original", Json.Serialize(new Dictionary<string, object> { { "content", text }, { "components", new object[0] } }), false); }
            catch (Exception e) { Log("Could not update the ritual message: " + e.Message); }
        }) { IsBackground = true, Name = "ritual" }.Start();
    }

    static void RitualJoin(string id, string tok, string cid, Dictionary<string, object> member, string gid, string uid, string uname, bool admin)
    {
        string[] p = cid.Split(':');   // ritual:<rid>:<player>
        if (p.Length < 3 || p[2] != Nm(Me)) return;   // another player's copy
        Ritual r;
        lock (rituals) rituals.TryGetValue(p[1], out r);
        Func<string, bool> say = t => TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "content", t }, { "flags", 64 } } } }));
        if (r == null) { say("This ritual is over."); return; }
        if (!admin && !MayRole(member, gid)) { say("You need the '" + roleName + "' role to join."); return; }
        { string no = Refusal(uid, gid); if (no != null) { say(no); return; } }
        NoteHaunter(uid, uname, gid);
        lock (r)
        {
            if (r.Uids.Contains(uid)) { say("You already joined."); return; }
            r.Uids.Add(uid); r.Names.Add(uname);
        }
        TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", new Dictionary<string, object> {
            { "content", RitualText(r, RitualMin()) }, { "components", RitualButton(r) }, { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } } } }));
    }

    // ---------------------------------------------------------------- fear pots (1.9.7)
    // /haunt-pot: friends chip in Spook Points for one scare; it happens as soon as the price is reached.
    // /haunt-vote: 2-3 scares; friends put points on one; when time is up the one with the most points that reached
    // its price happens, paid only by the friends on it. Price = the scare's cost minus the teamwork discount, open
    // for pot_min minutes (both in Haunt > Limits > Budget rules). Nothing is paid unless the scare happens.
    // Kept from the haunted player: the starter's message is only visible to the starter, alerts go by DM to friends
    // who typed /haunt-notify and never to whoever /haunt-iam linked to this player, nothing goes into the window log,
    // and his own board never shows them (other PCs' boards get them hex-encoded through #haunt-bus).
    internal class Pot
    {
        public string Id, Tok, Final, Starter; public bool Vote, Done, Confirmed; public string[] Opts; public DateTime Ends;
        public Dictionary<string, int>[] In; public readonly Dictionary<string, string> Names = new Dictionary<string, string>();
        public readonly List<string[]> Dms = new List<string[]>();   // { channel id, message id }
    }
    static readonly Dictionary<string, Pot> pots = new Dictionary<string, Pot>();
    static readonly string NotifyFile = Path.Combine(Dir, "hauntbot_notify.txt"), IamFile = Path.Combine(Dir, "hauntbot_iam.txt");
    internal static readonly string[] NoPot = { "random", "voice", "soundboard", "email", "lurker_now", "lurker_end", "noise_tap", "noise_unleash", "noise_end" };

    // <uid>=<value> files; every copy keeps its own (each one sees every command)
    static Dictionary<string, string> KvFile(string file, string key, string set)
    {
        lock (fileLock)
        {
            var m = new Dictionary<string, string>();
            try { foreach (var l in File.ReadAllLines(file)) { int k = l.IndexOf('='); if (k > 0) m[l.Substring(0, k)] = l.Substring(k + 1); } } catch { }
            if (key != null)
            {
                if (set == null) m.Remove(key); else m[key] = set;
                try { File.WriteAllLines(file, m.Select(kv => kv.Key + "=" + kv.Value).ToArray()); } catch { }
            }
            return m;
        }
    }
    // is this Discord user the player of this PC (/haunt-iam)?
    // 1.9.33: /haunt-iam stores "name|player_id" on the named player's own PC. Before, only the name was kept, so after a
    // rename the player was no longer recognised and got pot, vote and mission DMs about their own game again.
    static bool IsMe(string uid)
    {
        string p;
        if (uid == null || !KvFile(IamFile, null, null).TryGetValue(uid, out p)) return false;
        int bar = p.IndexOf('|');
        if (bar >= 0 && p.Substring(bar + 1) == PlayerId) return true;
        return (bar >= 0 ? p.Substring(0, bar) : p).Equals(Me, StringComparison.OrdinalIgnoreCase);
    }
    internal static bool Linked() { return KvFile(IamFile, null, null).Keys.Any(IsMe); }
    // 1.9.37: the wallet this PC's player board pays from: the player's own Discord wallet ("u<id>") once /haunt-iam linked
    // them, so the board and Discord share ONE wallet and ONE daily free scare; before /haunt-iam the board's own one.
    internal static string MyWalletKey()
    {
        foreach (var k in KvFile(IamFile, null, null).Keys) if (k.Length > 0 && k.All(char.IsDigit) && IsMe(k)) return "u" + k;
        return BoardKey(Me);
    }
    // user's choice: until the player typed /haunt-iam we can't tell their account apart, so no pot/vote/mission DMs at all
    static bool dmHintLogged;
    static void DmHint()
    {
        if (dmHintLogged) return;
        dmHintLogged = true;
        Log("No DMs to friends yet: type /haunt-iam" + (PlayerName != "" ? " player:" + PlayerName : "") + " in Discord once, so HauntBot knows which account is yours and never DMs you about your own game.");
    }
    // the app's Save after a rename: links made with the old name keep pointing at this PC
    internal static void Renamed(string old)
    {
        if (string.IsNullOrEmpty(old)) return;
        foreach (var kv in KvFile(IamFile, null, null))
        {
            int bar = kv.Value.IndexOf('|');
            string n = bar >= 0 ? kv.Value.Substring(0, bar) : kv.Value;
            if (n.Equals(old, StringComparison.OrdinalIgnoreCase) || (bar >= 0 && kv.Value.Substring(bar + 1) == PlayerId)) KvFile(IamFile, kv.Key, Me + "|" + PlayerId);
        }
    }
    static long Unix(DateTime t) { return (long)(t - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds; }
    static int Num(Dictionary<string, string> st, string k, int def) { int n; return st.ContainsKey(k) && int.TryParse(st[k], out n) ? n : def; }

    static int PotPrice(string scare, Dictionary<string, string> st)
    {
        int c;
        Prices().TryGetValue(scare, out c);
        return (int)Math.Ceiling(c * (100 - Num(st, "pot_discount", 0)) / 100.0);
    }

    static string PotLines(Pot p, Dictionary<string, string> st, bool names)
    {
        var sb = new StringBuilder();
        lock (p)
            for (int i = 0; i < p.Opts.Length; i++)
                sb.Append("\n" + (names ? "**" + Label(p.Opts[i]) + "**" : Label(p.Opts[i])) + ": " + p.In[i].Values.Sum() + "/" + PotPrice(p.Opts[i], st) + " points" +
                          (names && p.In[i].Count > 0 ? " (" + string.Join(", ", p.In[i].Select(kv => p.Names[kv.Key] + " " + kv.Value)) + ")" : ""));
        return sb.ToString();
    }

    static string PotText(Pot p)
    {
        long a;
        var st = ReadStatus(out a);
        string head = p.Final ?? ((p.Vote ? "\U0001F5F3️ **Fear vote** for " + Me + ": put your points on one scare. When time is up, the one with the most points that reached its price happens."
                                          : "\U0001FA99 **Fear pot** for " + Me + ": chip in Spook Points. It happens as soon as the price is reached.") +
                                  " Closes <t:" + Unix(p.Ends) + ":R>. Nobody pays unless it happens.");
        string pool = "";
        if (p.Final == null && !p.Vote && Pooled.Contains(p.Opts[0]))
            pool = PotReady(p, st) ? "\n**Price reached.** A second friend (not the one who opened this pot) presses **Confirm** to send it."
                                   : "\nPool-only spook: when the price is reached, a second friend has to confirm it.";
        return head + PotLines(p, st, true) + pool;
    }
    static bool PotReady(Pot p, Dictionary<string, string> st) { int sum; lock (p) sum = p.In[0].Values.Sum(); return sum >= PotPrice(p.Opts[0], st); }

    static Dictionary<string, object> Btn(int style, string label, string cid)
    {
        return new Dictionary<string, object> { { "type", 2 }, { "style", style }, { "label", label.Length > 78 ? label.Substring(0, 78) : label }, { "custom_id", cid } };
    }

    static object[] PotButtons(Pot p)
    {
        if (p.Done) return new object[0];
        var b = new List<object>();
        for (int i = 0; i < p.Opts.Length; i++) b.Add(Btn(1, "+1 point" + (p.Vote ? " on " + Label(p.Opts[i]) : ""), "pot:" + p.Id + ":" + i + ":" + Nm(Me)));
        b.Add(Btn(2, "Take my points back", "pot:" + p.Id + ":x:" + Nm(Me)));
        long a;
        if (!p.Vote && Pooled.Contains(p.Opts[0]) && PotReady(p, ReadStatus(out a))) b.Add(Btn(3, "Confirm", "pot:" + p.Id + ":c:" + Nm(Me)));
        return new object[] { new Dictionary<string, object> { { "type", 1 }, { "components", b.ToArray() } } };
    }

    static string PotBody(Pot p, int type, bool hidden)
    {
        var data = new Dictionary<string, object> { { "content", PotText(p) }, { "components", PotButtons(p) }, { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } };
        if (hidden) data["flags"] = 64;
        return type == 0 ? Json.Serialize(data) : Json.Serialize(new Dictionary<string, object> { { "type", type }, { "data", data } });
    }

    static void PotStart(string id, string tok, string uid, string uname, string[] opts, bool vote)
    {
        long age;
        var st = ReadStatus(out age);
        if (age > 15) { Reply(id, tok, "The player's game is not running (or the Haunt mod is not loaded) right now.", true); return; }
        if (IsMe(uid)) { Reply(id, tok, "That's your own game. Pots are for the friends who haunt you.", true); return; }
        opts = opts.Where(o => !string.IsNullOrEmpty(o)).Distinct().ToArray();
        foreach (var o in opts)
            if (!Scares.Any(s => s[0] == o) || NoPot.Contains(o)) { Reply(id, tok, "This scare can't go in a pot: " + o, true); return; }
        if (vote && opts.Any(o => Pooled.Contains(o))) { Reply(id, tok, "Pool-only spooks go in /haunt-pot, not in a vote.", true); return; }
        if (opts.Length == 0 || (vote && opts.Length < 2)) { Reply(id, tok, vote ? "A vote needs 2 or 3 different scares." : "Pick a scare.", true); return; }
        lock (pots) if (pots.Count >= 3) { Reply(id, tok, "3 pots are already open for this player. Join those first.", true); return; }
        var p = new Pot { Id = Guid.NewGuid().ToString("N").Substring(0, 8), Tok = tok, Vote = vote, Opts = opts, Starter = uid,
                          Ends = DateTime.UtcNow.AddMinutes(Math.Max(1, Num(st, "pot_min", 3))), In = opts.Select(_ => new Dictionary<string, int>()).ToArray() };
        if (!TryCallback(id, tok, PotBody(p, 4, true))) return;   // another copy took it
        lock (pots) pots[p.Id] = p;
        PhTeam("pot:" + p.Id, (vote ? "Vote" : "Fear pot") + " for " + Me, uname + (vote ? " started a vote: " : " opened a fear pot: ") + string.Join(" / ", opts.Select(o => Label(o).Replace("POOL: ", ""))) +
            ". Put in points within " + Math.Max(1, Num(st, "pot_min", 3)) + " min.", uid);   // 1.9.85 phone alert
        new Thread(() =>
        {
            // DM everyone who asked for alerts, except the starter (he has his own message) and the haunted player
            if (!Linked()) DmHint();
            else foreach (var u in KvFile(NotifyFile, null, null).Keys)
            {
                if (u == uid || IsMe(u)) continue;
                try
                {
                    string ch = Str(Json.DeserializeObject(Http("POST", Api + "/users/@me/channels", Json.Serialize(new Dictionary<string, object> { { "recipient_id", u } }), true)) as Dictionary<string, object>, "id");
                    string msg = Str(Json.DeserializeObject(Http("POST", Api + "/channels/" + ch + "/messages", PotBody(p, 0, false), true)) as Dictionary<string, object>, "id");
                    lock (p) p.Dms.Add(new[] { ch, msg });
                }
                catch { }   // DMs closed: that friend just doesn't get it
            }
            while (!p.Done && DateTime.UtcNow < p.Ends) Thread.Sleep(1000);
            PotClose(p, -1);
        }) { IsBackground = true, Name = "pot" }.Start();
    }

    static int PledgedBy(string key)
    {
        int n = 0;
        List<Pot> all;
        lock (pots) all = pots.Values.ToList();   // never hold pots and a pot together (lock order)
        foreach (var p in all) lock (p) foreach (var m in p.In) { int v; if (m.TryGetValue(key, out v)) n += v; }
        return n;
    }

    static void PotButton(string id, string tok, string cid, Dictionary<string, object> d, string gid)
    {
        string[] c = cid.Split(':');   // pot:<id>:<option or x>:<player>
        if (c.Length < 4 || c[3] != Nm(Me)) return;   // another player's copy
        var member = d.ContainsKey("member") ? d["member"] as Dictionary<string, object> : null;
        var user = (member != null ? member["user"] : d.ContainsKey("user") ? d["user"] : null) as Dictionary<string, object>;
        string uid = Str(user, "id"), uname = Str(user, "global_name") ?? Str(user, "username") ?? "friend";
        Func<string, bool> say = t => TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "content", t }, { "flags", 64 } } } }));
        Pot p;
        lock (pots) pots.TryGetValue(c[1], out p);
        if (p == null || p.Done) { say("This pot is closed."); return; }
        if (IsMe(uid)) { say("That's your own game."); return; }
        bool allowed = member != null ? (IsAdmin(member) && IsHome(gid)) || MayRole(member, gid) : KvFile(NotifyFile, null, null).ContainsKey(uid);   // in a DM: checked at /haunt-notify
        if (!allowed) { say("You need the '" + roleName + "' role."); return; }
        { string no = Refusal(uid, gid); if (no != null) { say(no); return; } }
        NoteHaunter(uid, uname, gid);
        string key = "u" + uid;
        long a;
        var st = ReadStatus(out a);
        int max = Num(st, "budget_max", 10), have = Num(st, "pool_" + key, max), used = PledgedBy(key);
        if (c[2] == "c")   // pool-only spook: a second friend sends it
        {
            if (p.Vote || !Pooled.Contains(p.Opts[0]) || !PotReady(p, st)) { say("The price isn't reached yet."); return; }
            if (uid == p.Starter) { say("A second friend has to confirm (not the one who opened the pot)."); return; }
            lock (p) { if (p.Confirmed) return; p.Confirmed = true; }
            TryCallback(id, tok, PotBody(p, 7, false));
            new Thread(() => PotClose(p, 0)) { IsBackground = true }.Start();
            return;
        }
        lock (p)
        {
            if (c[2] == "x") foreach (var m in p.In) m.Remove(key);
            else
            {
                int i;
                if (!int.TryParse(c[2], out i) || i < 0 || i >= p.Opts.Length) return;
                for (int j = 0; j < p.In.Length; j++)
                    if (j != i && p.In[j].ContainsKey(key)) { say("Your points are on another scare. Take them back first."); return; }
                if (used + 1 > have) { say("You have no Spook Points left to put in (" + have + "/" + max + ", the rest is in pots)."); return; }
                int v;
                p.In[i].TryGetValue(key, out v);
                p.In[i][key] = v + 1;
                p.Names[key] = uname;
            }
        }
        TryCallback(id, tok, PotBody(p, 7, false));
        int sum;
        lock (p) sum = p.In[0].Values.Sum();
        if (!p.Vote && sum >= PotPrice(p.Opts[0], st) && !Pooled.Contains(p.Opts[0])) new Thread(() => PotClose(p, 0)) { IsBackground = true }.Start();
        else new Thread(() => PotRefresh(p)) { IsBackground = true }.Start();
    }

    static void PotRefresh(Pot p)
    {
        string body = PotBody(p, 0, false);
        List<string[]> dms;
        lock (p) dms = p.Dms.ToList();
        foreach (var m in dms) try { Http("PATCH", Api + "/channels/" + m[0] + "/messages/" + m[1], body, true); } catch { }
        try { Http("PATCH", Api + "/webhooks/" + appId + "/" + p.Tok + "/messages/@original", body, false); } catch { }
    }

    static void PotClose(Pot p, int pick)
    {
        lock (p) { if (p.Done) return; p.Done = true; }
        lock (pots) pots.Remove(p.Id);
        long a;
        var st = ReadStatus(out a);
        if (pick < 0)   // time is up: the most points among those that reached their price
        {
            int best = -1;
            lock (p)
                for (int i = 0; i < p.Opts.Length; i++)
                {
                    int s = p.In[i].Values.Sum();
                    if (s >= PotPrice(p.Opts[i], st) && (best < 0 || s > p.In[best].Values.Sum())) best = i;
                }
            pick = best;
            if (pick == 0 && !p.Vote && Pooled.Contains(p.Opts[0]) && !p.Confirmed) { p.Final = "The pot closed: no second friend confirmed it. Nobody paid."; PotRefresh(p); return; }
        }
        string what = p.Vote ? "vote" : "pot";
        if (pick < 0) p.Final = "The " + what + " closed: nothing reached its price. Nobody paid.";
        else
        {
            string pay, who;
            lock (p)
            {
                pay = string.Join(",", p.In[pick].Select(kv => kv.Key + "~" + kv.Value));
                who = string.Join(", ", p.In[pick].Keys.Select(k => p.Names[k]));
            }
            int rid = Interlocked.Increment(ref requestId);
            WriteInbox("fx " + p.Opts[pick] + " pot=" + pay + " from=discord:pot id=" + rid);
            string ans = null;
            for (int i = 0; i < 16 && ans == null; i++) { Thread.Sleep(250); ans = FindResult(rid); }
            if (ans != null) { int cut = ans.IndexOf(" Your Spook Points now"); if (cut > 0) ans = ans.Substring(0, cut); }   // that's the pot's, not anyone's
            if (p.Opts[pick] == "clear_cd") PhScared("clear_cd", null, "A fear pot (" + who + ")", ans);   // 1.9.85 phone alert
            string l = "**" + Label(p.Opts[pick]) + "**";
            p.Final = ans == null ? "The " + what + " sent " + l + ", but the game did not answer yet."
                    : ans.StartsWith("Done") ? "✅ The " + what + " worked: " + l + " happened, paid by " + who + "."
                    : ans.StartsWith("Waiting") ? "The " + what + " worked: " + l + " happens as soon as the player is back (asleep or paused now). Points are used then."
                    : "The " + what + " picked " + l + ", but nothing happened (" + ans.Replace("Did not happen: ", "").TrimEnd('.') + "). Nobody paid.";
        }
        PotRefresh(p);
    }

    // for #haunt-bus: open pots, hex so a glance at the channel shows nothing readable
    static IEnumerable<string> PotBus()
    {
        long a;
        var st = ReadStatus(out a);
        List<Pot> open;
        lock (pots) open = pots.Values.Where(p => !p.Done).ToList();
        return open.Select(p => "pot_" + p.Id + "=" + Hex((p.Vote ? "Fear vote" : "Fear pot") + ", closes in " + Span((int)Math.Max(0, (p.Ends - DateTime.UtcNow).TotalSeconds)) + ":" + PotLines(p, st, false)));
    }
    internal static string UnHex(string h)
    {
        try { var b = new byte[h.Length / 2]; for (int i = 0; i < b.Length; i++) b[i] = Convert.ToByte(h.Substring(i * 2, 2), 16); return Encoding.UTF8.GetString(b); }
        catch { return ""; }
    }

    // ---------------------------------------------------------------- several players, one bot
    // Every haunted player's HauntBot logs in as the same bot (the host's token). Discord hands each command to every
    // copy; a copy acts only when the command's "player" is its own name or "everyone" (or has no player option).
    // Every copy registers the commands: it reads the player names already in the server's /scare and adds its own.
    public static string PlayerName = "";   // this PC's player
    // 1.9.33: the player: option is autocomplete, filled from the players whose HauntBot is there right now (the board
    // in #haunt-bus), not a fixed list. Before, every copy added the names already in the server's commands and nothing
    // ever removed one, so a renamed player's old name stayed for good. Multi = this server has several players.
    static volatile bool Multi;
    // the player names in the server's registered commands now (null = no player option at all / could not read)
    static List<string> ServerPlayers(string gid)
    {
        try
        {
            var cmds = Json.DeserializeObject(Http("GET", Api + "/applications/" + appId + "/guilds/" + gid + "/commands", null, true)) as object[];
            List<string> names = null;
            foreach (var c in (cmds ?? new object[0]).OfType<Dictionary<string, object>>().Where(c => IsSpook(Str(c, "name"))))
                foreach (var o in ((c.ContainsKey("options") ? c["options"] as object[] : null) ?? new object[0]).OfType<Dictionary<string, object>>().Where(o => Str(o, "name") == "player"))
                {
                    if (names == null) names = new List<string>();
                    foreach (var ch in ((o.ContainsKey("choices") ? o["choices"] as object[] : null) ?? new object[0]).OfType<Dictionary<string, object>>())
                    {
                        string n = Str(ch, "name");
                        if (n != null && !n.Equals("everyone", StringComparison.OrdinalIgnoreCase) && !names.Contains(n, StringComparer.OrdinalIgnoreCase)) names.Add(n);
                    }
                }
            return names;
        }
        catch (Exception e) { Log("Could not read the server's commands: " + e.Message); return null; }
    }
    // 1.9.35: player: is a fixed choice list again. In 1.9.33-1.9.34 it was autocomplete, but every HauntBot answers
    // every autocomplete and Discord shows the first answer: an older copy (a friend's 1.9.32 or older) answers ANY
    // autocomplete with the scare list, so player: showed scares (user, 2026-12-04). Choices need no answer from anyone.
    // Kept current by one copy (the "keeper": lowest player_id among HauntBots seen in the last 2 min): it compares the
    // server's list with the players there now every 30 s and rewrites the commands when they differ.
    static List<string> regPlayers = new List<string>();
    const int KeepSeconds = 120;
    static List<string> PresentPlayers()
    {
        var l = new List<string>();
        if (PlayerName != "") l.Add(PlayerName);
        foreach (var r in OnlinePlayers(KeepSeconds)) if (!l.Contains(r.Name, StringComparer.OrdinalIgnoreCase)) l.Add(r.Name);
        return l.Take(24).ToList();
    }
    static bool IsKeeper()
    {
        if (!BusReady || PlayerName == "") return false;
        string me = PlayerId;
        lock (Board) return !Board.Values.Any(r => r.Id != null && !IsMine(r) && (DateTime.UtcNow - r.Seen).TotalSeconds < KeepSeconds && string.CompareOrdinal(r.Id, me) < 0);
    }
    static bool SamePlayers(List<string> a, List<string> b)
    {
        return a != null && b != null && a.Count == b.Count && a.All(x => b.Contains(x, StringComparer.OrdinalIgnoreCase));
    }
    // names friends can pick now: this PC (when named), every other HauntBot seen in the last 40 s, then "everyone"
    static List<string> AvailablePlayers()
    {
        var l = new List<string>();
        if (PlayerName != "") l.Add(PlayerName);
        foreach (var r in OnlinePlayers()) if (!l.Contains(r.Name, StringComparer.OrdinalIgnoreCase)) l.Add(r.Name);
        return l;
    }
    static bool ForMe(string target)
    {
        return target == null || target.Equals("everyone", StringComparison.OrdinalIgnoreCase)
            || (PlayerName != "" && target.Equals(PlayerName, StringComparison.OrdinalIgnoreCase));
    }
    static string Tag(string text) { return PlayerName == "" ? text : "[" + PlayerName + "] " + text; }
    static Dictionary<string, object> PlayerOption(bool required, string emptyText = " (empty = everyone)")
    {
        var ch = regPlayers.Select(n => (object)new Dictionary<string, object> { { "name", n }, { "value", n } }).ToList();
        ch.Add(new Dictionary<string, object> { { "name", "everyone" }, { "value", "everyone" } });
        return new Dictionary<string, object> { { "name", "player" }, { "description", "Who (players online now)" + (required ? "" : emptyText) }, { "type", 3 }, { "required", required }, { "choices", ch.ToArray() } };
    }
    static object[] Options(params Dictionary<string, object>[] o) { return o.Where(x => x != null).Cast<object>().ToArray(); }

    // ---------------------------------------------------------------- gateway
    static async Task RunAsync()
    {
        using (var ws = new ClientWebSocket())
        {
            current = ws;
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
                            { "token", token }, { "intents", 1 | 128 | 512 },   // GUILDS (servers, roles, commands) + GUILD_VOICE_STATES (soundboard plays) + GUILD_MESSAGES (only #haunt-bus is read: the bot's own board messages). No message content, no voice audio.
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
            if (serversFresh) new Thread(() => { Thread.Sleep(60000); serversFresh = false; }) { IsBackground = true }.Start();   // 1.9.68
            appId = Str(d["application"] as Dictionary<string, object>, "id");
            var u = d["user"] as Dictionary<string, object>;
            var guilds = d["guilds"] as object[];
            BotName = Str(u, "username");
            botId = Str(u, "id");
            Log("Connected as " + BotName + ". Friends with the '" + roleName + "' role can scare you now.");
            if (!Linked()) Log("Tip: in Discord, type /haunt-iam" + (PlayerName != "" ? " player:" + PlayerName : "") + " once. Then you never get pot, vote or mission DMs about your own game.");
            State("Connected as " + BotName);
            if (guilds == null || guilds.Length == 0)
                Log("The bot is in no server yet. Invite it (as the server owner) with this link:\r\n  https://discord.com/oauth2/authorize?client_id=" + appId + "&scope=bot%20applications.commands&permissions=0");
        }
        else if (t == "GUILD_CREATE")
        {
            string gid = Str(d, "id");
            RoleScan(gid, d["roles"] as object[]);
            ServerKnown(gid, Str(d, "name"));
            BusFind(d);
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
        else if (t == "GUILD_DELETE")
        {
            // 1.9.67: kicked (or the server is down: "unavailable"). Forget it, so price and player-list updates stop trying.
            string gid = Str(d, "id");
            if (Str(d, "unavailable") == "True" || Str(d, "unavailable") == "true") return;
            string gname = GName(gid);
            lock (guildNames) guildNames.Remove(gid);
            haunterRole.Remove(gid);
            List<Waiting> gone;
            lock (queue) { gone = queue.Where(w => w.Gid == gid).ToList(); foreach (var w in gone) queue.Remove(w); }
            if (gone.Count > 0) QueueEvent();
            Log("The bot left the server '" + gname + "' (kicked or removed). Nobody there can scare you any more" + (gone.Count > 0 ? "; " + gone.Count + " waiting scare(s) from there cancelled" : "") + ".");
        }
        else if (t == "GUILD_ROLE_DELETE")
        {
            string gid = Str(d, "guild_id"), rid, del = Str(d, "role_id");
            if (gid != null && haunterRole.TryGetValue(gid, out rid) && rid == del) { haunterRole.Remove(gid); Log("The '" + roleName + "' role was deleted in '" + GName(gid) + "': only admins there can scare you now."); }
        }
        else if (t == "INTERACTION_CREATE") OnInteraction(d);
        else if (t == "MESSAGE_CREATE" || t == "MESSAGE_UPDATE") OnBus(t, d);
        else if (t == "VOICE_CHANNEL_EFFECT_SEND") OnSoundboard(d);
    }

    static void RoleScan(string gid, object[] roles)
    {
        if (roles == null) return;
        foreach (Dictionary<string, object> r in roles.OfType<Dictionary<string, object>>())
            if (string.Equals(Str(r, "name"), roleName, StringComparison.OrdinalIgnoreCase)) { haunterRole[gid] = Str(r, "id"); return; }
    }

    // ---------------------------------------------------------------- 1.9.78 /haunt-search and /discounts
    // User 2026-12-09: /spook was hard to navigate and slow. /haunt-search answers at once with a hidden card: the
    // matching scares with price (discount, cooldown), a pick list that sends the chosen scare right away, a theme list
    // and buttons (New search = a pop-up box, Discounts, All scares). Plain options, no autocomplete: every HauntBot
    // answers every keystroke of an autocomplete, which is what made /spook slow. /discounts = what is cheaper now.
    internal static readonly string[][] SearchThemes = {
        new[] { "lights", "Lights and power", "light,flicker,flashlight,power,blackout,lamp,dark,red_light,switch,showtime" },
        new[] { "sounds", "Sounds", "sound,knock,bang,breath,steps,footsteps,whisper,laugh,chime,tune,hum,clock,static,noise,scrape,echo,infrasound,quiet,clatter,slam,click,tick,voice,tease_" },
        new[] { "doors", "Doors, cupboards, vents", "door,cupboard,cupboards,vent,shut,lockdown" },
        new[] { "creatures", "Figures and creatures", "figure,ghost,mannequin,stalker,watcher,sk_,kerfur,friend,doll,toy,eyes,roach,asmongold,lurker,presence,interference,shadow,ceiling,visitor,jerky,mimic,sikke" },
        new[] { "hunts", "Hunts and chases", "hunt,chase,runner,lockdown,shut_in,shut_short,caught,storm,fog" },
        new[] { "screens", "Screens, emails, cameras", "screen,computer,email,terminal,cam_,guide,ready,camera" },
        new[] { "objects", "Things that move", "moved,throw,tip,spawn,water,rearrange,atv,trip,tap" },
    };
    internal static bool InTheme(string theme, string id, string label)
    {
        var t = SearchThemes.FirstOrDefault(x => x[0] == theme);
        if (t == null) return true;
        var parts = (label + " " + id.Replace('_', ' ')).ToLowerInvariant().Split(new[] { ' ', ',', '-', '(', ')', ':', '+', '!', '?', '.' }, StringSplitOptions.RemoveEmptyEntries);
        foreach (var k in t[2].Split(','))
            if (k.Contains("_") ? id.StartsWith(k) : parts.Any(p => p.StartsWith(k))) return true;
        return false;
    }
    internal class Hit { public string Id, Name; public int Cost, Base, CdLeft; public int Off { get { return Cost >= 0 && Base > Cost ? (int)Math.Round((Base - Cost) * 100.0 / Base) : 0; } } }
    // cur = prices now, bas = base prices (before big-scare half price, heat, night shift); m/age = status for cooldowns
    internal static List<Hit> SearchHits(string q, string theme, int maxPrice, bool saleOnly, Dictionary<string, int> cur, Dictionary<string, int> bas, Dictionary<string, string> m, long age)
    {
        var scored = new List<KeyValuePair<int, Hit>>();
        foreach (var x in SpookSearchList(cur))
        {
            string id = x[0], name = Label(id);
            int c, b;
            if (!cur.TryGetValue(id, out c)) c = -1;
            if (!bas.TryGetValue(id, out b)) b = c;
            if (maxPrice > 0 && (c < 0 || c > maxPrice)) continue;
            if (saleOnly && !(c >= 0 && b > c)) continue;
            if (!string.IsNullOrEmpty(theme) && !InTheme(theme, id, name)) continue;
            int sc = string.IsNullOrWhiteSpace(q) ? 1 : SearchScore(q, name, id);
            if (sc <= 0) continue;
            string cd; long left = 0;
            if (m != null && m.TryGetValue("cd_" + id, out cd) && long.TryParse(cd, out left)) left -= age;
            scored.Add(new KeyValuePair<int, Hit>(sc, new Hit { Id = id, Name = name, Cost = c, Base = b, CdLeft = (int)Math.Max(0, left) }));
        }
        return scored.OrderByDescending(k => k.Key).ThenBy(k => k.Value.Cost < 0 ? int.MaxValue : k.Value.Cost)
            .ThenBy(k => k.Value.Name, StringComparer.OrdinalIgnoreCase).Select(k => k.Value).ToList();
    }
    internal static string HitPrice(Hit h)
    {
        string s = h.Cost < 0 ? "price varies" : Pts(h.Cost);
        if (h.Off > 0) s += " (was " + h.Base + ", " + h.Off + "% cheaper!)";
        if (h.CdLeft > 0) s += ", cooldown " + Span(h.CdLeft);
        return s;
    }
    static string Cut(string s, int n) { return s == null ? "" : s.Length <= n ? s : s.Substring(0, n - 3) + "..."; }
    static Dictionary<string, object> Row(params object[] c) { return new Dictionary<string, object> { { "type", 1 }, { "components", c } }; }
    // pick list (sends the scare: fxs:<player>), theme list, buttons. tg = player name or "".
    // 1.9.88 (user 2026-12-10: "no way to sort the spooks by price as before"): a price list like the desktop Pick a scare
    // panel's price buttons (and /spook1../spook10): All prices (n), 1 point (n), 2 points (n) ..., Teases / other (n),
    // Random scare. Same names and order as the window (TierName). Tier key = the scare's price now (-1 = price unknown).
    internal const int TierAll = int.MinValue, TierRandom = int.MaxValue;
    internal static string PriceTierName(int k) { return k == TierAll ? "All prices" : k == TierRandom ? "Random scare" : k < 0 ? "Teases / other" : k + (k == 1 ? " point" : " points"); }
    internal static List<KeyValuePair<int, int>> PriceTiers(List<Hit> all)
    {
        return all.Where(h => h.Id != "random").GroupBy(h => h.Cost < 0 ? -1 : h.Cost).OrderBy(g => g.Key)
            .Select(g => new KeyValuePair<int, int>(g.Key, g.Count())).ToList();
    }
    static object PriceSelect(List<Hit> all, string tg, int tier)
    {
        var t = PriceTiers(all);
        var keys = new List<KeyValuePair<int, int>> { new KeyValuePair<int, int>(TierAll, t.Sum(x => x.Value)) };
        keys.AddRange(t);
        keys.Add(new KeyValuePair<int, int>(TierRandom, 1));
        var opts = keys.Take(25).Select(k => (object)new Dictionary<string, object> { { "label", PriceTierName(k.Key) + (k.Key == TierRandom ? "" : "  (" + k.Value + ")") },
            { "value", k.Key == TierAll ? "all" : k.Key == TierRandom ? "random" : k.Key.ToString() }, { "default", tier != TierAll && k.Key == tier } }).ToArray();
        return Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Hm("prc", tg) }, { "placeholder", "Browse by price" }, { "options", opts } });
    }
    static List<Hit> AllHits()
    {
        long age;
        var m = ReadStatus(out age);
        return SearchHits(null, null, 0, false, Prices(), BoardBasePrices(null), age <= PriceFreshSeconds ? m : null, age);
    }
    static List<object> SearchComps(List<Hit> pick, string tg, bool discounts, int tier = TierAll)
    {
        var comps = new List<object>();
        if (pick.Count > 0)
            comps.Add(Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Cut("fxs:" + tg, 100) }, { "placeholder", "Pick a scare to send it now" },
                { "options", pick.Take(25).Select(h => (object)new Dictionary<string, object> { { "label", Cut(DName(h.Id, h.Name), 100) }, { "value", h.Id }, { "description", Cut(HitPrice(h), 100) } }).ToArray() } }));
        comps.Add(PriceSelect(AllHits(), tg, tier));   // 1.9.88 price list, above the themes
        var themes = new List<object> { new Dictionary<string, object> { { "label", "All scares" }, { "value", "all" } } };
        themes.AddRange(SearchThemes.Select(t => (object)new Dictionary<string, object> { { "label", t[1] }, { "value", t[0] } }));
        themes.Add(new Dictionary<string, object> { { "label", "Discounted now" }, { "value", "sale" } });
        comps.Add(Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Cut("hst:" + tg, 100) }, { "placeholder", "Browse by theme" }, { "options", themes.ToArray() } }));
        comps.Add(Row(Btn(1, "New search", "hsn:" + tg), Btn(2, discounts ? "All scares" : "Discounts", (discounts ? "hsa:" : "hsd:") + tg), Btn(2, "\U0001F3E0 Home", Hm("home", tg))));   // 1.9.81 menu
        return comps;
    }
    internal static Dictionary<string, object> SearchCard(string q, string theme, int maxPrice, bool saleOnly, string target, string uid = null)
    {
        return SearchCardAt(q, theme, maxPrice, saleOnly, target, uid, TierAll);
    }
    // 1.9.88 tier: TierAll, TierRandom, -1 (teases / other) or a price; the scares of that price only (sorted by name)
    internal static Dictionary<string, object> SearchCardAt(string q, string theme, int maxPrice, bool saleOnly, string target, string uid, int tier)
    {
        long age;
        var m = ReadStatus(out age);
        bool live = age <= PriceFreshSeconds;
        var hits = SearchHits(q, theme, maxPrice, saleOnly, Prices(), BoardBasePrices(null), live ? m : null, age);
        if (tier == TierRandom) hits = hits.Where(h => h.Id == "random").ToList();
        else if (tier != TierAll) hits = hits.Where(h => h.Id != "random" && (h.Cost < 0 ? -1 : h.Cost) == tier).ToList();
        var what = new List<string>();
        if (tier != TierAll) what.Add(PriceTierName(tier).ToLowerInvariant());
        if (!string.IsNullOrWhiteSpace(q)) what.Add("\"" + q.Trim() + "\"");
        var th = SearchThemes.FirstOrDefault(x => x[0] == theme);
        if (th != null) what.Add(th[1].ToLowerInvariant());
        if (maxPrice > 0) what.Add("up to " + Pts(maxPrice));
        if (saleOnly) what.Add("discounted now");
        var sb = new StringBuilder();
        sb.Append("\U0001F50E **" + hits.Count + " scare" + (hits.Count == 1 ? "" : "s") + "** " + (what.Count > 0 ? "for " + string.Join(", ", what) : "(all)") + (PlayerName != "" ? ", " + PlayerName + "'s prices" : "") + ".");
        if (!live) sb.Append("\nThe game is not running, so these are the normal prices.");
        if (hits.Count == 0) sb.Append("\nNothing found. Try one word (light, door, steps), a theme below, or New search.");
        int shown = 0;
        foreach (var h in hits)
        {
            string l = "\n• " + (IsNew(h.Id) ? NewMarkMd : "") + "**" + h.Name + "**: " + HitPrice(h);
            if (shown == 25 || sb.Length + l.Length > 1750) break;
            sb.Append(l); shown++;
        }
        if (shown < hits.Count) sb.Append("\n...and " + (hits.Count - shown) + " more. Add a word, a theme or a max price.");
        string so = MenuSendText(uid);   // 1.9.81 send options from /haunt-menu
        if (shown > 0) sb.Append(so != "" ? "\nPick one below to send it. " + so : "\nPick one below to send it now. Delay or skip: Send options in /haunt.");
        return new Dictionary<string, object> { { "content", sb.ToString() }, { "components", SearchComps(hits.Take(shown).ToList(), target ?? "", false, tier).ToArray() } };
    }
    internal static Dictionary<string, object> DiscountCard(string target, string uid)
    {
        long age;
        var m = ReadStatus(out age);
        var sb = new StringBuilder("\U0001F3F7 **Discounts right now**" + (PlayerName != "" ? " in " + PlayerName + "'s game" : "") + ":");
        if (age > 15)
        {
            sb.Append("\nThe player's game is not running, so nothing is discounted right now. Discounts show while they play.");
            return new Dictionary<string, object> { { "content", sb.ToString() }, { "components", SearchComps(new List<Hit>(), target ?? "", true).ToArray() } };
        }
        bool me = uid != null && IsMe(uid);   // the player: no heat, mission or tease hints (as in /haunt-status)
        long now = Unix(DateTime.UtcNow);
        string v; int n;
        if (m.TryGetValue("price_rule", out v))
        {
            var f = v.Split(' ');
            if (f.Length >= 2 && f[1] != "0" && int.TryParse(f[0], out n)) sb.Append("\n• Big scares: every scare above " + Pts(n) + " costs " + f[1] + "% less (rounded up). Not the pool-only ones.");
        }
        if (!me)
        {
            if (m.TryGetValue("heat_price", out v) && v != "100" && int.TryParse(v, out n))
                sb.Append(n < 100 ? "\n• The player is calm: every scare costs " + n + "% of its price (" + (100 - n) + "% off)." : "\n• The player is very scared: every scare costs " + n + "% of its price (more, not less).");
            if (m.TryGetValue("nightshift", out v))
            {
                var f = v.Split('|'); long till;
                if (f.Length == 2 && long.TryParse(f[0], out till) && till > now) sb.Append("\n• Night shift: every scare costs " + f[1].Trim() + " less, " + Span((int)(till - now)) + " left.");
            }
            if (m.TryGetValue("mission", out v))
            {
                var f = v.Split(new[] { '|' }, 5); long till;
                string mfree = m.ContainsKey("mission_free") ? m["mission_free"] : "0";
                if (f.Length == 5 && long.TryParse(f[1], out till) && till > now && mfree != "0")
                    sb.Append("\n• Mission: scare them while they " + f[4] + " and your scare is free (up to " + mfree + " points), plus +" + f[2] + ". " + Span((int)(till - now)) + " left.");
            }
            if (uid != null && FreeText(m, "u" + uid).Contains("is free")) sb.Append("\n• Your first scare today is free (up to " + (GameSettingOr("daily_free_max", "4")) + " points).");
            string tt = TeaseText(m, age);
            if (tt != "") sb.Append("\n• Tease payoffs cheaper now:" + tt.Replace(" Armed:", ""));
        }
        var hits = SearchHits(null, null, 0, true, Prices(), BoardBasePrices(null), m, age)
            .OrderByDescending(h => h.Base - h.Cost).ThenBy(h => h.Cost).ThenBy(h => h.Name, StringComparer.OrdinalIgnoreCase).ToList();
        if (hits.Count == 0) sb.Append("\nNo scare is cheaper than its normal price right now.");
        else
        {
            sb.Append("\n**" + hits.Count + " scare" + (hits.Count == 1 ? " is" : "s are") + " cheaper now** (biggest saving first):");
            int shown = 0;
            foreach (var h in hits)
            {
                string l = "\n• " + (IsNew(h.Id) ? NewMarkMd : "") + "**" + h.Name + "**: " + HitPrice(h);
                if (shown == 25 || sb.Length + l.Length > 1800) break;
                sb.Append(l); shown++;
            }
            if (shown < hits.Count) sb.Append("\n...and " + (hits.Count - shown) + " more (/haunt-search discounted:True with a word).");
            hits = hits.Take(shown).ToList();
        }
        return new Dictionary<string, object> { { "content", sb.ToString() }, { "components", SearchComps(hits, target ?? "", true).ToArray() } };
    }
    static string GameSettingOr(string k, string def) { string v = null; try { v = GameSetting(k); } catch { } return string.IsNullOrEmpty(v) ? def : v; }
    static Dictionary<string, object> SearchModal(string tg)
    {
        Func<string, string, string, int, Dictionary<string, object>> field = (cid, label, ph, max) => new Dictionary<string, object> { { "type", 18 }, { "label", label },
            { "component", new Dictionary<string, object> { { "type", 4 }, { "custom_id", cid }, { "style", 1 }, { "required", false }, { "max_length", max }, { "placeholder", ph } } } };
        return new Dictionary<string, object> { { "custom_id", Cut("hsm:" + tg, 100) }, { "title", "Search scares" },
            { "components", new object[] { field("q", "Words", "light, door, steps, ghost...", 60), field("max", "Max price (Spook Points)", "empty = any", 2) } } };
    }
    // a modal's answers: custom_id -> value, whether Discord sent Label (component) or action row (components) shapes
    internal static Dictionary<string, string> ModalValues(object node, Dictionary<string, string> into = null)
    {
        into = into ?? new Dictionary<string, string>();
        var d = node as Dictionary<string, object>;
        if (d != null)
        {
            if (d.ContainsKey("custom_id") && d.ContainsKey("value") && d["value"] != null) into[d["custom_id"].ToString()] = d["value"].ToString();
            foreach (var k in new[] { "component", "components" }) if (d.ContainsKey(k)) ModalValues(d[k], into);
        }
        var a = node as System.Collections.IEnumerable;
        if (a != null && !(node is string) && d == null) foreach (var x in a) ModalValues(x, into);
        return into;
    }
    // buttons, theme list and pop-up box of the search card. true = handled (or another player's).
    static bool SearchUi(string id, string tok, int type, Dictionary<string, object> data, string uid)
    {
        string cid = Str(data, "custom_id") ?? "";
        var pre = new[] { "hsn:", "hsm:", "hst:", "hsd:", "hsa:" }.FirstOrDefault(x => cid.StartsWith(x));
        if (pre == null || (type != 3 && type != 5)) return false;
        string tg = cid.Substring(4), target = tg == "" ? null : tg;
        if (!ForMe(target)) return true;
        Dictionary<string, object> card;
        if (pre == "hsn:") { TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 9 }, { "data", SearchModal(tg) } })); return true; }
        if (pre == "hsm:")
        {
            var v = ModalValues(data.ContainsKey("components") ? data["components"] : null);
            int mx = 0; string q, ms;
            v.TryGetValue("q", out q);
            if (v.TryGetValue("max", out ms)) int.TryParse(ms.Trim(), out mx);
            card = SearchCard(q, null, mx, false, target, uid);
        }
        else if (pre == "hst:")
        {
            var vals = data.ContainsKey("values") ? data["values"] as object[] : null;
            string th = vals != null && vals.Length > 0 ? vals[0].ToString() : "all";
            card = SearchCard(null, th == "all" || th == "sale" ? null : th, 0, th == "sale", target, uid);
        }
        else if (pre == "hsd:") card = DiscountCard(target, uid);
        else card = SearchCard(null, null, 0, false, target, uid);
        TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", card } }));
        return true;
    }


    // ---------------------------------------------------------------- 1.9.81 /haunt-menu: HauntBot as an app in Discord
    // User 2026-12-09: "make it an actual app in Discord instead of / commands". /haunt-menu opens a hidden home card;
    // every button swaps the same message in place (Discord answer type 7), every screen has a Home button. Custom ids
    // hm:<action>:<player> (player "" = single player); the player's own HauntBot answers (ForMe), as for the search card.
    // Same role, block, cooldown and spoiler rules as the slash commands: sending still goes through the normal path.
    // Admins can post a public "Open the Haunt menu" button (the persistent panel): it opens a hidden home card for
    // whoever presses it. Pots, votes and rituals answer with their own message, as their slash commands do.
    static readonly Dictionary<string, int[]> menuSend = new Dictionary<string, int[]>();   // uid -> { delay s, skip 0/1 } for picks
    internal static int[] MenuSend(string uid) { lock (menuSend) { int[] v; return uid != null && menuSend.TryGetValue(uid, out v) ? v : new[] { 0, 0 }; } }
    internal static void MenuSendSet(string uid, int delay, int skip) { lock (menuSend) { if (delay <= 0 && skip == 0) menuSend.Remove(uid); else menuSend[uid] = new[] { delay, skip }; } }
    internal static string MenuSendText(string uid)
    {
        var o = MenuSend(uid);
        if (o[0] <= 0 && o[1] == 0) return "";
        return "Your picks: " + (o[0] > 0 ? "happen after " + Span(o[0]) : "happen right away") + (o[1] == 1 ? ", skip cooldowns (+1 pt per minute left)" : "") + ". Change it in Send options.";
    }
    // ids start with "pot:hm:" on purpose: HauntBot 1.9.80 and older send every "pot:" button to their pot code, which
    // stays silent unless the 4th part is their own player name. So older copies don't answer "Unknown scare." to menu presses.
    internal const string HmPre = "pot:hm:";
    static string Hm(string act, string tg) { return Cut(HmPre + act + ":" + (tg ?? ""), 100); }
    static Dictionary<string, object> HomeRow(string tg, params object[] more)
    {
        var l = new List<object>(more); l.Add(Btn(2, "\U0001F3E0 Home", Hm("home", tg)));
        return Row(l.ToArray());
    }
    static Dictionary<string, object> Card(string text, params object[] rows) { return new Dictionary<string, object> { { "content", Cut(text, 2000) }, { "components", rows }, { "embeds", new object[0] } }; }

    internal static Dictionary<string, object> MenuHome(string target, string uid, bool admin, string note = null)
    {
        string tg = target ?? "";
        long age;
        var m = ReadStatus(out age);
        var sb = new StringBuilder("\U0001F47B **Haunt menu**" + (PlayerName != "" ? " for **" + (target ?? PlayerName) + "**" : "") + ". Only you see this.");
        if (note != null) sb.Append("\n" + note);
        if (age > 15) sb.Append("\nGame: not running (or the Haunt mod is not loaded). You can still look around.");
        else
        {
            bool me = uid != null && IsMe(uid);
            string mx = m.ContainsKey("budget_max") ? m["budget_max"] : "?";
            sb.Append("\nGame: running, Haunt " + (m.ContainsKey("enabled") && m["enabled"] == "1" ? "ON" : "OFF") + ".");
            if (uid != null) sb.Append(" Your Spook Points: **" + (m.ContainsKey("pool_u" + uid) ? m["pool_u" + uid] : mx) + "/" + mx + "**." + FreeText(m, "u" + uid));
            if (!me)
            {
                int sale = SearchHits(null, null, 0, true, Prices(), BoardBasePrices(null), m, age).Count;
                if (sale > 0) sb.Append("\n\U0001F3F7 " + sale + " scare" + (sale == 1 ? " is" : "s are") + " cheaper right now.");
                string b = BonusText(m, "u" + uid);
                int k = b.IndexOf("\nMission:");
                if (k >= 0) { int e = b.IndexOf('\n', k + 1); sb.Append(e > 0 ? b.Substring(k, e - k) : b.Substring(k)); }
            }
        }
        string st = MenuSendText(uid);
        if (st != "") sb.Append("\n" + st);
        int open; lock (pots) open = pots.Count;
        if (open > 0) sb.Append("\n" + open + " fear pot" + (open == 1 ? "/vote is" : "s/votes are") + " open: Teamwork.");
        var rows = new List<object> {
            Row(Btn(1, "\U0001F50E Pick a scare", Hm("pick", tg)), Btn(2, "\U0001F3F7 Discounts", Hm("disc", tg)), Btn(2, "\U0001F4B0 My points", Hm("stat", tg)), Btn(2, "⏱ Send options", Hm("send", tg)), Btn(2, "✉ Email", Hm("mail", tg))),
            Row(Btn(2, "\U0001F91D Teamwork", Hm("team", tg)), Btn(2, "\U0001F4D6 How to", Hm("help", tg)), Btn(2, "\U0001F64B This is me", Hm("iam", tg)), Btn(2, "\U0001F6AB Blocks", Hm("blk", tg))) };
        if (Multi)
        {
            var pl = AvailablePlayers().Take(24).ToList();
            pl.Add("everyone");
            rows.Add(Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Hm("who", "") }, { "placeholder", "Haunting: " + (target ?? "pick a player") },
                { "options", pl.Select(n => (object)new Dictionary<string, object> { { "label", Cut(n, 100) }, { "value", Cut(n, 100) }, { "default", target != null && n.Equals(target, StringComparison.OrdinalIgnoreCase) } }).ToArray() } }));
        }
        if (admin) rows.Add(Row(Btn(2, "\U0001F4CC Post menu button here", Hm("post", tg)), Btn(4, "PANIC", Hm("panic", tg))));
        return Card(sb.ToString(), rows.ToArray());
    }

    static Dictionary<string, object> MenuStatus(string target, string uid, string note = null)
    {
        string tg = target ?? "";
        return Card((note != null ? note + "\n" : "") + "\U0001F4B0 **Your points and cooldowns**\n" + StatusText("u" + uid),
            HomeRow(tg, Btn(2, "↻ Refresh", Hm("stat", tg)), Btn(2, "Cancel my waiting scares", Hm("cncl", tg))));
    }

    internal static readonly int[] MenuDelays = { 0, 30, 60, 120, 300, 600 };
    internal static Dictionary<string, object> MenuSendCard(string target, string uid)
    {
        string tg = target ?? "";
        var o = MenuSend(uid);
        var ds = MenuDelays.Where(s => s <= maxDelay).ToList();
        if (o[0] > 0 && !ds.Contains(o[0])) ds.Add(o[0]);
        var sel = new Dictionary<string, object> { { "type", 3 }, { "custom_id", Hm("dly", tg) }, { "placeholder", "When should your picks happen?" },
            { "options", ds.Select(s => (object)new Dictionary<string, object> { { "label", s == 0 ? "Right away" : "After " + Span(s) }, { "value", s.ToString() }, { "default", s == o[0] } }).ToArray() } };
        return Card("⏱ **Send options** for the scares you pick in this menu and in /haunt-search lists (until HauntBot restarts).\n" +
            "• Delay: " + (o[0] > 0 ? Span(o[0]) : "none") + ". Waiting scares: My points > Cancel.\n• Skip cooldown: " + (o[1] == 1 ? "on (+1 point per minute left, max " + SkipMax() + ")" : "off") + ".",
            Row(sel), HomeRow(tg, Btn(1, "\U0001F50E Pick a scare", Hm("pick", tg)), Btn(o[1] == 1 ? 3 : 2, "Skip cooldown: " + (o[1] == 1 ? "ON" : "off"), Hm("skp", tg))));
    }

    // pot: pool-only spooks first, then the dearest others (Discord shows 25); vote: no pool-only ones
    internal static List<string[]> MenuPotList(bool vote)
    {
        var p = Prices();
        int c;
        var all = Scares.Where(s => !NoPot.Contains(s[0]) && (!vote || !Pooled.Contains(s[0])))
            .Select(s => new[] { s[0], s[1], (p.TryGetValue(s[0], out c) ? c : -1).ToString() }).ToList();
        return all.Where(s => Pooled.Contains(s[0])).Concat(all.Where(s => !Pooled.Contains(s[0])).OrderByDescending(s => int.Parse(s[2]))).Take(25).ToList();
    }
    static Dictionary<string, object> MenuTeam(string target, string uid, string note = null)
    {
        string tg = target ?? "";
        long age;
        var st = ReadStatus(out age);
        var sb = new StringBuilder((note != null ? note + "\n" : "") + "\U0001F91D **Teamwork**: friends pay together.");
        List<Pot> open; lock (pots) open = pots.Values.Where(x => !x.Done).ToList();
        bool me = uid != null && IsMe(uid);
        if (open.Count == 0) sb.Append("\nNo pot or vote is open right now.");
        else if (me) sb.Append("\n" + open.Count + " pot(s)/vote(s) open about your game (hidden from you).");
        else foreach (var p in open) sb.Append("\n**" + (p.Vote ? "Fear vote" : "Fear pot") + "**, closes <t:" + Unix(p.Ends) + ":R>:" + PotLines(p, st, false) + "\n  (join on its message, or turn on DM alerts)");
        string ntf; bool on = KvFile(NotifyFile, null, null).TryGetValue(uid ?? "", out ntf);
        sb.Append("\n• Fear pot: pick one scare, friends chip in. Fear vote: 2 or 3 scares, friends back one. Ritual: friends press Join within 30 s for a free big scare.");
        sb.Append("\n• DM alerts when a pot or vote opens: **" + (on ? "on" : "off") + "**.");
        var potOpts = MenuPotList(false).Select(s => (object)new Dictionary<string, object> { { "label", Cut(DName(s[0], s[1]), 100) }, { "value", s[0] }, { "description", Cut((s[2] == "-1" ? "price varies" : Pts(int.Parse(s[2]))) + (Pooled.Contains(s[0]) ? ", pot only" : ""), 100) } }).ToArray();
        var voteOpts = MenuPotList(true).Select(s => (object)new Dictionary<string, object> { { "label", Cut(DName(s[0], s[1]), 100) }, { "value", s[0] }, { "description", s[2] == "-1" ? "price varies" : Pts(int.Parse(s[2])) } }).ToArray();
        return Card(sb.ToString(),
            Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Hm("pot", tg) }, { "placeholder", "Open a fear pot for..." }, { "options", potOpts } }),
            Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Hm("vote", tg) }, { "placeholder", "Open a fear vote: pick 2 or 3 scares" }, { "min_values", 2 }, { "max_values", Math.Min(3, voteOpts.Length) }, { "options", voteOpts } }),
            HomeRow(tg, Btn(1, "\U0001F56F Start a ritual", Hm("rit", tg)), Btn(on ? 3 : 2, "DM alerts: " + (on ? "ON" : "off"), Hm(on ? "ntf0" : "ntf1", tg)), Btn(2, "↻ Refresh", Hm("team", tg))));
    }

    internal static Dictionary<string, object> MenuHelp(int p, string tg)
    {
        var h = HauntHelp.Message(p);
        h["components"] = new object[] {
            Row(new Dictionary<string, object> { { "type", 3 }, { "custom_id", Hm("hlp", tg) }, { "placeholder", "Pick a page" },
                { "options", HauntHelp.Titles.Select((t, i) => (object)new Dictionary<string, object> { { "label", t }, { "value", i.ToString() }, { "default", i == p } }).ToArray() } }),
            HomeRow(tg) };
        return h;
    }

    static Dictionary<string, object> MenuBlocks(string target, string tg, bool may, string note = null)
    {
        var bl = KvFile(BlockFile, null, null);
        var sb = new StringBuilder((note != null ? note + "\n" : "") + "\U0001F6AB **Blocks** for " + Me + "'s game.");
        if (!may) return Card(sb + "\nOnly the player (press This is me first) or an admin of the player's home server can block.", HomeRow(tg));
        sb.Append(bl.Count == 0 ? "\nNobody is blocked." : "\nBlocked: " + string.Join(", ", bl.Select(kv => (kv.Key[0] == 'g' ? "server " : "") + kv.Value.Split('|')[0])));
        return Card(sb.ToString(),
            Row(new Dictionary<string, object> { { "type", 5 }, { "custom_id", Hm("ubk", tg) }, { "placeholder", "Block someone" } }),
            Row(new Dictionary<string, object> { { "type", 5 }, { "custom_id", Hm("uub", tg) }, { "placeholder", "Unblock someone" } }),
            HomeRow(tg, Btn(4, "Block this server", Hm("gbk", tg)), Btn(2, "Unblock this server", Hm("gub", tg))));
    }

    static Dictionary<string, object> MailModal(string tg)
    {
        Func<string, string, string, int, int, bool, Dictionary<string, object>> field = (cid, label, ph, style, max, req) => new Dictionary<string, object> { { "type", 18 }, { "label", label },
            { "component", new Dictionary<string, object> { { "type", 4 }, { "custom_id", cid }, { "style", style }, { "required", req }, { "max_length", max }, { "placeholder", ph } } } };
        return new Dictionary<string, object> { { "custom_id", Hm("mails", tg) }, { "title", "In-game email" },
            { "components", new object[] { field("subject", "Subject", "Subject line", 1, 80, true), field("text", "Text", "The email", 2, 1500, true), field("from", "From (empty = the player's menu setting)", "Who it looks like it's from", 1, 60, false) } } };
    }

    static void DoPanic(string id, string tok, string uname, string gid, Dictionary<string, object> card = null)
    {
        WriteInbox("panic from=discord:" + Safe(uname) + Srv(gid));
        ClearQueue("PANIC");
        const string t = "PANIC sent: everything stopped and the Haunt mod is off. The player turns it back on in their Haunt menu.";
        if (card != null) { card["content"] = Tag(t); TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", card } })); }
        else Reply(id, tok, t, true);
        Log(WhoAt(uname, gid) + " pressed PANIC.");
    }

    // the menu's buttons, lists and pop-up boxes. true = handled (or another player's). false with scare set = send it
    // through the normal path (email pop-up, send options on a pick).
    static bool MenuUi(string id, string tok, int type, Dictionary<string, object> data, Dictionary<string, object> member, string gid, string uid, string uname, bool admin,
                       ref string scare, ref string target, ref string delayText)
    {
        string cid = Str(data, "custom_id") ?? "";
        if (!cid.StartsWith(HmPre) || (type != 3 && type != 5)) return false;
        var parts = cid.Substring(HmPre.Length).Split(new[] { ':' }, 2);
        string act = parts[0], tg = parts.Length > 1 ? parts[1] : "";
        var vals = data.ContainsKey("values") ? data["values"] as object[] : null;
        string val = vals != null && vals.Length > 0 && vals[0] != null ? vals[0].ToString() : null;
        if (act == "who") { if (val == null || !ForMe(val)) return true; LastTarget(uid, val); tg = val; }   // the picked player's HauntBot answers
        string tgt = tg == "" ? null : tg;
        if (!ForMe(tgt)) return true;
        Func<Dictionary<string, object>, bool> show = c => TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", c } }));
        Func<string, bool> mayRole = what => { if (admin || MayRole(member, gid)) return true; Fail(id, tok, "You need the '" + roleName + "' role " + what + ".", tgt); return false; };
        switch (act)
        {
            case "open": TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", WithFlags(MenuHome(tgt, uid, admin), 64) } })); return true;
            case "home": case "who": show(MenuHome(tgt, uid, admin)); return true;
            case "pick": { var c = SearchCard(null, null, 0, false, tgt, uid); c["embeds"] = new object[0]; show(c); return true; }
            case "prc":   // 1.9.88 price list of the search card
            {
                int k = TierAll;
                if (val == "random") k = TierRandom; else if (val != null && val != "all" && !int.TryParse(val, out k)) k = TierAll;
                var c = SearchCardAt(null, null, 0, false, tgt, uid, k); c["embeds"] = new object[0]; show(c); return true;
            }
            case "disc": { var c = DiscountCard(tgt, uid); c["embeds"] = new object[0]; show(c); return true; }
            case "stat": show(MenuStatus(tgt, uid)); return true;
            case "cncl":
            {
                int n = CancelFor(uid);
                if (n > 0) LogSpoiler(uname + " cancelled " + n + " waiting scare" + (n == 1 ? "" : "s") + ".");
                show(MenuStatus(tgt, uid, n == 0 ? "You have no scares waiting." : "Cancelled " + n + " waiting scare" + (n == 1 ? "" : "s") + "."));
                return true;
            }
            case "send": show(MenuSendCard(tgt, uid)); return true;
            case "dly": { int s; int.TryParse(val ?? "0", out s); MenuSendSet(uid, Math.Max(0, Math.Min(maxDelay, s)), MenuSend(uid)[1]); show(MenuSendCard(tgt, uid)); return true; }
            case "skp": { var o = MenuSend(uid); MenuSendSet(uid, o[0], 1 - o[1]); show(MenuSendCard(tgt, uid)); return true; }
            case "help": show(MenuHelp(0, tg)); return true;
            case "hlp": show(MenuHelp(HauntHelp.Page(val), tg)); return true;
            case "team": show(MenuTeam(tgt, uid)); return true;
            case "ntf0": case "ntf1":
                if (!mayRole("for alerts")) return true;
                KvFile(NotifyFile, uid, act == "ntf1" ? "1" : null);
                show(MenuTeam(tgt, uid, act == "ntf1" ? "You'll get a DM when friends open a fear pot or vote. Never about your own game, once you pressed This is me." : "No more pot DMs."));
                return true;
            case "pot": case "vote":
                if (!mayRole("to open a " + act)) return true;
                if (BlockedFail(id, tok, uid, gid, tgt)) return true;
                PotStart(id, tok, uid, uname, act == "pot" ? new[] { val } : (vals ?? new object[0]).Select(x => x.ToString()).ToArray(), act == "vote");
                return true;
            case "rit":
                if (!mayRole("to start a ritual")) return true;
                if (BlockedFail(id, tok, uid, gid, tgt)) return true;
                RitualStart(id, tok, uid, uname);
                return true;
            case "iam":
            {
                string who = tgt ?? (Multi ? null : Me);
                if (who == null || who.Equals("everyone", StringComparison.OrdinalIgnoreCase)) { show(MenuHome(tgt, uid, admin, "Pick your own name in the player list first, then press This is me.")); return true; }
                KvFile(IamFile, uid, who.Equals(Me, StringComparison.OrdinalIgnoreCase) ? who + "|" + PlayerId : who);
                show(MenuHome(tgt, uid, admin, "Got it: you are " + who + ". You'll never get pot alerts about your own game, can't put points in pots for yourself, and won't see who sent the scares that are waiting."));
                return true;
            }
            case "blk": show(MenuBlocks(tgt, tg, MayBlock(uid, gid, member))); return true;
            case "ubk": case "uub": case "gbk": case "gub":
            {
                if (!MayBlock(uid, gid, member)) { show(MenuBlocks(tgt, tg, false)); return true; }
                bool server = act[0] == 'g', block = act == "ubk" || act == "gbk";
                string key = server ? (gid == null ? null : "g" + gid) : (val == null ? null : "u" + val), note;
                if (key == null) note = "Nothing picked.";
                else if (!server && IsMe(val)) note = "That's you.";
                else
                {
                    string nm = server ? GName(gid) : ResolvedName(data, val);
                    if (block) { Block(key, nm); note = "Blocked " + (server ? "this server (" + nm + ")" : nm) + ". Their waiting scares are cancelled."; }
                    else { bool had = KvFile(BlockFile, null, null).ContainsKey(key); Unblock(key); note = had ? "Unblocked " + nm + "." : nm + " was not blocked."; }
                }
                show(MenuBlocks(tgt, tg, true, note));
                return true;
            }
            case "mail":
                if (!mayRole("to send emails")) return true;
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 9 }, { "data", MailModal(tg) } }));
                return true;
            case "mails":
            {
                if (BlockedFail(id, tok, uid, gid, tgt)) return true;
                var v = ModalValues(data.ContainsKey("components") ? data["components"] : null);
                string su, tx, fr;
                v.TryGetValue("subject", out su); v.TryGetValue("text", out tx); v.TryGetValue("from", out fr);
                if (string.IsNullOrWhiteSpace(su) || string.IsNullOrWhiteSpace(tx)) { Fail(id, tok, "An email needs a subject and a text.", tgt); return true; }
                scare = "email " + Hex(su) + " " + Hex(tx) + (string.IsNullOrWhiteSpace(fr) ? "" : " " + fr.Trim());
                target = tgt;
                return false;
            }
            case "post":
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can post the menu button.", tgt); return true; }
                if (!show(MenuHome(tgt, uid, admin, "Posted the menu button in this channel."))) return true;   // answer first: follow-ups need it
                try
                {
                    Http("POST", Api + "/webhooks/" + appId + "/" + tok, Json.Serialize(new Dictionary<string, object> {
                        { "content", "\U0001F47B **Haunt**" + (tgt != null ? " (" + tgt + ")" : "") + ": press the button to open your own menu. Only you see it." },
                        { "components", new object[] { Row(Btn(1, "\U0001F47B Open the Haunt menu", Hm("open", tg))) } }, { "flags", 4096 },
                        { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } }), false);
                }
                catch (Exception e) { Log("Could not post the menu button: " + e.Message); }
                LogSpoiler(uname + " posted the menu button.");
                return true;
            case "panic":
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can use panic.", tgt); return true; }
                show(Card("**PANIC** stops every scare and sound at once and turns the Haunt mod off" + (tgt != null ? " for " + tgt : "") + ". Sure?",
                    HomeRow(tg, Btn(4, "Yes, PANIC", Hm("panicgo", tg)))));
                return true;
            case "panicgo":
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can use panic.", tgt); return true; }
                if (BlockedFail(id, tok, uid, gid, tgt)) return true;
                DoPanic(id, tok, uname, gid, Card("", HomeRow(tg)));
                return true;
        }
        return true;
    }
    static Dictionary<string, object> WithFlags(Dictionary<string, object> c, int f) { c["flags"] = f; return c; }

    static void RegisterCommands(string gid, string gname, List<string> players = null)
    {
        // players: the keeper passes the exact list; anyone else keeps the server's names and adds those here now
        // (so a copy that just started never drops a friend it hasn't heard from yet)
        var have = ServerPlayers(gid);
        if (players == null)
        {
            players = PresentPlayers();
            foreach (var n in have ?? new List<string>()) if (!players.Contains(n, StringComparer.OrdinalIgnoreCase)) players.Add(n);
        }
        regPlayers = players.Take(24).ToList();
        bool multi = PlayerName != "" || have != null || regPlayers.Count > 0;
        Multi = multi;
        var prices = Prices();
        registeredPrices = PriceKey(prices);
        lock (guildNames) guildNames[gid] = gname;
        if (priceThread == null)
        {
            priceThread = new Thread(PriceLoop) { IsBackground = true, Name = "scare prices" }; priceThread.Start();
            new Thread(MissionLoop) { IsBackground = true, Name = "missions" }.Start();
        }
        var spooks = new List<object>();
        foreach (var t in Tiers(prices))
        {
            string cost = t.Key.Substring(5).TrimEnd('a', 'b', 'c', 'd', 'e', 'f');
            string desc = (cost == "-other" ? "Other scares" : cost + " Spook Point" + (cost == "1" ? "" : "s")) + ": " + string.Join(", ", t.Value.Select(x => x[1]));
            if (desc.Length > 100) desc = desc.Substring(0, 97) + "...";
            spooks.Add(new Dictionary<string, object> { { "name", t.Key }, { "description", desc }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "type" }, { "description", "Which scare" }, { "type", 3 }, { "required", true },
                    { "choices", t.Value.Select(x => (object)new Dictionary<string, object> { { "name", Cap(DName(x[0], x[1]), 100) }, { "value", x[0] } }).ToArray() } },
                    multi ? PlayerOption(false, " (empty = the player you picked last time)") : null, DelayOption()) } });
        }
        // 1.9.33 (user: hard to find a scare now that they are split by price): /spook searches every price at once
        spooks.Insert(0, new Dictionary<string, object> { { "name", "spook" }, { "description", "Search every scare, any price: type a word, pick from the list (price shown)" }, { "type", 1 },
            { "options", Options(new Dictionary<string, object> { { "name", "type" }, { "description", "Type part of a name, e.g. light, door, steps" }, { "type", 3 }, { "required", true }, { "autocomplete", true } },
                multi ? PlayerOption(false, " (empty = the player you picked last time)") : null, DelayOption(),
                new Dictionary<string, object> { { "name", "skip" }, { "description", "On cooldown? Skip the wait: +1 point per minute left (max " + SkipMax() + ")" }, { "type", 5 }, { "required", false } }) } });
        spooks.Add(new Dictionary<string, object> { { "name", "spook-random" }, { "description", "A random scare that is on (needs the " + roleName + " role)" }, { "type", 1 },
            { "options", Options(multi ? PlayerOption(false, " (empty = the player you picked last time)") : null, DelayOption()) } });
        // 1.9.29 teases: one command each for tease / payoff / both, the themes as choices (static: no prices in them)
        foreach (var tc in new[] { new[] { "spook-tease", "tease_", "A harmless sound from the base's machines; sometimes a real scare follows" },
                                   new[] { "spook-payoff", "payoff_", "The real scare of a theme; cheaper right after its tease (see /haunt-status)" },
                                   new[] { "spook-bundle", "spook_", "A tease now, its real scare 20-90 s later, one purchase" } })
            spooks.Add(new Dictionary<string, object> { { "name", tc[0] }, { "description", tc[2] }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "type" }, { "description", "Which theme" }, { "type", 3 }, { "required", true },
                    { "choices", Teases.Where(x => x[0].StartsWith(tc[1])).Select(x => (object)new Dictionary<string, object> { { "name", x[1].Length > 100 ? x[1].Substring(0, 100) : x[1] }, { "value", x[0] } }).ToArray() } },
                    multi ? PlayerOption(false, " (empty = the player you picked last time)") : null, DelayOption()) } });
        var cmds = spooks.Concat(new object[] {
            new Dictionary<string, object> { { "name", "voice" }, { "description", "Your voice clip plays in the player's game from a random spot (needs the " + roleName + " role)" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "clip" }, { "description", "Audio file (mp3, wav, m4a), first seconds are played" }, { "type", 11 }, { "required", true } }, multi ? PlayerOption(true) : null, DelayOption()) } },
            new Dictionary<string, object> { { "name", "haunt-email" }, { "description", "Send the player an in-game email with your own words (needs the " + roleName + " role)" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "subject" }, { "description", "Subject line" }, { "type", 3 }, { "required", true }, { "max_length", 80 } },
                    new Dictionary<string, object> { { "name", "text" }, { "description", "The email (type \\n for a new line)" }, { "type", 3 }, { "required", true }, { "max_length", 1500 } },
                    multi ? PlayerOption(true) : null, DelayOption(),
                    new Dictionary<string, object> { { "name", "from" }, { "description", "Who it looks like it's from (empty = the player's menu setting)" }, { "type", 3 }, { "required", false },
                        { "choices", EmailFrom.Select((n, i) => (object)new Dictionary<string, object> { { "name", n }, { "value", i.ToString() } }).ToArray() } }) } },
            new Dictionary<string, object> { { "name", "haunt-cancel" }, { "description", "Cancel your scares that are still waiting" }, { "type", 1 } },
            new Dictionary<string, object> { { "name", "haunt-status" }, { "description", "Is the game running, and how many Spook Points are left" }, { "type", 1 }, { "options", Options(multi ? PlayerOption(false) : null) } },
            new Dictionary<string, object> { { "name", "haunt-search" }, { "description", "Find a scare fast by words, theme or max price, then pick it from the list to send it" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "find" }, { "description", "Words to look for, e.g. light, door, steps (empty = all)" }, { "type", 3 }, { "required", false } },
                    new Dictionary<string, object> { { "name", "theme" }, { "description", "Only one kind of scare" }, { "type", 3 }, { "required", false },
                        { "choices", SearchThemes.Select(t => (object)new Dictionary<string, object> { { "name", t[1] }, { "value", t[0] } }).ToArray() } },
                    new Dictionary<string, object> { { "name", "max_price" }, { "description", "Only scares up to this many Spook Points" }, { "type", 4 }, { "required", false }, { "min_value", 0 }, { "max_value", 50 } },
                    new Dictionary<string, object> { { "name", "discounted" }, { "description", "True = only scares that are cheaper right now" }, { "type", 5 }, { "required", false } },
                    multi ? PlayerOption(false, " (empty = the player you picked last time)") : null) } },
            new Dictionary<string, object> { { "name", "haunt-discounts" }, { "description", "What is cheaper right now: big scares, calm player, night shift, missions, teases" }, { "type", 1 },
                { "options", Options(multi ? PlayerOption(false, " (empty = the player you picked last time)") : null) } },
            new Dictionary<string, object> { { "name", "haunt-pot" }, { "description", "Open a fear pot: friends chip in their Spook Points for one bigger scare (needs the " + roleName + " role)" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "type" }, { "description", "Which scare (type to search)" }, { "type", 3 }, { "required", true }, { "autocomplete", true } }, multi ? PlayerOption(true) : null) } },
            new Dictionary<string, object> { { "name", "haunt-vote" }, { "description", "Open a fear vote: friends put Spook Points on one of 2-3 scares (needs the " + roleName + " role)" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "first" }, { "description", "Scare 1 (type to search)" }, { "type", 3 }, { "required", true }, { "autocomplete", true } },
                    new Dictionary<string, object> { { "name", "second" }, { "description", "Scare 2" }, { "type", 3 }, { "required", true }, { "autocomplete", true } },
                    multi ? PlayerOption(true) : null,
                    new Dictionary<string, object> { { "name", "third" }, { "description", "Scare 3 (optional)" }, { "type", 3 }, { "required", false }, { "autocomplete", true } }) } },
            new Dictionary<string, object> { { "name", "haunt-notify" }, { "description", "Get a DM when friends open a fear pot or vote (never about your own game)" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "on" }, { "description", "True = send me DMs, False = stop" }, { "type", 5 }, { "required", true } }) } },
            new Dictionary<string, object> { { "name", "haunt-iam" }, { "description", "Tell HauntBot which player you are, so pots about your own game stay hidden from you" }, { "type", 1 },
                { "options", Options(multi ? PlayerOption(true) : null) } },
            new Dictionary<string, object> { { "name", "haunt-ritual" }, { "description", "Start a ritual: friends press Join within 30 s to unlock one big scare (needs the " + roleName + " role)" }, { "type", 1 }, { "options", Options(multi ? PlayerOption(true) : null) } },
            new Dictionary<string, object> { { "name", "haunt-help" }, { "description", "How haunting works: Spook Points, scares, pots, votes, rituals, PANIC" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "page" }, { "description", "Which page (empty = Start here)" }, { "type", 3 }, { "required", false }, { "choices", HauntHelp.Choices() } }) } },
            new Dictionary<string, object> { { "name", "haunt" }, { "description", "Open the Haunt menu: pick scares, discounts, points, teamwork, how-to, all with buttons" }, { "type", 1 }, { "options", Options(multi ? PlayerOption(false) : null) } },   // 1.9.81
            new Dictionary<string, object> { { "name", "haunt-panel" }, { "description", "Post a button panel for scares in this channel (admins)" }, { "type", 1 }, { "default_member_permissions", "8" }, { "options", Options(multi ? PlayerOption(true) : null) } },
            new Dictionary<string, object> { { "name", "haunt-panic" }, { "description", "Stop everything and turn the Haunt mod off (admins)" }, { "type", 1 }, { "default_member_permissions", "8" }, { "options", Options(multi ? PlayerOption(false) : null) } },
            new Dictionary<string, object> { { "name", "haunt-block" }, { "description", "Player or home-server admin: stop someone (or this whole server) from scaring the player" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "user" }, { "description", "Who may no longer scare you" }, { "type", 6 }, { "required", false } },
                    new Dictionary<string, object> { { "name", "server" }, { "description", "True = block everyone in this server" }, { "type", 5 }, { "required", false } }) } },
            new Dictionary<string, object> { { "name", "haunt-unblock" }, { "description", "Player or home-server admin: let someone (or this server) scare the player again" }, { "type", 1 },
                { "options", Options(new Dictionary<string, object> { { "name", "user" }, { "description", "Who may scare you again" }, { "type", 6 }, { "required", false } },
                    new Dictionary<string, object> { { "name", "server" }, { "description", "True = unblock this server" }, { "type", 5 }, { "required", false } }) } },
        }).ToArray();
        Http("PUT", Api + "/applications/" + appId + "/guilds/" + gid + "/commands", Json.Serialize(cmds), true);
        Log("Server '" + gname + "': commands /spook (search) /spook1-/spook" + Tiers(prices).Select(t => t.Key.Substring(5)).Where(k => k.All(char.IsDigit)).Select(int.Parse).DefaultIfEmpty(0).Max() + " /spook-random /spook-tease /spook-payoff /spook-bundle /voice /haunt-email /haunt-cancel /haunt-status /haunt /haunt-search /haunt-discounts /haunt-ritual /haunt-pot /haunt-vote /haunt-notify /haunt-iam /haunt-panel /haunt-panic /haunt-help /haunt-block /haunt-unblock ready" + (multi ? " for players " + (regPlayers.Count > 0 ? string.Join(", ", regPlayers) + " and " : "") + "everyone" : "") + ". " +
            (haunterRole.ContainsKey(gid) ? "'" + roleName + "' role found." : "No role named '" + roleName + "' yet: create it and give it to the friends who may scare you (admins of a home server always can; or set the server to Open in Servers and blocks)."));
    }

    static Dictionary<string, object> DelayOption()
    {
        return new Dictionary<string, object> { { "name", "delay" }, { "description", "Wait before it happens: 30s, 2m or 1m30s, up to " + Math.Max(1, maxDelay / 60) + " min. Empty = right now" },
            { "type", 3 }, { "required", false } };
    }

    static string FocusedName(Dictionary<string, object> data)
    {
        var opts = data != null && data.ContainsKey("options") ? data["options"] as object[] : null;
        if (opts == null) return null;
        foreach (Dictionary<string, object> o in opts.OfType<Dictionary<string, object>>())
            if (o.ContainsKey("focused") && o["focused"] is bool && (bool)o["focused"]) return Str(o, "name");
        return null;
    }

    static string Focused(Dictionary<string, object> data)
    {
        var opts = data != null && data.ContainsKey("options") ? data["options"] as object[] : null;
        if (opts == null) return null;
        foreach (Dictionary<string, object> o in opts.OfType<Dictionary<string, object>>())
            if (o.ContainsKey("focused") && o["focused"] is bool && (bool)o["focused"]) return Str(o, "value");
        return null;
    }

    // 1.9.65: skip_rule=<seconds per point> <max points> from the game; HauntBot's own setting copy as fallback
    internal static string SkipMax() { string v = null; try { v = GameSetting("skip_max"); } catch { } return string.IsNullOrEmpty(v) ? "5" : v; }
    internal static string SkipFooter(Dictionary<string, string> m)
    {
        string r, mx = SkipMax();
        if (m != null && m.TryGetValue("skip_rule", out r) && r.Split(' ').Length > 1) mx = r.Split(' ')[1];
        return "Skip: +1 point per minute left (max " + mx + "). Clear all: 10 points.";
    }
    static string Opt(Dictionary<string, object> data, string name)
    {
        var opts = data != null && data.ContainsKey("options") ? data["options"] as object[] : null;
        if (opts == null) return null;
        foreach (Dictionary<string, object> o in opts.OfType<Dictionary<string, object>>())
            if (Str(o, "name") == name) return Str(o, "value");
        return null;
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
        if (type == 4)   // autocomplete for /scare type: up to 25 matches of what the friend typed, cheapest first
        {
            string cmd = Str(data, "name");
            string q = (Focused(data) ?? Opt(data, "type") ?? "").Trim();
            if (FocusedName(data) == "player")
            {
                // 1.9.33: only players whose HauntBot is there right now. Every copy answers; Discord keeps the first.
                var pl = AvailablePlayers().Where(n => q == "" || n.IndexOf(q, StringComparison.OrdinalIgnoreCase) >= 0 || SearchScore(q, n, "") > 0).Take(24)
                    .Select(n => (object)new Dictionary<string, object> { { "name", n }, { "value", n } }).ToList();
                pl.Add(new Dictionary<string, object> { { "name", "everyone" }, { "value", "everyone" } });
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 8 }, { "data", new Dictionary<string, object> { { "choices", pl.ToArray() } } } }));
                return;
            }
            bool potCmd = cmd == "haunt-pot" || cmd == "haunt-vote";
            var all = cmd == "spook" ? SpookSearchList(Prices()) : PricedScares(Prices());
            if (potCmd) all = all.Where(x => !NoPot.Contains(x[0]) && (cmd == "haunt-pot" || !Pooled.Contains(x[0]))).ToList();
            else all = all.Where(x => !Pooled.Contains(x[0])).ToList();
            // 1.9.33: fuzzy, every word on its own ("flash off", "ghsot"); best match first, then cheapest
            var hits = q == "" ? all.ToList() : all
                .Select((x, i) => new { x, i, n = SearchScore(q, x[1], x[0]) })
                .Where(h => h.n > 0).OrderByDescending(h => h.n).ThenBy(h => h.i).Select(h => h.x).ToList();
            if (q == "" && potCmd)
            {
                // pots and votes: the 25 dearest (Discord shows at most 25). Typing searches all of them.
                hits.RemoveAll(x => x[0] == "random");
                hits = hits.Skip(Math.Max(0, hits.Count - 25)).ToList();
            }
            var choices = hits.Take(25).Select(x => (object)new Dictionary<string, object> { { "name", Cap(DName(x[0], x[1]), 100) }, { "value", x[0] } }).ToArray();
            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 8 }, { "data", new Dictionary<string, object> { { "choices", choices } } } }));
            return;
        }
        // how-to pages (HauntHelp): no role needed. Every HauntBot copy tries to answer; Discord keeps the first.
        if (type == 2 && Str(data, "name") == "haunt-help")
        {
            var hm = HauntHelp.Message(HauntHelp.Page(Opt(data, "page")));
            hm["flags"] = 64;
            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", hm } }));
            return;
        }
        if (type == 3 && (Str(data, "custom_id") ?? "").StartsWith("help:"))
        {
            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", HauntHelp.Message(HauntHelp.Page(Str(data, "custom_id").Substring(5))) } }));
            return;
        }
        if (type == 3 && (Str(data, "custom_id") ?? "").StartsWith("pot:") && !(Str(data, "custom_id") ?? "").StartsWith(HmPre)) { PotButton(id, tok, Str(data, "custom_id"), d, gid); return; }
        var member = d.ContainsKey("member") ? d["member"] as Dictionary<string, object> : null;
        if (member == null) { Reply(id, tok, "Use HauntBot in the server, not in direct messages.", true); return; }
        var user = member["user"] as Dictionary<string, object>;
        string uid = Str(user, "id");
        string uname = Str(user, "global_name") ?? Str(user, "username") ?? "friend";
        bool admin = IsAdmin(member) && IsHome(gid);   // 1.9.68: admin powers (no cooldown, panel, PANIC) only in a home server
        if (SearchUi(id, tok, type, data, uid)) return;   // 1.9.78 search card: theme list, buttons, pop-up box
        string scare = null, delayText = null, target = null;
        if (MenuUi(id, tok, type, data, member, gid, uid, uname, admin, ref scare, ref target, ref delayText)) return;   // 1.9.81 /haunt-menu

        if (type == 2)
        {
            string name = Str(data, "name");
            // 1.9.83 user: the menu must be the top command. Discord lists an app's commands A-Z (no way to set the order),
            // so the menu is /haunt (first: nothing else starts with a-g) and /discounts became /haunt-discounts.
            // The old names still work (a server keeps them until a HauntBot registers the new list).
            if (name == "haunt") name = "haunt-menu";
            else if (name == "haunt-discounts") name = "discounts";
            target = Opt(data, "player");
            if ((IsSpook(name) || name == "haunt-search" || name == "discounts" || name == "haunt-menu") && Multi)   // 1.9.78 search/discounts remember the player too
            {
                // every copy sees every command, so each one keeps the same "last player" per friend
                if (target != null) LastTarget(uid, target);
                else
                {
                    target = LastTarget(uid, null);
                    if (target == null) { TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", "Pick a player with player: this first time. After that I remember who you picked." } } } })); return; }
                }
            }
            if (name == "haunt-block" || name == "haunt-unblock") { OnBlockCommand(id, tok, name, data, uid, uname, gid, member); return; }
            if (name == "haunt-notify")
            {
                if (!admin && !MayRole(member, gid)) { TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", "You need the '" + roleName + "' role." } } } })); return; }
                bool on = string.Equals(Opt(data, "on"), "true", StringComparison.OrdinalIgnoreCase);
                KvFile(NotifyFile, uid, on ? "1" : null);
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content",
                    on ? "You'll get a DM when friends open a fear pot or vote. Never about your own game, once you used /haunt-iam. /haunt-notify on:False stops it." : "No more pot DMs." } } } }));
                return;
            }
            if (name == "haunt-iam")
            {
                string who = target ?? (Multi ? null : Me);
                if (who == null || who.Equals("everyone", StringComparison.OrdinalIgnoreCase)) { TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", "Pick your own name in player:." } } } })); return; }
                KvFile(IamFile, uid, who.Equals(Me, StringComparison.OrdinalIgnoreCase) ? who + "|" + PlayerId : who);
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content",
                    "Got it: you are " + who + ". You'll never get pot alerts about your own game, can't put points in pots for yourself, and /haunt-status won't tell you who sent the scares that are waiting." } } } }));
                return;
            }
            // 1.9.33: a player who is not online (old name, HauntBot closed): one copy says so instead of nobody answering
            if (Multi && BusReady && name != "haunt-cancel" && target != null && !ForMe(target) && FindOnline(target) == null)
            {
                var on = AvailablePlayers();
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content",
                    "**" + target + "** is not online right now (their HauntBot is not running, or they changed their name). " +
                    (on.Count > 0 ? "Online now: " + string.Join(", ", on) + ". Pick one with player:." : "Nobody is online right now.") } } } }));
                return;
            }
            if (name != "haunt-panel" && name != "haunt-cancel" && !ForMe(target)) return;   // another player's command
            if (name == "haunt-menu") { TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", WithFlags(MenuHome(target, uid, admin), 64) } })); return; }   // 1.9.81: viewing needs no role
            if (name == "haunt-search" || name == "discounts")   // 1.9.78: no role needed to look; sending from the list checks it
            {
                int mx = 0; int.TryParse(Opt(data, "max_price") ?? "", out mx);
                var card = name == "discounts" ? DiscountCard(target, uid) : SearchCard(Opt(data, "find"), Opt(data, "theme"), mx, string.Equals(Opt(data, "discounted"), "true", StringComparison.OrdinalIgnoreCase), target);
                card["flags"] = 64;
                TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", card } }));
                return;
            }
            // 1.9.67: blocked friend or server (also blocks their PANIC and panel); status and cancel still work
            if (name != "haunt-status" && name != "haunt-cancel" && name != "haunt-help" && BlockedFail(id, tok, uid, gid, target)) return;
            if (IsSpook(name))
            {
                scare = name == "spook-random" ? "random" : Opt(data, "type");
                delayText = Opt(data, "delay");
                if (scare != null && Pooled.Contains(scare)) { Fail(id, tok, "That one needs friends to chip in: use /haunt-pot.", target); return; }
                if (name == "spook" && scare != null && !Known(scare)) { Fail(id, tok, "No scare called '" + scare + "'. Type a word in /spook type: and pick one from the list that pops up.", target); return; }
                if (name == "spook" && scare != null && string.Equals(Opt(data, "skip"), "true", StringComparison.OrdinalIgnoreCase)) scare += " skip=1";   // 1.9.65
            }
            else if (name == "haunt-email")
            {
                // the game's own email (scare "email"); the words travel hex-encoded so spaces can't break the inbox line
                scare = "email " + Hex(Opt(data, "subject")) + " " + Hex(Opt(data, "text")) + (Opt(data, "from") != null ? " " + Opt(data, "from") : "");
                delayText = Opt(data, "delay");
            }
            else if (name == "haunt-cancel")
            {
                int n = CancelFor(uid);
                if (n == 0 && PlayerName != "") TryCallback(id, tok, "{\"type\":4,\"data\":{\"flags\":64,\"content\":\"You have no scares waiting.\"}}");   // only one copy says so
                else Reply(id, tok, n == 0 ? "You have no scares waiting." : "Cancelled " + n + " waiting scare" + (n == 1 ? "" : "s") + ".", true);
                if (n > 0) LogSpoiler(uname + " cancelled " + n + " waiting scare" + (n == 1 ? "" : "s") + ".");
                return;
            }
            else if (name == "haunt-status") { Reply(id, tok, StatusText("u" + uid), true); return; }
            else if (name == "haunt-pot" || name == "haunt-vote")
            {
                if (!admin && !MayRole(member, gid)) { Fail(id, tok, "You need the '" + roleName + "' role.", target); return; }
                PotStart(id, tok, uid, uname, name == "haunt-pot" ? new[] { Opt(data, "type") } : new[] { Opt(data, "first"), Opt(data, "second"), Opt(data, "third") }, name == "haunt-vote");
                return;
            }
            else if (name == "haunt-ritual")
            {
                if (!admin && !MayRole(member, gid)) { Fail(id, tok, "You need the '" + roleName + "' role to start a ritual.", target); return; }
                RitualStart(id, tok, uid, uname);
                return;
            }
            else if (name == "voice") { OnVoiceClip(id, tok, gid, uid, uname, admin, member, data); return; }
            else if (name == "haunt-panel")
            {
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can post the panel.", "everyone"); return; }
                PostPanel(id, tok, target);
                LogSpoiler(uname + " posted the scare panel.");
                return;
            }
            else if (name == "haunt-panic")
            {
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can use panic.", target ?? "everyone"); return; }
                DoPanic(id, tok, uname, gid);
                return;
            }
        }
        else if (type == 3)
        {
            string cid = Str(data, "custom_id") ?? "";
            if (cid.StartsWith("ritual:")) { RitualJoin(id, tok, cid, member, gid, uid, uname, admin); return; }
            if (cid.StartsWith("fxs:"))   // 1.9.78 pick list of /haunt-search and /discounts: fxs:<player>, the scare is the picked value
            {
                var vals = data.ContainsKey("values") ? data["values"] as object[] : null;
                scare = vals != null && vals.Length > 0 && vals[0] != null ? vals[0].ToString() : null;
                target = cid.Length > 4 ? cid.Substring(4) : null;
                if (!ForMe(target)) return;
                if (BlockedFail(id, tok, uid, gid, target)) return;
                if (scare != null && Pooled.Contains(scare)) { Fail(id, tok, "That one needs friends to chip in: use /haunt-pot.", target); return; }
                var so = MenuSend(uid);   // 1.9.81 send options from /haunt-menu
                if (scare != null && so[0] > 0) delayText = so[0] + "s";
                if (scare != null && so[1] == 1 && Known(scare)) scare += " skip=1";
            }
            else if (cid.StartsWith("fx:"))
            {
                string[] parts = cid.Substring(3).Split(new[] { ':' }, 2);   // fx:<scare> or fx:<scare>:<player>
                scare = parts[0];
                target = parts.Length > 1 ? parts[1] : null;
                if (!ForMe(target)) return;
                if (BlockedFail(id, tok, uid, gid, target)) return;
            }
        }
        // 1.9.81: a command, button or pop-up this version doesn't know (made by a newer HauntBot on the same bot) gets no
        // answer, so the newer copy's answer is the one the friend sees. Before, older copies said "Unknown scare."
        if (scare == null) return;
        if (!Known(scare.Split(' ')[0])) { Fail(id, tok, "Unknown scare.", target); return; }
        if (!admin && !MayRole(member, gid)) { Fail(id, tok, "You need the '" + roleName + "' role to scare the player.", target); return; }
        NoteHaunter(uid, uname, gid);
        string why;
        int delay = CheckDelay(delayText, uid, out why);
        if (why != null) { Fail(id, tok, why, target); return; }

        DateTime last;
        lock (lastUse)
        {
            if (!admin && lastUse.TryGetValue(uid, out last) && (DateTime.UtcNow - last).TotalSeconds < cooldown)
            {
                Fail(id, tok, "Easy, wait " + Math.Ceiling(cooldown - (DateTime.UtcNow - last).TotalSeconds) + " s before your next scare.", target);
                return;
            }
            lastUse[uid] = DateTime.UtcNow;
        }
        if (delay > 0)
        {
            Enqueue(new Waiting { Uid = uid, Name = uname, Scare = scare, Tok = tok, Gid = gid, Due = DateTime.UtcNow.AddSeconds(delay) });
            Reply(id, tok, "Waiting: it happens in " + Span(delay) + ". Spook Points are checked when it happens. /haunt-cancel cancels it.", true);
            LogSpoiler(WhoAt(uname, gid) + " -> " + scare.Split(' ')[0] + " in " + Span(delay) + ".");
            LogWho(WhoAt(uname, gid) + " sent a scare that waits " + Span(delay) + ".");
            return;
        }
        long age;
        ReadStatus(out age);
        if (age > 15) { Reply(id, tok, "The player's game is not running (or the Haunt mod is not loaded) right now.", true); return; }

        bool acked = TryCallback(id, tok, "{\"type\":5,\"data\":{\"flags\":64}}");
        // Only "everyone" is meant for several copies. For one player, a lost first answer means a second HauntBot for
        // the same player (e.g. started twice) already took it; firing too would run the scare twice.
        if (!acked && !(target != null && target.Equals("everyone", StringComparison.OrdinalIgnoreCase)))
        {
            Log(HideNames ? "Another HauntBot for this player already took a friend's request; this copy skips it. Is HauntBot running twice?" : "Another HauntBot for this player already took " + uname + "'s scare; this copy skips it. Is HauntBot running twice?");
            return;
        }
        FireScare(scare, uname, tok, false, !acked, uid, gid);
    }

    // Sends one scare to the game and tells the friend what happened (followup = a new message, after a delay).
    static void FireScare(string scare, string uname, string tok, bool waited, bool followup, string uid, string gid)
    {
        long age;
        ReadStatus(out age);
        string text;
        if (age > 15) text = "The player's game is not running (or the Haunt mod is not loaded) right now.";
        else
        {
            int rid = Interlocked.Increment(ref requestId);
            WriteInbox("fx " + scare + " from=discord:" + Safe(uname) + "#" + uid + Srv(gid) + " id=" + rid);
            string answer = null;
            for (int i = 0; i < 16 && answer == null; i++) { Thread.Sleep(250); answer = FindResult(rid); }
            text = answer ?? "Sent, but the game did not answer yet (loading or a long pause?).";
            if (text.StartsWith("Waiting:")) WatchHeld(rid, tok, null, scare.Split(' ')[0], uname);
        }
        // 1.9.54: a started noise meter (93/95) gets its control buttons (tap 1, UNLEASH 2, end 0)
        object[] comps = null;
        string first = scare.Split(' ')[0];
        string me = PlayerName != "" ? ":" + PlayerName : "";   // buttons go to this player's HauntBot only
        if ((first == "noise" || first == "noise_short") && text.Contains("never strikes by itself"))
            comps = new object[] { new Dictionary<string, object> { { "type", 1 }, { "components", new object[] {
                new Dictionary<string, object> { { "type", 2 }, { "style", 2 }, { "label", "Tap (1)" }, { "custom_id", "fx:noise_tap" + me } },
                new Dictionary<string, object> { { "type", 2 }, { "style", 4 }, { "label", "UNLEASH (2)" }, { "custom_id", "fx:noise_unleash" + me } },
                new Dictionary<string, object> { { "type", 2 }, { "style", 2 }, { "label", "End (0)" }, { "custom_id", "fx:noise_end" + me } } } } } };
        Answer(tok, (waited ? "Your waiting scare: " : "") + text, followup, comps);
        PhScared(first, uid, uname, text);   // 1.9.85 phone alerts (cooldown over, cooldowns reset)
        LogSpoiler(WhoAt(uname, gid) + " -> " + scare.Split(' ')[0] + ": " + text);
        LogWho(WhoAt(uname, gid) + Outcome(text));
    }

    // 1.9.66: the window's spoiler-free line: did it happen, wait, or not
    static string Outcome(string text)
    {
        if (text.StartsWith("Done")) return " scared you.";
        if (text.StartsWith("Waiting")) return " sent a scare; it waits until you're back.";
        return " tried to scare you (not sent).";
    }

    // 1.9.67 /haunt-block user: [server:True], /haunt-unblock user: [server:True]. Each player's HauntBot keeps its own list, so
    // only the copy of the player who typed it (/haunt-iam) acts; the others answer "not allowed" a moment later, and
    // Discord keeps the first answer.
    static void OnBlockCommand(string id, string tok, string name, Dictionary<string, object> data, string uid, string uname, string gid, Dictionary<string, object> member)
    {
        if (!MayBlock(uid, gid, member))
        {
            new Thread(() => { Thread.Sleep(1500); TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content",
                "Only the player can block someone for their own game (type /haunt-iam once first)" + BlockAdminsText() + "." } } } })); }) { IsBackground = true }.Start();
            return;
        }
        string who = Opt(data, "user");
        bool server = string.Equals(Opt(data, "server"), "true", StringComparison.OrdinalIgnoreCase);
        string key = server ? (gid == null ? null : "g" + gid) : (who == null ? null : "u" + who);
        string text;
        if (key == null) text = "Pick a user: (or server:True to " + (name == "haunt-block" ? "block" : "unblock") + " this whole server).";
        else if (!server && IsMe(who)) text = "That's you.";
        else
        {
            string nm = server ? GName(gid) : ResolvedName(data, who);
            if (name == "haunt-block") { Block(key, nm); text = "Blocked " + (server ? "this server (" + nm + ")" : nm) + " for " + Me + "'s game. Their waiting scares are cancelled. /haunt-unblock undoes it."; }
            else { bool had = KvFile(BlockFile, null, null).ContainsKey(key); Unblock(key); text = had ? "Unblocked " + nm + " for " + Me + "'s game." : nm + " was not blocked."; }
        }
        TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", new Dictionary<string, object> { { "flags", 64 }, { "content", Tag(text) } } } }));
    }
    static bool MayBlock(string uid, string gid, Dictionary<string, object> member) { return IsMe(uid) || (IsAdmin(member) && IsHome(gid)); }
    static string BlockAdminsText() { return ", or an admin of the player's home server"; }
    static string ResolvedName(Dictionary<string, object> data, string uid)
    {
        try
        {
            var r = data["resolved"] as Dictionary<string, object>;
            var m = r.ContainsKey("members") ? (r["members"] as Dictionary<string, object>)[uid] as Dictionary<string, object> : null;
            var u = (r["users"] as Dictionary<string, object>)[uid] as Dictionary<string, object>;
            return Str(m, "nick") ?? Str(u, "global_name") ?? Str(u, "username") ?? "friend";
        }
        catch { return "friend"; }
    }

    static void Answer(string tok, string text, bool followup, object[] comps = null)
    {
        try
        {
            var body = new Dictionary<string, object> { { "content", Tag(text) } };
            if (comps != null) body["components"] = comps;
            if (followup) { body["flags"] = 64; Http("POST", Api + "/webhooks/" + appId + "/" + tok, Json.Serialize(body), false); }
            else Http("PATCH", Api + "/webhooks/" + appId + "/" + tok + "/messages/@original", Json.Serialize(body), false);
        }
        catch (Exception e) { Log("Could not answer the friend on Discord: " + e.Message); }
    }

    // ---------------------------------------------------------------- delayed scares
    // A friend may add delay:30s to /scare or /voice. HauntBot keeps the scare and sends it to the game when the time
    // is up; the game then checks the Spook Points and cooldowns as usual. PANIC empties the list.
    internal class Waiting { public string Uid, Name, Scare, Tok, File, Gid; public DateTime Due; }
    static readonly List<Waiting> queue = new List<Waiting>();
    static Thread queueThread;
    public static event Action QueueChanged;

    static string Span(int s) { return s < 60 ? s + " s" : (s / 60) + " min" + (s % 60 == 0 ? "" : " " + (s % 60) + " s"); }

    // Seconds to wait (0 = now); why != null when the friend gets a no.
    static int CheckDelay(string text, string uid, out string why)
    {
        why = null;
        if (string.IsNullOrWhiteSpace(text)) return 0;
        var m = System.Text.RegularExpressions.Regex.Match(text.Trim().ToLowerInvariant().Replace(" ", ""), @"^(?:(\d+)(?:m|min|mins|minutes?))?(?:(\d+)(?:s|sec|secs|seconds?)?)?$");
        if (!m.Success || (!m.Groups[1].Success && !m.Groups[2].Success)) { why = "I don't understand that delay. Write it like 30s, 2m or 1m30s."; return 0; }
        long s = (m.Groups[1].Success ? long.Parse(m.Groups[1].Value) * 60 : 0) + (m.Groups[2].Success ? long.Parse(m.Groups[2].Value) : 0);
        if (s > maxDelay) { why = "That's too long. The longest delay is " + Span(maxDelay) + "."; return 0; }
        if (s > 0) lock (queue) if (queue.Count(w => w.Uid == uid) >= perFriend) { why = "You already have " + perFriend + " scares waiting. /haunt-cancel cancels them."; return 0; }
        return (int)s;
    }

    static void Enqueue(Waiting w)
    {
        lock (queue)
        {
            queue.Add(w);
            if (queueThread == null) { queueThread = new Thread(QueueLoop) { IsBackground = true, Name = "delayed scares" }; queueThread.Start(); }
        }
        QueueEvent();
    }

    static void QueueEvent() { var h = QueueChanged; if (h != null) try { h(); } catch { } }

    static void QueueLoop()
    {
        while (true)
        {
            Thread.Sleep(250);
            List<Waiting> due;
            lock (queue)
            {
                due = queue.Where(w => w.Due <= DateTime.UtcNow).OrderBy(w => w.Due).ToList();
                foreach (var w in due) queue.Remove(w);
            }
            if (due.Count == 0) continue;
            QueueEvent();
            foreach (var w in due)
            {
                var item = w;
                ThreadPool.QueueUserWorkItem(_ =>
                {
                    try { if (item.File != null) FireVoice(item.File, item.Name, item.Tok, true, true, item.Uid, item.Gid); else FireScare(item.Scare, item.Name, item.Tok, true, true, item.Uid, item.Gid); }
                    catch (Exception e) { Log("A waiting scare failed: " + e.Message); }
                });
            }
        }
    }

    static int CancelFor(string uid)
    {
        int n;
        lock (queue) n = queue.RemoveAll(w => w.Uid == uid);
        if (n > 0) QueueEvent();
        return n;
    }

    static void ClearQueue(string why)
    {
        List<Waiting> gone;
        lock (queue) { gone = queue.ToList(); queue.Clear(); }
        if (gone.Count == 0) return;
        QueueEvent();
        LogSpoiler(why + ": " + gone.Count + " waiting scare" + (gone.Count == 1 ? "" : "s") + " cancelled.");
        foreach (var w in gone) { var t = w.Tok; ThreadPool.QueueUserWorkItem(_ => Answer(t, "Your waiting scare was cancelled (" + why + ").", true)); }
    }

    // For the window: one line per waiting scare, or only the count while Surprise is on.
    public static string QueueText()
    {
        lock (queue)
        {
            if (queue.Count == 0) return "No scares waiting.";
            if (HideNames) return queue.Count + " scare" + (queue.Count == 1 ? "" : "s") + " waiting (Surprise on: details hidden).";
            return string.Join("\r\n", queue.OrderBy(w => w.Due).Select(w =>
                WhoAt(w.Name, w.Gid) + ": " + (w.File != null ? "voice clip" : w.Scare.Split(' ')[0]) + " in " + Span(Math.Max(0, (int)Math.Ceiling((w.Due - DateTime.UtcNow).TotalSeconds)))));
        }
    }

    static void PostPanel(string id, string tok, string target)
    {
        var rows = new List<object>();
        var priced = PricedScares(Prices());
        for (int i = 0; i < priced.Count; i += 5)   // Discord: at most 5 buttons per row, 5 rows per message
        {
            var buttons = priced.Skip(i).Take(5).Select(s => (object)new Dictionary<string, object> {
                { "type", 2 }, { "style", s[0] == "hunt" ? 4 : s[0] == "random" ? 1 : 2 }, { "label", Cap(DName(s[0], s[1]), 80) }, { "custom_id", "fx:" + s[0] + (target != null ? ":" + target : "") } }).ToArray();
            rows.Add(new Dictionary<string, object> { { "type", 1 }, { "components", buttons } });
        }
        var more = rows.Skip(5).ToList();
        rows = rows.Take(5).ToList();
        var data = new Dictionary<string, object> {
            { "content", "**Haunt panel" + (target != null ? ": " + target : "") + ".** Press a button to scare " + (target == null ? "the player" : target.Equals("everyone", StringComparison.OrdinalIgnoreCase) ? "everyone at once" : target) + ". You need the '" + roleName + "' role. Every scare costs Spook Points that refills over time; when it runs out, the game says no. Only you see the answer." },
            { "components", rows.ToArray() }, { "flags", 4096 } };
        if (!TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", data } }))) return;   // another player's copy posted it
        for (int i = 0; i < more.Count; i += 5)   // the rest as follow-up messages of the same panel
            Http("POST", Api + "/webhooks/" + appId + "/" + tok, Json.Serialize(new Dictionary<string, object> { { "content", "More scares:" }, { "components", more.Skip(i).Take(5).ToArray() }, { "flags", 4096 } }), false);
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
            ok = MayRole(m, gid);
            if (!ok && IsHome(gid))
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
        if (Refusal(uid, gid) != null || !MemberMayScare(gid, uid)) return false;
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
        string who = "discord:" + Safe(UserName(gid, uid)) + "#" + uid;
        double[] at;
        string text = RequestScare("soundboard", who, out at, gid);
        LogSpoiler(who + " (" + GName(gid) + ") soundboard " + sid + " -> " + text);
        if (at != null) { string un = UserName(gid, uid); NoteHaunter(uid, un, gid); LogWho(un + " (" + GName(gid) + ") played a sound in your game."); }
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
        if (!admin && !MayRole(member, gid)) { Reply(id, tok, "You need the '" + roleName + "' role to scare the player.", true); return; }
        { string no = Refusal(uid, gid); if (no != null) { Reply(id, tok, no, true); return; } }
        NoteHaunter(uid, uname, gid);
        long age;
        ReadStatus(out age);
        if (age > 15) { Reply(id, tok, "The player's game is not running (or the Haunt mod is not loaded) right now.", true); return; }
        string why;
        int delay = CheckDelay(Opt(data, "delay"), uid, out why);
        if (why != null) { Reply(id, tok, why, true); return; }
        Dictionary<string, object> att = null;
        try
        {
            string aid = Opt(data, "clip");
            att = ((data["resolved"] as Dictionary<string, object>)["attachments"] as Dictionary<string, object>)[aid] as Dictionary<string, object>;
        }
        catch { }
        if (att == null) { Reply(id, tok, "Attach an audio file.", true); return; }
        string ctype = Str(att, "content_type") ?? "";
        long size = 0; long.TryParse(Str(att, "size"), out size);
        if (!ctype.StartsWith("audio/")) { Reply(id, tok, "That is not an audio file (mp3, wav or m4a work best).", true); return; }
        if (size > maxClipMb * 1024L * 1024L) { Reply(id, tok, "That clip is too big (max " + maxClipMb + " MB).", true); return; }
        bool acked = TryCallback(id, tok, "{\"type\":5,\"data\":{\"flags\":64}}");
        string file = Download(Str(att, "url"), "voice_" + Str(att, "id"), maxClipMb);
        if (file == null) { Answer(tok, "Could not download the clip.", !acked); LogSpoiler(uname + " -> voice clip: could not download it."); return; }
        if (delay > 0)
        {
            Enqueue(new Waiting { Uid = uid, Name = uname, Scare = "voice", File = file, Tok = tok, Gid = gid, Due = DateTime.UtcNow.AddSeconds(delay) });
            Answer(tok, "Waiting: your clip plays in " + Span(delay) + ". Spook Points are checked when it plays. /haunt-cancel cancels it.", !acked);
            LogSpoiler(WhoAt(uname, gid) + " -> voice clip in " + Span(delay) + ".");
            LogWho(WhoAt(uname, gid) + " sent a scare that waits " + Span(delay) + ".");
            return;
        }
        FireVoice(file, uname, tok, false, !acked, uid, gid);
    }

    static void FireVoice(string file, string uname, string tok, bool waited, bool followup, string uid, string gid)
    {
        long age;
        ReadStatus(out age);
        string text;
        double[] at = null;
        if (age > 15) text = "The player's game is not running (or the Haunt mod is not loaded) right now.";
        else text = RequestScare("voice", "discord:" + Safe(uname) + "#" + uid, out at, gid);
        if (at != null)
        {
            long a2; var st = ReadStatus(out a2);
            int secs = 10; if (st.ContainsKey("voice_seconds")) int.TryParse(st["voice_seconds"], out secs);
            Player.Play(file, at, 1, secs, null);
        }
        Answer(tok, (waited ? "Your waiting clip: " : "") + text, followup);
        LogSpoiler(WhoAt(uname, gid) + " -> voice clip: " + text);
        LogWho(WhoAt(uname, gid) + Outcome(text));
    }

    // Asks the game mod (budget, cooldowns, switches); returns the reply text, and the spot when it said yes.
    static string RequestScare(string scare, string who, out double[] at, string gid = null)
    {
        at = null;
        int rid = Interlocked.Increment(ref requestId);
        WriteInbox("fx " + scare + " from=" + who + Srv(gid) + " id=" + rid);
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
    // Last player each friend picked in /scare or /spook (Discord user id -> name), kept in hauntbot_targets.txt.
    static readonly string TargetsFile = Path.Combine(Dir, "hauntbot_targets.txt");
    static Dictionary<string, string> targets;
    static string LastTarget(string uid, string set)
    {
        lock (fileLock)
        {
            if (targets == null)
            {
                targets = new Dictionary<string, string>();
                try { foreach (var l in File.ReadAllLines(TargetsFile)) { int k = l.IndexOf('='); if (k > 0) targets[l.Substring(0, k)] = l.Substring(k + 1); } } catch { }
            }
            if (set == null) { string t; return targets.TryGetValue(uid, out t) ? t : null; }
            targets[uid] = set;
            try { File.WriteAllLines(TargetsFile, targets.Select(kv => kv.Key + "=" + kv.Value).ToArray()); } catch { }
            return set;
        }
    }
    static string Hex(string text) { return BitConverter.ToString(Encoding.UTF8.GetBytes(text ?? "")).Replace("-", ""); }
    static string Safe(string name)
    {
        var sb = new StringBuilder();
        foreach (char c in name) sb.Append(char.IsLetterOrDigit(c) || c == '_' || c == '-' || c == '.' ? c : '_');
        string s = sb.ToString();
        return s.Length == 0 ? "friend" : s.Length > 32 ? s.Substring(0, 32) : s;
    }

    internal static void WriteInbox(string line)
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
                var lv = LiveLine; if (lv != null) try { lv("bridge", "-> game: " + line, LiveLogForm.BridgeSpoiler(line)); } catch { }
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
                if (k == "result" || k == "place" || k == "rpool" || k == "later") { int sp = v.IndexOf(' '); if (sp > 0) m[k + "_" + v.Substring(0, sp)] = v.Substring(sp + 1); }
                else
                {
                    // 1.9.69: tease.lua writes a tease's base price first, main.lua the discounted one later: keep the first as base_
                    if (k.StartsWith("cost_") && m.ContainsKey(k) && !m.ContainsKey("base_" + k.Substring(5))) m["base_" + k.Substring(5)] = m[k];
                    m[k] = v;
                }
            }
            long t;
            if (m.ContainsKey("time") && long.TryParse(m["time"], out t)) age = DateTimeOffset.UtcNow.ToUnixTimeSeconds() - t;
        }
        catch (IOException) { }
        return m;
    }

    // 1.9.55 (friend 2026-12-06): a scare that waited (player asleep/paused) takes its Spook Points when it plays.
    // The game writes later_<rid>=<ok> <scare> <message> then; the friend gets a second answer with the real points,
    // so a later "Did not happen" does not look like it ate them.
    class Held { public int Rid; public string Tok, BusRid, Scare, Who; public DateTime At; }
    static readonly List<Held> held = new List<Held>();
    static Thread heldThread;
    static void WatchHeld(int rid, string tok, string busRid, string scare, string who)
    {
        lock (held)
        {
            held.Add(new Held { Rid = rid, Tok = tok, BusRid = busRid, Scare = scare, Who = who, At = DateTime.UtcNow });
            if (heldThread == null) { heldThread = new Thread(HeldLoop) { IsBackground = true, Name = "waiting scares" }; heldThread.Start(); }
        }
    }
    static void HeldLoop()
    {
        while (true)
        {
            Thread.Sleep(2000);
            List<Held> now;
            lock (held) { held.RemoveAll(x => (DateTime.UtcNow - x.At).TotalMinutes > 14); now = held.ToList(); }   // Discord tokens last 15 min
            if (now.Count == 0) continue;
            long age;
            var m = ReadStatus(out age);
            foreach (var h in now)
            {
                string r;
                if (!m.TryGetValue("later_" + h.Rid, out r)) continue;
                lock (held) held.Remove(h);
                var p = r.Split(new[] { ' ' }, 3);
                string msg = p.Length > 2 ? p[2] : "", pl, budget = "";
                if (m.TryGetValue("rpool_" + h.Rid, out pl)) { var b = pl.Split(' '); if (b.Length >= 2) budget = " Your Spook Points now " + b[0] + "/" + b[1] + "."; }
                string text = "Your waiting scare (" + Label(h.Scare) + ") " + (p[0] == "1" ? "happened: " : "did not happen: ") + msg + "." + budget;
                try
                {
                    if (h.Tok != null) Answer(h.Tok, text, true);
                    else if (h.BusRid != null && busChannel != null) Http("POST", BusUrl(""), BusText("HB1 res " + h.BusRid + " " + Nm(Me) + "\n" + text), true);
                }
                catch (Exception e) { Log("Could not tell a friend that a waiting scare played: " + e.Message); }
                LogSpoiler(h.Who + " -> " + h.Scare + " (waited): " + text);
            }
        }
    }

    static string FindResult(int rid)
    {
        long age;
        var m = ReadStatus(out age);
        string r;
        if (!m.TryGetValue("result_" + rid, out r)) return null;
        bool ok = r.StartsWith("1 ");
        string msg = r.Length > 2 ? r.Substring(2) : "";
        // the asker's own Spook Points (1.9.5: one per haunter), written next to the result
        string pl, budget = "";
        if (m.TryGetValue("rpool_" + rid, out pl)) { var b = pl.Split(' '); if (b.Length >= 2) budget = " Your Spook Points now " + b[0] + "/" + b[1] + "."; }
        if (r.StartsWith("2 ")) return "Waiting: " + (msg.StartsWith("waiting: ") ? msg.Substring(9) : msg) + "." + budget;   // 1.9.1: asleep/paused, plays later
        return (ok ? "Done: " : "Did not happen: ") + msg + "." + budget;
    }

    // wait: "<scare> <seconds until> <name>" (this bot's delayed scares); the game's held_<n>=<scare> <seconds waited> <name>
    internal static string WaitingText(Dictionary<string, string> m, long age, IEnumerable<string> wait, bool hide)
    {
        var l = new List<string>();
        foreach (var w in wait)
        {
            var p = w.Split(new[] { ' ' }, 3);
            long t; long.TryParse(p.Length > 1 ? p[1] : "0", out t);
            l.Add("- " + Label(p[0]) + ": from " + (p.Length > 2 ? p[2] : "?") + ", in " + Span((int)t) + " (delay)");
        }
        int keep = Num(m, "queue_min", 10) * 60;
        foreach (var kv in m.Where(kv => kv.Key.StartsWith("held_")).OrderBy(kv => { int n; int.TryParse(kv.Key.Substring(5), out n); return n; }))
        {
            var p = kv.Value.Split(new[] { ' ' }, 3);
            long t; long.TryParse(p.Length > 1 ? p[1] : "0", out t);
            t += age;
            l.Add("- " + Label(p[0]) + ": from " + (p.Length > 2 ? p[2] : "?") + ", waiting " + Span((int)t) + " for the player to wake up or unpause (dropped in " + Span((int)Math.Max(0, keep - t)) + ")");
        }
        if (l.Count == 0) return "";
        return hide ? "\n" + l.Count + " scare" + (l.Count == 1 ? " is" : "s are") + " waiting." : "\nWaiting:\n" + string.Join("\n", l);
    }

    // 1.9.12: mission, last mission, the asker's streak, bonus rules
    internal static string BonusText(Dictionary<string, string> m, string poolKey)
    {
        var sb = new StringBuilder();
        long now = Unix(DateTime.UtcNow);
        if (m.ContainsKey("mission"))
        {
            var f = m["mission"].Split(new[] { '|' }, 5);
            long till; long.TryParse(f.Length > 1 ? f[1] : "0", out till);
            string mfree = m.ContainsKey("mission_free") ? m["mission_free"] : "0";   // 1.9.61
            if (f.Length == 5 && till > now) sb.Append("\nMission: scare them while they " + f[4] + ". " + (mfree != "0" ? "Your scare is free (up to " + mfree + " points) and you get +" + f[2] : "You get +" + f[2]) + ". " + Span((int)(till - now)) + " left.");
        }
        if (m.ContainsKey("lurker"))
        {
            var f = m["lurker"].Split('|');
            long till; long.TryParse(f[0], out till);
            if (f.Length == 2 && till > now) sb.Append("\nLurker: running, " + Span((int)(till - now)) + " left, " + f[1] + " appearance(s) left (/spook1 Lurker: show it now / end it now).");
        }
        // 1.9.43 FNAF 64/66: armed until they leave a screen; screen=1 while they use one (friends time it)
        if (m.ContainsKey("armed_fnaf"))
        {
            var f = m["armed_fnaf"].Split(' ');
            int left;
            if (f.Length == 2 && int.TryParse(f[1], out left) && left > 0) sb.Append("\nArmed: " + Label(f[0]) + ", " + Span(left) + " left (it happens when they leave the screen).");
        }
        if (m.ContainsKey("screen") && m["screen"].Trim() == "1") sb.Append("\nThey are using a screen right now.");
        // 1.9.51 FNAF 89/91 night shift: nightshift=<unix till>|<discount>
        if (m.ContainsKey("nightshift"))
        {
            var f = m["nightshift"].Split('|');
            long till; long.TryParse(f[0], out till);
            if (f.Length == 2 && till > now) sb.Append("\nNight shift: every scare costs " + f[1].Trim() + " less, " + Span((int)(till - now)) + " left.");
        }
        // 1.9.54 FNAF 93/95 noise meter: noise=<unix till>|<meter %>|<taps left>|<unleash from %>
        if (m.ContainsKey("noise"))
        {
            var f = m["noise"].Split('|');
            long till; long.TryParse(f[0], out till);
            if (f.Length == 4 && till > now) sb.Append("\nNoise meter: " + f[1].Trim() + " % (unleash from " + f[3].Trim() + " %, HUNT from 75 %), " + Span((int)(till - now)) + " left, " + f[2].Trim() + " tap(s) left (/spook buttons: tap, UNLEASH, end).");
        }
        if (m.ContainsKey("pooled"))
        {
            var f = m["pooled"].Split('|');
            long ready; long.TryParse(f.Length > 2 ? f[2] : "0", out ready);
            if (f.Length == 3 && f[1] == "1") sb.Append("\nPool-only spook running now: " + Label(f[0]) + ".");
            else if (f.Length == 3 && ready > now) sb.Append("\nPool-only spooks (/haunt-pot): the next one is possible in " + Span((int)(ready - now)) + ".");
        }
        if (m.ContainsKey("mission_last"))
        {
            var f = m["mission_last"].Split(new[] { '|' }, 4);
            long t; long.TryParse(f[0], out t);
            if (f.Length == 4 && now - t < 3600) sb.Append("\nLast mission: " + f[3] + (f[2] == "nobody" ? " (nobody did it)" : " (done by " + f[2] + ", +" + f[1] + ")") + ".");
        }
        if (poolKey != null && m.ContainsKey("bonus"))
        {
            var b = m["bonus"].Split(' ');
            if (b.Length >= 6)
            {
                if (b[0] != "0")
                {
                    string st = m.ContainsKey("streak_" + poolKey) ? m["streak_" + poolKey] : null;
                    int days = 0;
                    if (st != null) { var p = st.Split(' '); if (p.Length > 1 && ((m.ContainsKey("today") && p[0] == m["today"]) || p[0] == DateTime.Now.AddDays(-1).ToString("yyyy-MM-dd"))) int.TryParse(p[1], out days); }
                    sb.Append("\nYour streak: " + days + " day" + (days == 1 ? "" : "s") + " in a row (every 3rd day +" + b[1] + ").");
                }
                if (b[2] != "0") sb.Append("\nTeamwork: two friends scaring within " + b[3] + " s get +" + b[4] + " each.");
                if (b[5] != "0") sb.Append("\nIf the player presses PANIC, points paid in the last minute come back.");
            }
        }
        return sb.ToString();
    }

    // 1.9.10 daily free scare, for /haunt-status and the Player board (1.9.23)
    internal static string FreeText(Dictionary<string, string> m, string poolKey)
    {
        if (!m.ContainsKey("daily_free") || m["daily_free"] == "0" || !m.ContainsKey("today")) return "";
        return m.ContainsKey("day_" + poolKey) && m["day_" + poolKey] == m["today"] ? " Your free scare of today is used." : " Your first scare today is free.";
    }

    // 1.9.26 heat meter: friends only (the player never sees it; their own window and /haunt-iam hide it)
    // 1.9.56 (user 2026-12-06): in-game time, where the player is and what they do, so friends who don't watch the
    // stream can pick a fitting spook. From the mod (where.lua); the player can turn it off (F7 > Discord).
    internal static string WhereText(Dictionary<string, string> m)
    {
        if (!m.ContainsKey("doing") || (m.ContainsKey("where_on") && m["where_on"] == "0")) return "";
        Func<string, string> g = k => m.ContainsKey(k) ? m[k] : "";
        string t = g("gtime"), w = g("weather");
        return (t != "" ? "In game: " + t + (w != "" ? " (" + w + ")" : "") + "\n" : "") + "Where: " + g("where") + "\nDoing: " + g("doing");
    }

    // Discord status of the bot: "<player>: Day 12, 23:41 - in the base bedroom - sleeping". Sent only when it changes,
    // at most once a minute (Discord allows 5 a minute); cleared when the game stops or the player turned it off.
    static string presLast = null;
    static DateTime presAt = DateTime.MinValue;
    static void Presence(Dictionary<string, string> m)
    {
        var ws = current;
        if (ws == null || ws.State != WebSocketState.Open) { presLast = null; return; }
        string text = "";
        if (m != null && m.ContainsKey("doing") && !(m.ContainsKey("where_on") && m["where_on"] == "0"))
        {
            Func<string, string> g = k => m.ContainsKey(k) ? m[k] : "";
            text = (PlayerName != "" ? PlayerName + ": " : "") + g("gtime") + " - " + g("where") + " - " + g("doing");
            if (text.Length > 128) text = text.Substring(0, 125) + "...";
        }
        if (text == presLast || (DateTime.UtcNow - presAt).TotalSeconds < 60) return;
        presLast = text; presAt = DateTime.UtcNow;
        var acts = text == "" ? new object[0] : new object[] { new Dictionary<string, object> { { "name", "Custom Status" }, { "type", 4 }, { "state", text } } };
        Send(ws, new Dictionary<string, object> { { "op", 3 }, { "d", new Dictionary<string, object> { { "since", null }, { "activities", acts }, { "status", "online" }, { "afk", false } } } }).Wait(5000);
    }

    internal static string HeatText(Dictionary<string, string> m)
    {
        if (!m.ContainsKey("heat") || (m.ContainsKey("heat_on") && m["heat_on"] == "0")) return "";
        string b = m.ContainsKey("heat_band") ? m["heat_band"] : "?";
        string what = b == "hot" ? "scares hit hardest now (closer, longer, sometimes a second piece)" : b == "uneasy" ? "scares come closer and last longer" : "scares play normally";
        string pr = "";   // 1.9.61: prices follow the heat
        string hp;
        if (m.TryGetValue("heat_price", out hp) && hp != "100") pr = " Prices now " + hp + "% (" + (b == "hot" ? "the player is very scared, scares cost more" : "the player is calm, scares are cheaper") + ").";
        return " Heat " + m["heat"] + "/100 (" + b + "): " + what + ". It cools down while nobody scares." + pr;
    }

    // 1.9.29: tease themes armed now (teased in the last few minutes): their payoff is cheaper. Hidden from the player.
    internal static string TeaseText(Dictionary<string, string> m, long age)
    {
        var parts = new List<string>();
        foreach (var t in TeaseThemes)
        {
            string v, c;
            if (!m.TryGetValue("armed_" + t, out v)) continue;
            var f = v.Split(' ');
            int n; long left;
            if (f.Length < 2 || !int.TryParse(f[0], out n) || !long.TryParse(f[1], out left) || left - age <= 0) continue;
            m.TryGetValue("cost_payoff_" + t, out c);
            parts.Add(t + " (" + n + " tease" + (n == 1 ? "" : "s") + ", /spook-payoff " + (c ?? "?") + " pts for " + Span((int)(left - age)) + ")");
        }
        return parts.Count == 0 ? "" : " Armed: " + string.Join(", ", parts) + ".";
    }

    // 1.9.31 caught / safe: the last HUNT / Lockdown / Chase verdict, friends only
    internal static string CaughtText(Dictionary<string, string> m)
    {
        if (!m.ContainsKey("caught_last") || (m.ContainsKey("caught_on") && m["caught_on"] == "0")) return "";
        var p = m["caught_last"].Split(new[] { ' ' }, 4);
        if (p.Length < 3) return "";
        long t; long.TryParse(p[2], out t);
        long ago = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds - t;
        string when = ago < 120 ? "just now" : ago < 7200 ? (ago / 60) + " min ago" : (ago / 3600) + " h ago";
        string name = p[0] == "hunt" ? "HUNT" : p[0] == "lockdown" ? "Lockdown" : p[0] == "chase" ? "The Chase" : p[0];
        return " Last hunt (" + name + ", " + when + "): " + (p[1] == "caught" ? "CAUGHT" : "SAFE, they got away") + (p.Length > 3 ? " (" + p[3] + ")" : "") + ".";
    }

    internal static string StatusText(string poolKey = null)
    {
        long age;
        var m = ReadStatus(out age);
        if (age > 15) return "The player's game is not running (or the Haunt mod is not loaded) right now.";
        string s = m.ContainsKey("enabled") && m["enabled"] == "1" ? "Haunt is ON." : "Haunt is OFF in the player's menu (scares are refused).";
        if (m.ContainsKey("allow_discord") && m["allow_discord"] == "0") s += " Discord scares are turned off.";
        string where = WhereText(m);   // 1.9.56
        if (where != "") s += "\n" + where + "\n";
        string mx = m.ContainsKey("budget_max") ? m["budget_max"] : "?";
        // one Spook Points per haunter (1.9.5); a friend who never scared yet has a full one
        if (poolKey != null) s += " Your Spook Points " + (m.ContainsKey("pool_" + poolKey) ? m["pool_" + poolKey] : mx) + "/" + mx + ".";
        // 1.9.10: first scare of each real day (the player's PC date) is free
        if (poolKey != null) s += FreeText(m, poolKey);
        if (poolKey == null) s += " Spook Points (random scares, menu) " + (m.ContainsKey("budget") ? m["budget"] : "?") + "/" + mx + ".";
        // 1.9.7: who sent the scares that wait; the player himself (window, /haunt-iam) only gets how many
        var wl = new List<string>();
        lock (queue) foreach (var w in queue) wl.Add(w.Scare.Split(' ')[0] + " " + (long)Math.Max(0, (w.Due - DateTime.UtcNow).TotalSeconds) + " " + WhoAt(w.Name, w.Gid));
        bool hideAll = poolKey == null || IsMe(poolKey.Substring(1));
        s += WaitingText(m, age, wl, hideAll);
        if (!hideAll) s += BonusText(m, poolKey) + HeatText(m) + CaughtText(m) + TeaseText(m, age);
        // cd_<scare>=<seconds left> when the status was written; minus its age = left now. Soonest first.
        var cds = m.Where(kv => kv.Key.StartsWith("cd_")).Select(kv =>
        {
            long left; long.TryParse(kv.Value, out left);
            string key = kv.Key.Substring(3);
            var sc = Scares.FirstOrDefault(x => x[0] == key) ?? Teases.FirstOrDefault(x => x[0] == key);
            return new { name = sc != null ? sc[1] : key, left = left - age };
        }).Where(c => c.left > 0).OrderBy(c => c.left).ToList();
        string bls; long bl;   // 1.9.64: the big-scare gap counts as a cooldown too
        if (m.TryGetValue("big_left", out bls) && long.TryParse(bls, out bl) && bl - age > 0) cds.Insert(0, new { name = "Big scares (6+ points, normal price)", left = bl - age });
        if (cds.Count == 0) return s + "\nNothing is on cooldown.";
        var lines = cds.Select(c => "- " + c.name + ": " + (c.left >= 60 ? (c.left / 60) + " min " + (c.left % 60) + " s" : c.left + " s")).ToList();
        string list = "";
        int shown = 0;
        foreach (var l in lines) { if (s.Length + list.Length + l.Length > 1850) break; list += "\n" + l; shown++; }   // Discord max 2000 chars
        if (shown < lines.Count) list += "\n...and " + (lines.Count - shown) + " more.";
        return s + "\nOn cooldown:" + list + "\n" + SkipFooter(m);
    }
}

// Plays sound files with Windows' own media player (WPF MediaPlayer: mp3, wav, m4a; ogg when Windows has the
// codec), placed in the game world: left/right balance from where the sound is relative to the player's head yaw,
// volume from distance (a bit quieter behind). Updated 10 times a second from haunt_pose.txt, which the Haunt mod
// writes while such a sound plays. Stops at the end of the file, after maxSeconds, or when Haunt is turned off (PANIC).
static class Player
{
    static System.Windows.Threading.Dispatcher ui;
    static readonly object startLock = new object();

    static System.Windows.Threading.Dispatcher Ui()
    {
        lock (startLock)
        {
            if (ui != null) return ui;
            var ready = new ManualResetEvent(false);
            var t = new Thread(() => { ui = System.Windows.Threading.Dispatcher.CurrentDispatcher; ready.Set(); System.Windows.Threading.Dispatcher.Run(); });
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
            var mp = new System.Windows.Media.MediaPlayer();
            var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) };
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
        HauntBot.Log(s);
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

// The HauntBot window: dark and purple, three steps top to bottom (token, connect, game), a log, and PANIC.
// Logo: haunter.png next to the exe if it is there (fan art, see README credits); otherwise two glowing eyes.
// Windows' own Explorer folder picker (IFileOpenDialog with FOS_PICKFOLDERS): address bar, paste a path, Select Folder.
static class FolderPicker
{
    [ComImport, Guid("DC1C5A9C-E88A-4dde-A5A1-60F82A20AEF7")] class FileOpenDialogCo { }
    [ComImport, Guid("42f85136-db7e-439c-85f1-e4075d135fc8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IFileOpenDialog
    {
        [PreserveSig] int Show(IntPtr parent);
        void SetFileTypes(); void SetFileTypeIndex(); void GetFileTypeIndex(); void Advise(); void Unadvise();
        void SetOptions(uint fos); void GetOptions(out uint fos);
        void SetDefaultFolder(IShellItem si); void SetFolder(IShellItem si);
        void GetFolder(); void GetCurrentSelection(); void SetFileName(); void GetFileName();
        void SetTitle([MarshalAs(UnmanagedType.LPWStr)] string title);
        void SetOkButtonLabel(); void SetFileNameLabel();
        void GetResult(out IShellItem si);
    }
    [ComImport, Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellItem
    {
        void BindToHandler(); void GetParent();
        void GetDisplayName(uint sigdn, [MarshalAs(UnmanagedType.LPWStr)] out string name);
    }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHCreateItemFromParsingName(string path, IntPtr bc, [MarshalAs(UnmanagedType.LPStruct)] Guid iid, out IShellItem si);

    // the picked folder's path, or null when cancelled
    public static string Show(IntPtr owner, string title)
    {
        var d = (IFileOpenDialog)new FileOpenDialogCo();
        try
        {
            d.SetOptions(0x20 | 0x40);   // FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM
            d.SetTitle(title);
            try
            {
                string start = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "r2modmanPlus-local");
                IShellItem si;
                if (Directory.Exists(start)) { SHCreateItemFromParsingName(start, IntPtr.Zero, typeof(IShellItem).GUID, out si); d.SetFolder(si); }
            }
            catch { }
            if (d.Show(owner) != 0) return null;
            IShellItem res; string path;
            d.GetResult(out res);
            res.GetDisplayName(0x80058000, out path);   // SIGDN_FILESYSPATH
            return path;
        }
        finally { Marshal.ReleaseComObject(d); }
    }
}

// ---- HAUNT HELP BEGIN (how-to pages, 1.9.35) ----
// How-to pages for haunters (user 2026-12-04): the same text in Discord (/haunt-help, page buttons) and in the window
// ("How to haunt"). Spoiler-free: no scare is described, no heat/stakes. Numbers are read from haunt_settings.txt each
// time a page is shown (economy defaults may change), so nothing here needs editing when a value changes.
static class HauntHelp
{
    public static readonly string[] Titles = { "Start here", "Spook Points", "Sending scares", "Teamwork", "Bonuses", "Player and PANIC", "The HauntBot app" };

    static string V(string k, string def) { string v = null; try { v = HauntBot.GameSetting(k); } catch { } return string.IsNullOrEmpty(v) ? def : v; }
    static bool On(string k) { return V(k, "1") != "0"; }
    static double D(string k, double def)
    {
        double d;
        return double.TryParse(V(k, ""), System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out d) ? d : def;
    }
    static string N(double d) { return d.ToString("0.#", System.Globalization.CultureInfo.InvariantCulture); }
    static string Secs(double s)
    {
        int t = (int)Math.Round(s);
        if (t < 60) return t + " s";
        int m = t / 60, r = t % 60;
        return r == 0 ? m + " min" : m + " min " + r + " s";
    }

    public static int Page(string s) { int p; return int.TryParse(s ?? "", out p) && p >= 0 && p < Titles.Length ? p : 0; }

    public static object[] Choices()
    {
        return Titles.Select((t, i) => (object)new Dictionary<string, object> { { "name", t }, { "value", i.ToString() } }).ToArray();
    }

    // Discord markdown (**bold**); Plain() strips it for the window
    public static string Text(int p)
    {
        string role = HauntBot.Role;
        var sb = new StringBuilder();
        Action<string> a = l => sb.Append(l).Append("\n");
        switch (p)
        {
            case 0:
                a("**Haunt** lets you scare a friend while they play Voices of the Void. You send scares from Discord, and they happen in the player's game a few seconds later.");
                a("");
                a("**What you need**");
                a("\u2022 The **" + role + "** role in this server. A server admin gives it to you. Admins can always scare.");
                a("\u2022 The player's game must be running with the Haunt mod on. /haunt-status tells you.");
                a("");
                a("**Your first scare**");
                a("1. Type /haunt-status: is the game on, and how many Spook Points do you have?");
                a("2. Type /spook, write a word (light, door, steps...) and pick a scare from the list. Its price is shown.");
                a("3. HauntBot answers you (only you): did it happen, and how many points you have left.");
                a("");
                a("**Good to know**");
                a("\u2022 HauntBot's answers are only visible to you, so the player can't read along.");
                a("\u2022 Keep it a surprise: don't tell the player what you sent.");
                a("\u2022 Fewer, well-timed scares are scarier than many. Wait for a quiet moment.");
                a("\u2022 Several players run HauntBot here? Pick who with player: (only players online now). HauntBot remembers your pick.");
                a("\u2022 Pages: Spook Points, Sending scares, Teamwork, Bonuses, Player and PANIC, The HauntBot app.");
                break;
            case 1:
                a("Every scare costs **Spook Points**. You have your own wallet. It is the same for every player you haunt, and it keeps its points when the game restarts.");
                a("");
                a("\u2022 Wallet size: **" + N(D("budget_max", 10)) + " points**.");
                a("\u2022 You get **1 point every " + Secs(D("budget_refill", 600)) + "**, also while nobody plays: **" + N(D("pause_x", 3)) + "x** as fast while the player's game is paused or in the main menu, **" + N(D("closed_x", 4)) + "x** while their game is closed.");
                a("\u2022 Your wallet stops filling when it is full, so spend now and then instead of saving forever.");
                a("\u2022 Bonuses (missions, streak, teamwork) and PANIC refunds can fill your wallet past its size, up to **" + N(D("overflow_max", 20)) + " points**; the normal refill stops at the size.");   // 1.9.65
                a("\u2022 Prices: small scares cost 1-2, medium 3-5, big ones 6 or more. Every list shows the price.");
                if (On("heat_on") && On("price_heat")) a("\u2022 Prices follow the player's heat: calm player **" + N(D("price_calm", 75)) + "%** of the price, very scared player **" + N(D("price_hot", 150)) + "%**. /haunt-status shows the heat.");
                if (D("price_big_off", 50) > 0) a("\u2022 **Big scares are cheaper**: every scare above " + N(D("price_big_from", 4)) + " points costs " + N(D("price_big_off", 50)) + "% less (the price lists already show the lower price).");
                a("\u2022 You only pay when the scare really happened. Refused or missed = no points used.");
                a("\u2022 **Skip the wait**: a scare on cooldown can still be sent for **+1 point per minute left** (max " + N(D("skip_max", 5)) + "): /spook skip:True or the board's Skip wait button.");   // 1.9.65
                a("\u2022 **Clear all cooldowns**: 10 points, alone or with a pot (/haunt-pot).");
                if (On("sleep_refill")) a("\u2022 When the player sleeps through the night in the game, every friend who scared them that session gets half of their missing points back.");
                a("\u2022 Check your points any time: /haunt-status.");
                a("");
                a("Points can also come from bonuses (see Bonuses) and teamwork (see Teamwork).");
                break;
            case 2:
                a("**Ways to scare**");
                a("\u2022 /haunt: the Haunt menu, everything with buttons, only you see it (top of the command list).");
                a("\u2022 /haunt-search: the fast way. Type a word, pick a theme or a max price, then pick the scare from the list to send it.");
                a("\u2022 /haunt-discounts: what is cheaper right now, and why.");
                a("\u2022 /spook: search every scare by name, any price (with delay and skip).");
                a("\u2022 /spook1, /spook2 ...: the scares of one price.");
                a("\u2022 /spook-random: a random scare.");
                a("\u2022 /spook-tease: a harmless little sound in the base. Sometimes a real scare follows on its own.");
                a("\u2022 /spook-payoff: the real scare of a tease theme. Cheaper for a few minutes after its tease (/haunt-status shows when).");
                a("\u2022 /spook-bundle: a tease now and its real scare a bit later, in one purchase.");
                a("\u2022 /voice: upload a short audio clip; it plays inside the game from a random spot.");
                a("\u2022 /haunt-email: send the player an in-game email in your own words.");
                a("\u2022 Discord soundboard: play a soundboard sound in the voice channel and it also plays inside the game.");
                a("");
                a("**Timing**");
                a("\u2022 delay: on any /spook waits before it happens (30s, 2m, 1m30s). /haunt-cancel cancels your waiting scares.");
                if (On("queue_on")) a("\u2022 Player asleep or paused? Your scare waits up to " + N(D("queue_min", 10)) + " min and happens when they are back.");
                a("");
                a("**Limits**");
                a("\u2022 Every scare has its own cooldown, shared by everyone. /haunt-status lists them.");
                a("\u2022 At most **" + N(D("per_minute", 6)) + " scares a minute** from all friends together.");
                if (D("big_gap", 600) > 0) a("\u2022 Big scares (6+ points) need **" + Secs(D("big_gap", 600)) + "** between them.");
                break;
            case 3:
                double disc = D("pot_discount", 0);
                a("**Fear pot** (/haunt-pot)");
                a("Pick one scare. Friends chip in points with the buttons for " + N(D("pot_min", 3)) + " min. When the price is reached, it happens." +
                  (disc > 0 ? " Pots are " + N(disc) + "% cheaper." : "") + " Some of the biggest events can only be bought with a pot. If it doesn't fill, nobody pays.");
                a("");
                a("**Fear vote** (/haunt-vote)");
                a("Pick 2 or 3 scares. Friends put points on their favourite. When time is up, the one with the most points that reached its price happens, paid only by the friends who backed it.");
                a("");
                a("**Ritual** (/haunt-ritual)");
                a("Posts a call in the channel. If " + N(D("ritual_min", 2)) + " or more friends press Join within 30 s, one big scare happens for free. Then the spirits rest for " + N(D("ritual_cd", 30)) + " min.");
                a("");
                a("**Alerts** (/haunt-notify on:True)");
                a("Get a DM when a friend opens a pot or vote, so you can join in. Never about your own game.");
                break;
            case 4:
                bool any = false;
                if (On("daily_free")) { a("\u2022 **Daily free scare**: your first scare each real day costs nothing (scares up to " + N(D("daily_free_max", 4)) + " points)."); any = true; }
                if (On("streak_on")) { a("\u2022 **Streak**: +" + N(D("streak_pts", 3)) + " points on every 3rd day in a row that you haunt."); any = true; }
                if (On("pair_on")) { a("\u2022 **Pair bonus**: you and another friend both land a paid scare within " + Secs(D("pair_s", 30)) + ": +" + N(D("pair_pts", 1)) + " point each."); any = true; }
                if (On("mission_on")) { a("\u2022 **Missions**: now and then HauntBot sets a mission, like \"scare them while they sit at the computer\". The first friend whose scare lands while the player is doing that gets extra points, and that scare is free (up to " + N(D("mission_free", 4)) + " points; a bigger one gets that much off). /haunt-status shows the mission and its time left; with /haunt-notify on you also get a DM."); any = true; }
                if (!any) a("All bonuses are off right now.");
                a("");
                a("/haunt-status shows your bonuses, streak and the current mission.");
                break;
            case 5:
                a("**For the player** (the one being haunted)");
                a("\u2022 Type /haunt-iam once (pick your own name). Then you never get DMs about your own game, can't put points in pots for yourself, and /haunt-status won't tell you who sent the waiting scares.");
                a("\u2022 The HauntBot app on your PC must run while you play.");
                a("");
                a("**PANIC**");
                a("\u2022 /haunt-panic (server admins) or the PANIC button in the app stops every scare and sound at once and turns the Haunt mod off. The player turns it back on in their Haunt menu.");
                if (On("panic_refund")) a("\u2022 Points paid in the last minute come back.");
                a("\u2022 If the player asks you to stop, stop.");
                a("");
                a("**Setting up** (server admins)");
                a("\u2022 Create a role named **" + role + "** and give it to the friends who may scare.");
                a("\u2022 /haunt-panel posts a button panel with scares in a channel.");
                break;
            default:
                a("The HauntBot app is the window on the player's PC that connects their game to Discord.");
                a("");
                a("**Player board** (button on the main window)");
                a("\u2022 Shows every player who runs HauntBot right now: Haunt on or off, Spook Points, cooldowns, waiting scares.");
                a("\u2022 Send scares (search box, price lists, random, teases), with a delay if you like.");
                a("\u2022 Send an in-game email, cancel your waiting scares, PANIC.");
                a("\u2022 The board pays from its own Spook Points, like a Discord friend.");
                a("");
                a("**Discord only**");
                a("\u2022 Fear pots, votes, rituals, voice clips, soundboard sounds, DM alerts (/haunt-notify) and /haunt-iam.");
                a("");
                a("**Main window**");
                a("\u2022 Start/Stop connects to Discord. \"Surprise\" hides which scare a friend sent in the log. PANIC stops everything.");
                break;
        }
        return sb.ToString().TrimEnd();
    }

    public static string Plain(int p) { return Text(p).Replace("**", "").Replace("\n", "\r\n"); }

    // the whole Discord answer: one embed + page buttons (current page highlighted and disabled)
    public static Dictionary<string, object> Message(int p)
    {
        var rows = new List<object>();
        for (int r = 0; r * 5 < Titles.Length; r++)
            rows.Add(new Dictionary<string, object> { { "type", 1 }, { "components", Enumerable.Range(r * 5, Math.Min(5, Titles.Length - r * 5)).Select(i => (object)new Dictionary<string, object> {
                { "type", 2 }, { "style", i == p ? 1 : 2 }, { "label", Titles[i] }, { "custom_id", "help:" + i }, { "disabled", i == p } }).ToArray() } });
        return new Dictionary<string, object> {
            { "content", "" },
            { "embeds", new object[] { new Dictionary<string, object> { { "title", "How to haunt: " + Titles[p] }, { "description", Text(p) }, { "color", 0xA050DC },
                { "footer", new Dictionary<string, object> { { "text", "Page " + (p + 1) + " of " + Titles.Length + ". Numbers are the player's current settings and can change." } } } } } },
            { "components", rows.ToArray() },
            { "allowed_mentions", new Dictionary<string, object> { { "parse", new object[0] } } } };
    }
}
// ---- HAUNT HELP END ----

class HauntForm : Form
{
    static readonly Color Bg = Color.FromArgb(12, 8, 18), Card = Color.FromArgb(24, 16, 34), Line = Color.FromArgb(70, 40, 100);
    static readonly Color CText = Color.FromArgb(225, 215, 235), Dim = Color.FromArgb(150, 135, 170), Purple = Color.FromArgb(160, 80, 220);
    static readonly Color Eye = Color.FromArgb(235, 40, 90), Ecto = Color.FromArgb(110, 220, 170), Cyan = Color.FromArgb(90, 200, 235);
    static readonly Color NewYellow = Color.FromArgb(255, 235, 0);   // NEW tag (user 2026-12-10): yellow *NEW* before new spooks
    static readonly Color Gold = Color.FromArgb(255, 200, 60), SaleBg = Color.FromArgb(48, 26, 72), SaleLine = Color.FromArgb(190, 125, 240);   // 1.9.69 discounted scares (1.9.72 user: box = default box a bit brighter, purple; trim brighter purple; gold text)

    readonly Label title, status, game, tokenMsg, waiting;
    readonly TextBox tokenBox, logBox;
    readonly Button btnStart, btnStop, btnInvite;
    readonly CheckBox chkMute, chkHide, chkUpd, chkGame, chkLive;
    LiveLogForm live;
    bool mainClosing = false;
    void ShowLive(bool on)
    {
        if (on)
        {
            if (live == null || live.IsDisposed)
            {
                live = new LiveLogForm(Icon);
                live.FormClosed += (s, e) => { live = null; if (!mainClosing && chkLive.Checked) chkLive.Checked = false; };
            }
            live.Show(); if (live.WindowState == FormWindowState.Minimized) live.WindowState = FormWindowState.Normal; live.Activate();
        }
        else if (live != null && !live.IsDisposed) live.Close();
    }
    ServersForm servers;
    void ShowServers()
    {
        if (servers == null || servers.IsDisposed) { servers = new ServersForm(Icon, 0); servers.FormClosed += (s, e) => servers = null; }
        servers.Show(this); servers.Activate();
    }
    Label banner;
    string warned;
    NotifyIcon tray;
    bool hideFirst = HauntBot.Tray, quitting = false, autoOn = false;
    protected override void SetVisibleCore(bool value)
    {
        if (hideFirst) { hideFirst = false; value = false; if (!IsHandleCreated) CreateHandle(); }
        base.SetVisibleCore(value);
    }
    internal void ShowMe() { Show(); WindowState = FormWindowState.Normal; Activate(); }
    // tray mode (checked every 5 s). 1.9.86: HauntBot stays connected to Discord while the game is closed. Before, it
    // disconnected, so nobody answered friends' commands and Discord showed "The application did not respond"
    // (2026-12-10, /haunt at 14:44 and 14:46 with the game closed). Connected, it answers "the game is not running".
    void GameWatch()
    {
        bool g = false;
        try { g = HauntBot.GameRunning(); } catch { }
        if (!HauntBot.Running && !HauntBot.UserStopped && HauntBot.HasToken)
        {
            HauntBot.Log("Tray mode: connecting to Discord so friends' commands get an answer, also while the game is closed.");
            HauntBot.Start();
        }
        if (g && !autoOn)
        {
            autoOn = true;
            HauntBot.Log("Voices of the Void started.");
            tray.Text = "HauntBot: game running";
        }
        else if (!g && autoOn)
        {
            autoOn = false;
            HauntBot.Log("Voices of the Void closed: HauntBot stays connected and tells friends the game is not running.");
            Hide();
            tray.Text = "HauntBot: on, game closed";
        }
    }
    readonly Label updText;
    readonly Button btnUpd;
    HauntBot.UpdateInfo upd;
    readonly System.Windows.Forms.Timer flicker, poll;
    readonly Random rnd = new Random();
    bool settingChecks = false;

    static Font F(float size, FontStyle st) { return new Font("Segoe UI", size, st); }

    static Font TitleFont()
    {
        foreach (string n in new[] { "Chiller", "Viner Hand ITC", "Georgia" })
        {
            var f = new Font(n, n == "Georgia" ? 30 : 40, FontStyle.Bold);
            if (f.Name == n) return f;
        }
        return new Font(FontFamily.GenericSerif, 30, FontStyle.Bold);
    }

    Label L(Control parent, string text, int x, int y, int w, int h, Color c, Font f)
    {
        var l = new Label { Text = text, Left = x, Top = y, Width = w, Height = h, ForeColor = c, Font = f, BackColor = Color.Transparent };
        parent.Controls.Add(l);
        return l;
    }

    Button B(Control parent, string text, int x, int y, int w, Color border, EventHandler click)
    {
        var b = new Button { Text = text, Left = x, Top = y, Width = w, Height = 30, FlatStyle = FlatStyle.Flat, ForeColor = CText, BackColor = Card, Font = F(9.5f, FontStyle.Bold), Cursor = Cursors.Hand };
        b.FlatAppearance.BorderColor = border;
        b.FlatAppearance.MouseOverBackColor = Color.FromArgb(45, 25, 65);
        b.FlatAppearance.MouseDownBackColor = Color.FromArgb(70, 30, 90);
        b.Click += click;
        parent.Controls.Add(b);
        return b;
    }

    Panel Step(string head, int y, int h)
    {
        var p = new Panel { Left = 16, Top = y, Width = 548, Height = h, BackColor = Card };
        p.Paint += (s, e) => { using (var pen = new Pen(Line)) e.Graphics.DrawRectangle(pen, 0, 0, p.Width - 1, p.Height - 1); };
        L(p, head, 10, 6, 520, 22, Purple, F(11, FontStyle.Bold));
        Controls.Add(p);
        return p;
    }

    public HauntForm()
    {
        Text = "HauntBot";
        BackColor = Bg; ForeColor = CText;
        FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false;
        ClientSize = new Size(800, 720);
        StartPosition = FormStartPosition.CenterScreen;
        Font = F(9.5f, FontStyle.Regular);

        // logo
        Image logo = null;
        try
        {
            string png = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "haunter.png");
            if (File.Exists(png)) using (var tmp = Image.FromFile(png)) logo = new Bitmap(tmp);
        }
        catch { }
        if (logo == null) logo = Eyes();
        var pic = new PictureBox { Left = 572, Top = 8, Width = 220, Height = 220, SizeMode = PictureBoxSizeMode.Zoom, Image = logo, BackColor = Color.Transparent };
        Controls.Add(pic);
        try { using (var small = new Bitmap(logo, 64, 64)) Icon = Icon.FromHandle(small.GetHicon()); } catch { }

        title = L(this, "HauntBot", 14, 4, 450, 64, Eye, TitleFont());
        // user 2026-12-07: the running version in small text right after the logo title
        var ver = L(this, "v" + HauntBot.Version, 14 + Math.Min(380, TextRenderer.MeasureText(title.Text, title.Font).Width) + 2, 44, 90, 18, Dim, F(8.5f, FontStyle.Regular));
        ver.BringToFront();
        L(this, "Lets your Discord friends haunt your Voices of the Void game.", 18, 68, 540, 20, Dim, F(9.5f, FontStyle.Italic));

        // 1 token
        var p1 = Step("1   Your bot's token  (a password for your bot)", 96, 150);
        L(p1, "Discord Developer Portal > New Application > name it > Create > Bot > Reset Token > Copy.\r\nThen press Paste and Save. It is saved only on this PC. Never give it to anyone.", 10, 30, 530, 36, Dim, F(9, FontStyle.Regular));
        tokenBox = new TextBox { Left = 10, Top = 72, Width = 526, UseSystemPasswordChar = true, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle, Font = F(10, FontStyle.Regular) };
        // The box stays empty: the saved token lives only in haunt_discord.txt. (It used to show "(saved)", which the
        // box wiped when it got focus at start, so the token looked lost and was pasted again every time.)
        p1.Controls.Add(tokenBox);
        B(p1, "Open Developer Portal", 10, 104, 170, Purple, (s, e) => HauntBot.OpenUrl("https://discord.com/developers/applications"));
        B(p1, "Paste", 186, 104, 80, Purple, (s, e) => { try { tokenBox.Text = Clipboard.GetText().Trim(); } catch { } });
        B(p1, "Save token", 272, 104, 110, Ecto, (s, e) => SaveToken());
        tokenMsg = L(p1, "", 388, 100, 155, 46, Dim, F(8.5f, FontStyle.Regular));
        if (HauntBot.HasToken) { tokenMsg.ForeColor = Ecto; tokenMsg.Text = "Saved on this PC, also through updates. Nothing to paste."; }

        // 2 connect
        var p2 = Step("2   Connect to Discord", 254, 150);
        status = L(p2, "Not connected", 10, 32, 526, 22, Dim, F(10.5f, FontStyle.Bold));
        btnStart = B(p2, "Start", 10, 58, 90, Ecto, (s, e) => { HauntBot.UserStopped = false; HauntBot.Start(); });
        btnStop = B(p2, "Stop", 106, 58, 90, Line, (s, e) => { HauntBot.UserStopped = true; HauntBot.Stop(); });
        btnInvite = B(p2, "Add the bot to my server", 202, 58, 200, Purple, (s, e) => { string u = HauntBot.InviteUrl(); if (u != null) HauntBot.OpenUrl(u); });
        L(p2, "Then in Discord: Server Settings > Roles > Create Role named '" + HauntBot.Role + "', give it to your friends.", 10, 94, 530, 20, Dim, F(8.5f, FontStyle.Regular));
        // several players, one bot (optional): see docs/MULTIPLAYER.md
        L(p2, "Your name:", 10, 120, 70, 20, Dim, F(8.5f, FontStyle.Regular));
        var meBox = new TextBox { Left = 80, Top = 117, Width = 110, Text = HauntBot.PlayerName, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle };
        p2.Controls.Add(meBox);
        L(p2, "Only if friends share one bot; else leave empty.", 198, 120, 260, 20, Dim, F(8.5f, FontStyle.Regular));
        B(p2, "Save", 464, 114, 72, Ecto, (s, e) =>
        {
            string oldName = HauntBot.PlayerName;
            HauntBot.PlayerName = meBox.Text.Trim().Replace(",", "").Replace(":", "");
            meBox.Text = HauntBot.PlayerName;
            if (!oldName.Equals(HauntBot.PlayerName, StringComparison.OrdinalIgnoreCase)) try { HauntBot.Renamed(oldName); } catch { }
            try { HauntBot.SaveConfig(); } catch { }
            HauntBot.Log(HauntBot.PlayerName == "" ? "Player name cleared." :
                "Player name '" + HauntBot.PlayerName + "' saved. Friends see it in the player: choice of the /spook commands while your HauntBot runs (a new name replaces the old one).");
            if (HauntBot.Running) { HauntBot.Stop(); HauntBot.Start(); }
        });

        // 3 game
        var p3 = Step("3   Your game", 412, 122);
        game = L(p3, "", 10, 32, 526, 22, Dim, F(10, FontStyle.Regular));
        chkMute = new CheckBox { Text = "Mute Discord on this PC while a friend's soundboard sound plays in the game", Left = 10, Top = 58, Width = 530, ForeColor = CText, BackColor = Color.Transparent };
        chkMute.CheckedChanged += (s, e) => { if (!settingChecks) try { HauntBot.SetGameSetting("mute_discord", chkMute.Checked ? "1" : "0"); HauntBot.Log("Mute Discord during soundboard: " + (chkMute.Checked ? "on" : "off") + "."); } catch (Exception x) { HauntBot.Log("Could not change the setting: " + x.Message); } };
        p3.Controls.Add(chkMute);
        chkHide = new CheckBox { Text = "No spoilers: hide friends' scares from the log below", Left = 10, Top = 84, Width = 420, ForeColor = CText, BackColor = Color.Transparent, Checked = HauntBot.HideNames };
        chkHide.CheckedChanged += (s, e) => { HauntBot.HideNames = chkHide.Checked; try { HauntBot.SaveConfig(); } catch { }
            HauntBot.Log(chkHide.Checked ? "No spoilers on: friends' scares are not shown here (full detail only in hauntbot.log)." : "No spoilers off: friends' scares show here with names and times."); };
        p3.Controls.Add(chkHide);
        var panic = B(p3, "PANIC", 440, 80, 96, Eye, (s, e) => HauntBot.Panic());
        panic.ForeColor = Eye;
        panic.BringToFront();   // the No spoilers row was drawn over it (red box edge only)

        // log
        L(this, "What is happening", 18, 540, 300, 20, Purple, F(10, FontStyle.Bold));
        // 1.9.57: live debug log in its own window (game log, HauntBot log, status changes, bridge), follows No spoilers
        chkLive = new CheckBox { Text = "Live debug log (own window)", Left = 584, Top = 540, Width = 200, Height = 20, ForeColor = CText, BackColor = Color.Transparent, Checked = HauntBot.LiveLog };
        chkLive.CheckedChanged += (s, e) =>
        {
            HauntBot.LiveLog = chkLive.Checked;
            try { HauntBot.SaveConfig(); } catch { }
            ShowLive(chkLive.Checked);
        };
        Controls.Add(chkLive);
        L(this, "Waiting scares", 572, 236, 212, 20, Purple, F(10, FontStyle.Bold));
        waiting = L(this, "", 572, 258, 212, 116, Dim, F(8.5f, FontStyle.Regular));
        B(this, "Servers and blocks", 572, 376, 140, Purple, (s, e) => ShowServers());   // 1.9.67
        B(this, "Phone app", 716, 376, 68, Ecto, (s, e) => PhoneForm.ShowFor(this));   // Haunt Companion link (PhoneGate.cs)
        HauntBot.PhoneBoot();
        chkGame = new CheckBox { Text = "Start with the game", Left = 572, Top = 410, Width = 212, ForeColor = CText, BackColor = Color.Transparent, Checked = HauntBot.StartWithGame };
        chkGame.CheckedChanged += (s, e) =>
        {
            HauntBot.StartWithGame = chkGame.Checked;
            try { HauntBot.SaveConfig(); } catch { }
            HauntBot.ApplyStartup();
            HauntBot.Log(chkGame.Checked ? "Start with the game on: HauntBot starts hidden in the tray when Windows starts (Task Manager > Startup apps > HauntBot) and stays connected to Discord, so friends get an answer also while the game is closed."
                                         : "Start with the game off: the Windows startup entry is removed. Start HauntBot yourself when you play.");
        };
        Controls.Add(chkGame);
        // updates: opt-in; green "Update available" text over the "Update now" button
        chkUpd = new CheckBox { Text = "Check for updates (github.com)", Left = 572, Top = 432, Width = 212, ForeColor = CText, BackColor = Color.Transparent, Checked = HauntBot.CheckUpdates };
        chkUpd.CheckedChanged += (s, e) =>
        {
            HauntBot.CheckUpdates = chkUpd.Checked;
            try { HauntBot.SaveConfig(); } catch { }
            if (chkUpd.Checked) { HauntBot.Log("Update check on: at start and every 6 hours HauntBot asks github.com for the newest version number. Nothing about you is sent."); CheckUpdate(); }
            else { updText.Visible = btnUpd.Visible = banner.Visible = false; HauntBot.Log("Update check off: HauntBot only talks to Discord."); }
        };
        Controls.Add(chkUpd);
        updText = L(this, "", 572, 454, 212, 18, Color.FromArgb(80, 230, 110), F(9.5f, FontStyle.Bold));
        updText.Visible = false;
        btnUpd = B(this, "Update now", 572, 474, 104, Color.FromArgb(80, 230, 110), (s, e) => DoUpdate());
        btnUpd.Visible = false;
        B(this, "Mod folder...", 680, 474, 104, Purple, (s, e) => PickModDir());
        // 1.9.20: out of date = a red bar over the top of the window (click = Update now)
        banner = new Label { Left = 0, Top = 0, Width = 800, Height = 34, BackColor = Color.FromArgb(200, 20, 30), ForeColor = Color.White, Font = F(11, FontStyle.Bold),
                             TextAlign = ContentAlignment.MiddleCenter, Cursor = Cursors.Hand, Visible = false };
        banner.Click += (s, e) => DoUpdate();
        Controls.Add(banner);
        banner.BringToFront();
        B(this, "Player board", 680, 508, 104, Purple, (s, e) => ShowBoard(true));
        B(this, "How to haunt", 452, 24, 112, Ecto, (s, e) => ShowHelp(true)).BringToFront();   // HauntHelp pages, same as /haunt-help
        B(this, "Bug report", 572, 508, 104, Purple, (s, e) =>
        {
            try { string f = BugReport.Write(); HauntBot.Log("Bug report saved on your desktop: " + Path.GetFileName(f) + ". Send that file to the Haunt mod's author."); System.Diagnostics.Process.Start("explorer.exe", "/select,\"" + f + "\""); }
            catch (Exception x) { HauntBot.Log("Could not write the bug report: " + x.Message); }
        });
        logBox =new TextBox { Left = 16, Top = 562, Width = 768, Height = 124, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BackColor = Color.FromArgb(6, 4, 10), ForeColor = Ecto, BorderStyle = BorderStyle.FixedSingle, Font = new Font("Consolas", 9) };
        Controls.Add(logBox);
        L(this, "HauntBot " + "connects only to Discord (and github.com while Check for updates is ticked), only while it runs. Logo: Haunter fan art by u/shadknight20 (reddit.com/user/shadknight20).", 16, 694, 770, 18, Color.FromArgb(110, 95, 130), F(8, FontStyle.Regular));

        HauntBot.LogLine += AddLog;
        System.Threading.Tasks.Task.Run(() => BugReport.Hint());
        HauntBot.StateChanged += st => Ui(() => ShowState(st));
        ShowState(HauntBot.HasToken ? "Starting..." : "Not connected: save your token first (step 1)");

        flicker = new System.Windows.Forms.Timer { Interval = 90 };
        flicker.Tick += (s, e) =>
        {
            double r = rnd.NextDouble();
            title.ForeColor = r < 0.04 ? Color.FromArgb(40, 8, 20) : r < 0.08 ? Color.FromArgb(120, 20, 50) : Eye;
        };
        flicker.Start();
        poll = new System.Windows.Forms.Timer { Interval = 1000 };
        int polls = 0;
        poll.Tick += (s, e) => { RefreshGame(); waiting.Text = HauntBot.QueueText(); if (polls++ % 30 == 0) BugReport.RememberGame(); if (polls % 21600 == 0 && HauntBot.CheckUpdates) CheckUpdate(); };
        poll.Start();
        RefreshGame();
        if (HauntBot.Tray)
        {
            var menu = new ContextMenuStrip();
            menu.Items.Add("Open HauntBot", null, (s, e) => ShowMe());
            menu.Items.Add("Quit HauntBot", null, (s, e) => { quitting = true; Close(); });
            tray = new NotifyIcon { Icon = Icon ?? SystemIcons.Application, Text = "HauntBot: on, game closed", ContextMenuStrip = menu, Visible = true };
            tray.DoubleClick += (s, e) => ShowMe();
            FormClosing += (s, e) => { if (!quitting && e.CloseReason == CloseReason.UserClosing) { e.Cancel = true; Hide(); } };
            int watch = 0;
            poll.Tick += (s, e) => { if (watch++ % 5 == 0) GameWatch(); };
            HauntBot.Log("HauntBot started with Windows: it waits in the tray, connected to Discord, so friends get an answer also while the game is closed.");
        }
        if (HauntBot.StartupNew && HauntBot.StartWithGame)
            HauntBot.Log("'Start with the game' is on: HauntBot was already in Windows startup and keeps that (Task Manager > Startup apps > HauntBot); it waits hidden in the tray, connected to Discord. Untick 'Start with the game' to remove it.");
        FormClosing += (s, e) => { if (e.Cancel) return; mainClosing = true; if (live != null && !live.IsDisposed) live.Close(); HauntBot.LogLine -= AddLog; HauntBot.Stop(); if (tray != null) tray.Visible = false; };
        Shown += (s, e) =>
        {
            HauntBot.Log("HauntBot " + "ready. Files: " + Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV"));
            if (HauntBot.HasToken && !HauntBot.Tray) HauntBot.Start();
            if (HauntBot.LiveLog && !HauntBot.Tray) ShowLive(true);
            if (HauntBot.CheckUpdates) CheckUpdate();
        };
    }

    void CheckUpdate()
    {
        new Thread(() =>
        {
            try
            {
                var u = HauntBot.CheckForUpdate();
                Ui(() =>
                {
                    upd = u;
                    updText.Visible = btnUpd.Visible = banner.Visible = u != null && chkUpd.Checked;
                    if (u == null) { HauntBot.Log("HauntBot " + HauntBot.AppVersion + " and the Haunt mod are the newest version."); return; }
                    string what = (u.BotOld ? "HauntBot " + HauntBot.AppVersion : "") + (u.BotOld && u.ModDir != null ? " and " : "") + (u.ModDir != null ? "the Haunt mod " + u.ModVer : "");
                    updText.Text = "Update available: " + u.Version;
                    banner.Text = "OUT OF DATE: " + what + ". Version " + u.Version + " is out. Click here to update.";
                    HauntBot.Log("OUT OF DATE: " + what + ". Version " + u.Version + " is out. Press Update now (or the red bar) to see what's new first.");
                    if (warned != u.Version)
                    {
                        warned = u.Version;
                        HauntBot.WriteInbox("notice update " + u.Version + HauntBot.NameArg);   // also as a game popup, shown when the player is in a level
                        if (tray != null) tray.ShowBalloonTip(15000, "HauntBot is out of date", what + " is old. Version " + u.Version + " is out. Open HauntBot and press Update now.", ToolTipIcon.Warning);
                        if (Visible) { if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal; Activate(); }
                    }
                });
            }
            catch (Exception x) { HauntBot.Log("Could not check for updates (" + x.Message + "). Nothing changed; it tries again next start."); }
        }) { IsBackground = true }.Start();
    }

    void DoUpdate()
    {
        var u = upd;
        if (u == null) return;
        bool bot = u.BotOld && u.ZipUrl != null, mod = u.ModDir != null && u.ModZipUrl != null;
        if (u.SumsUrl == null || (!bot && !mod))
        {
            MessageBox.Show(this, "Version " + u.Version + " has no download with a SHA256SUMS.txt list, so it can't be checked. The release page opens instead.", "Update HauntBot");
            HauntBot.OpenUrl(u.Page);
            return;
        }
        string notes = u.Notes.Trim();
        if (notes.Length > 1500) notes = notes.Substring(0, 1500) + "\r\n...";
        string plan = (bot ? "\r\n- HauntBot " + HauntBot.AppVersion + " to " + u.Version + " (then HauntBot restarts)" : "") +
                      (mod ? "\r\n- the Haunt mod " + u.ModVer + " to " + u.Version + " in\r\n  " + u.ModDir + "\r\n  (the old files are copied to " + Path.Combine(HauntBot.FilesDir, "haunt_mod_backup") + " first)" : "");
        if (MessageBox.Show(this, "Version " + u.Version + " is out.\r\n\r\nWhat's new:\r\n" + notes +
            "\r\n\r\nUpdate these from this project's GitHub release, each checked against the release's SHA-256 list?" + plan +
            (mod && HauntBot.GameRunning() ? "\r\n\r\nThe game is running: the new mod is used from the next game start." : ""),
            "Update", MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return;
        btnUpd.Enabled = false; btnUpd.Text = "Downloading...";
        new Thread(() =>
        {
            try
            {
                if (mod) HauntBot.InstallMod(u);
                if (bot) HauntBot.InstallUpdate(u);
                Ui(() =>
                {
                    if (bot) { HauntBot.Log("Restarting as HauntBot " + u.Version + "."); HauntBot.Stop(); System.Diagnostics.Process.Start(Application.ExecutablePath); quitting = true; Close(); return; }
                    btnUpd.Enabled = true; btnUpd.Text = "Update now";
                    upd = null; updText.Visible = btnUpd.Visible = banner.Visible = false;
                    MessageBox.Show(this, "The Haunt mod is now " + u.Version + ". Restart the game to use it.", "Update");
                });
            }
            catch (Exception x)
            {
                Ui(() =>
                {
                    btnUpd.Enabled = true; btnUpd.Text = "Update now";
                    HauntBot.Log("Update failed: " + x.Message + ". HauntBot is unchanged; the mod is unchanged or put back from its backup.");
                    MessageBox.Show(this, "Update failed: " + x.Message + ".\r\n\r\nHauntBot is unchanged, and the mod is unchanged or put back from its backup. You can also download both from the release page.", "Update");
                });
            }
        }) { IsBackground = true }.Start();
    }

    // Mod folder...: use the one found in r2modman / Thunderstore Mod Manager, or pick the profile folder (or the mod folder)
    void PickModDir()
    {
        string auto = HauntBot.AutoModDir(), dir = null;
        if (auto != null)
        {
            var r = MessageBox.Show(this, "Found the Haunt mod " + HauntBot.ModVersion(auto) + " here:\r\n" + auto + "\r\n\r\nUse this folder for updates? (No = pick another folder)", "Haunt mod folder", MessageBoxButtons.YesNoCancel, MessageBoxIcon.Question);
            if (r == DialogResult.Cancel) return;
            if (r == DialogResult.Yes) dir = auto;
        }
        if (dir == null)
        {
            // 1.9.21 (user): the normal Explorer window, with the address bar to paste a path into
            string pick = FolderPicker.Show(Handle, "Pick your VotV profile folder (r2modman: Settings > Browse profile folder) or the Haunt mod folder");
            if (pick == null) return;
            dir = HauntBot.Newest(HauntBot.FindModDirs(pick));
            if (dir == null) { MessageBox.Show(this, "No Haunt mod found in " + pick + ".\r\n\r\nPick the profile folder that has the shimloader folder in it.", "Haunt mod folder"); return; }
        }
        HauntBot.ModDir = dir;
        try { HauntBot.SaveConfig(); } catch { }
        HauntBot.Log("Haunt mod folder: " + dir + " (version " + HauntBot.ModVersion(dir) + "). Update now updates it too, after you say Yes.");
        if (HauntBot.CheckUpdates) CheckUpdate();
    }

    static Bitmap Eyes()
    {
        var bmp = new Bitmap(220, 220);
        using (var g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            g.Clear(Color.Transparent);
            for (int i = 6; i >= 0; i--)
                using (var br = new SolidBrush(Color.FromArgb(25 + (6 - i) * 35, 235, 40, 90)))
                {
                    g.FillEllipse(br, 50 - i * 3, 90 - i * 2, 40 + i * 6, 20 + i * 4);
                    g.FillEllipse(br, 130 - i * 3, 90 - i * 2, 40 + i * 6, 20 + i * 4);
                }
        }
        return bmp;
    }

    void Ui(Action a) { if (IsDisposed) return; if (InvokeRequired) { try { BeginInvoke(a); } catch { } } else a(); }

    void AddLog(string line)
    {
        Ui(() =>
        {
            if (logBox.TextLength > 60000) logBox.Text = logBox.Text.Substring(30000);
            logBox.AppendText(line + "\r\n");
        });
    }

    // "Player board" (1.9.4): the window turns into a live board of every player on this bot (via #haunt-bus), with
    // buttons for what the Discord commands do. This PC's own player is hidden unless "Show me too" is ticked.
    Panel board;
    ListBox boardList;
    TextBox boardInfo, boardLog, mailSubj, mailText;
    // user 2026-12-07: long names were cut off in the two drop-down lists; now a "Pick a scare" button opens a full
    // panel of buttons (one per scare, full text, wrapped), price buttons on the left, search on top
    Button boardPickBtn;
    string boardPickId, boardPickName;
    Panel pick;
    TextBox pickFind;
    FlowLayoutPanel pickTiersP, pickGrid;
    int pickTier = int.MinValue;   // int.MinValue = all prices, int.MaxValue = random
    TextBox boardFind;
    Label boardFound, boardWaitText;
    ComboBox boardDelay, mailFrom;
    static readonly int[] BoardDelays = { 0, 30, 60, 90, 120, 180, 300, 600 };
    class BoardWait { public DateTime Due; public string Who, Line, What; }
    readonly List<BoardWait> boardWaits = new List<BoardWait>();
    void BoardSend(string who, string line, string what)
    {
        int d = boardDelay == null || boardDelay.SelectedIndex < 0 ? 0 : BoardDelays[boardDelay.SelectedIndex];
        if (d == 0) { BoardLog("To " + who + ": " + what + "..."); HauntBot.SendBoard(who, line); return; }
        boardWaits.Add(new BoardWait { Due = DateTime.UtcNow.AddSeconds(d), Who = who, Line = line, What = what });
        BoardLog("To " + who + ": " + what + " in " + boardDelay.SelectedItem + " (Cancel waiting drops it).");
        BoardWaitsTick();
    }
    // runs from the board's 1 s refresh (no timer of its own)
    void BoardWaitsTick()
    {
        foreach (var w in boardWaits.Where(x => x.Due <= DateTime.UtcNow).ToList())
        {
            boardWaits.Remove(w);
            BoardLog("To " + w.Who + ": " + w.What + " (waited)...");
            HauntBot.SendBoard(w.Who, w.Line);
        }
        if (boardWaitText == null) return;
        string t = boardWaits.Count == 0 ? "No scares waiting from this window." : "Waiting: " + string.Join(", ", boardWaits.OrderBy(x => x.Due).Select(x => x.What + " to " + x.Who + " in " + Math.Max(0, (int)(x.Due - DateTime.UtcNow).TotalSeconds) + " s"));
        if (t.Length > 110) t = t.Substring(0, 107) + "...";
        if (boardWaitText.Text != t) boardWaitText.Text = t;
    }
    readonly List<string> boardIds = new List<string>();
    List<KeyValuePair<int, List<string[]>>> boardTiers, boardBaseTiers;
    Dictionary<string, int> boardCur, boardBase;   // 1.9.69 prices now / base prices of the picked player
    CheckBox pickSales;
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, string l);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
    // 1.9.59 (user 2026-12-07): the player info box was too short and jumped back to the top on every 1 s refresh.
    // While the board is shown the window grows by up to BoardTall px (less on small screens), all of it going to the
    // info box, and a changed text keeps the scroll position (and any selection) instead of jumping to the top.
    const int BoardTall = 260, BaseH = 720;
    int boardExtra;
    void BoardSize(bool on)
    {
        int h = BaseH + (on ? boardExtra : 0);
        if (ClientSize.Height == h) return;
        ClientSize = new Size(ClientSize.Width, h);
        foreach (var p in new[] { board, pick, help }) if (p != null) p.Height = h;
        var wa = Screen.FromControl(this).WorkingArea;
        if (Bottom > wa.Bottom) Top = Math.Max(wa.Top, wa.Bottom - Height);
    }
    static void SetTextKeepScroll(TextBox t, string text)
    {
        int first = (int)SendMessage(t.Handle, 0xCE, IntPtr.Zero, IntPtr.Zero);   // EM_GETFIRSTVISIBLELINE
        int ss = t.SelectionStart, sl = t.SelectionLength;
        SendMessage(t.Handle, 0x0B, IntPtr.Zero, IntPtr.Zero);                     // WM_SETREDRAW off: no flicker
        t.Text = text;
        if (sl > 0 && ss + sl <= text.Length) t.Select(ss, sl);
        int now = (int)SendMessage(t.Handle, 0xCE, IntPtr.Zero, IntPtr.Zero);
        if (first != now) SendMessage(t.Handle, 0xB6, IntPtr.Zero, (IntPtr)(first - now));   // EM_LINESCROLL
        SendMessage(t.Handle, 0x0B, (IntPtr)1, IntPtr.Zero);
        t.Invalidate();
    }
    CheckBox boardMe;
    System.Windows.Forms.Timer boardTimer;
    readonly List<string> boardNames = new List<string>();

    // how-to pages for haunters (HauntHelp): a full-window panel over the main window or the board; Back closes it
    Panel help;
    TextBox helpText;
    readonly List<Button> helpBtns = new List<Button>();
    void ShowHelp(bool on)
    {
        if (help == null) BuildHelp();
        help.Visible = on;
        if (on) { help.BringToFront(); HelpShow(0); }
    }
    void BuildHelp()
    {
        help = new Panel { Left = 0, Top = 0, Width = ClientSize.Width, Height = ClientSize.Height, BackColor = Bg, Visible = false };
        Controls.Add(help);
        L(help, "How to haunt", 16, 8, 400, 40, Eye, F(20, FontStyle.Bold));
        B(help, "Back", 684, 14, 100, Purple, (s, e) => ShowHelp(false));
        L(help, "For the friends who haunt you. The same pages are in Discord: /haunt-help", 18, 52, 760, 20, Dim, F(9.5f, FontStyle.Italic));
        for (int i = 0; i < HauntHelp.Titles.Length; i++)
        {
            int k = i;
            helpBtns.Add(B(help, HauntHelp.Titles[i], 16, 80 + i * 38, 200, Purple, (s, e) => HelpShow(k)));
        }
        B(help, "Copy this page", 16, 80 + HauntHelp.Titles.Length * 38 + 12, 200, Line, (s, e) => { try { Clipboard.SetText(helpText.Text); HauntBot.Log("How-to page copied: paste it to your friends."); } catch { } });
        helpText = new TextBox { Left = 228, Top = 80, Width = 556, Height = 610, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BackColor = Color.FromArgb(6, 4, 10),
                                 ForeColor = CText, BorderStyle = BorderStyle.FixedSingle, Font = F(10.5f, FontStyle.Regular) };
        help.Controls.Add(helpText);
    }
    void HelpShow(int k)
    {
        helpText.Text = HauntHelp.Plain(k);   // read fresh: the numbers follow haunt_settings.txt
        helpText.SelectionStart = 0; helpText.SelectionLength = 0;
        for (int i = 0; i < helpBtns.Count; i++) { helpBtns[i].FlatAppearance.BorderColor = i == k ? Eye : Purple; helpBtns[i].ForeColor = i == k ? Eye : CText; }
    }

    void ShowBoard(bool on)
    {
        if (board == null) BuildBoard();
        board.Visible = on;
        if (!on && pick != null) pick.Visible = false;
        BoardSize(on);
        if (on) { board.BringToFront(); BoardTiersLoad(); BoardRefresh(); boardTimer.Start(); } else if (boardWaits.Count == 0) boardTimer.Stop();   // waiting scares keep ticking
    }

    void BuildBoard()
    {
        board = new Panel { Left = 0, Top = 0, Width = ClientSize.Width, Height = ClientSize.Height, BackColor = Bg, Visible = false };
        Controls.Add(board);
        L(board, "Player board", 16, 8, 400, 40, Eye, F(20, FontStyle.Bold));
        B(board, "Back", 684, 14, 100, Purple, (s, e) => ShowBoard(false));
        B(board, "How to", 576, 14, 100, Ecto, (s, e) => ShowHelp(true));
        boardMe = new CheckBox { Text = "Show me too", Left = 18, Top = 52, Width = 200, ForeColor = CText, BackColor = Color.Transparent };
        boardMe.CheckedChanged += (s, e) => BoardRefresh();
        board.Controls.Add(boardMe);
        boardList = new ListBox { Left = 16, Top = 78, Width = 220, Height = 266, BackColor = Card, ForeColor = CText, BorderStyle = BorderStyle.FixedSingle, Font = F(10.5f, FontStyle.Bold), IntegralHeight = false };
        boardList.SelectedIndexChanged += (s, e) => BoardInfo();
        board.Controls.Add(boardList);
        boardInfo = new TextBox { Left = 248, Top = 78, Width = 536, Height = 266, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BackColor = Color.FromArgb(6, 4, 10), ForeColor = CText, BorderStyle = BorderStyle.FixedSingle, Font = new Font("Consolas", 9.5f) };
        board.Controls.Add(boardInfo);

        // pick button (opens the scare buttons panel); typing in the search box opens it with that search
        boardPickBtn = B(board, "Pick a scare...  (all prices, click here)", 16, 389, 476, Purple, (s, e) => ShowPick(""));
        boardPickBtn.TextAlign = ContentAlignment.MiddleLeft; boardPickBtn.AutoEllipsis = true;
        L(board, "Find a scare:", 16, 356, 130, 22, Ecto, F(11, FontStyle.Bold));
        boardFind = new TextBox { Left = 150, Top = 353, Width = 342, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle, Font = F(11, FontStyle.Regular) };
        boardFind.TextChanged += (s, e) => BoardFill();
        boardFind.KeyDown += (s, e) => { if (e.KeyCode == Keys.Enter) { e.SuppressKeyPress = true; ShowPick(boardFind.Text); } };
        board.Controls.Add(boardFind);
        SendMessage(boardFind.Handle, 0x1501, (IntPtr)1, "type a word: light, door, steps... (all prices)");   // EM_SETCUEBANNER: grey hint while empty
        boardFound = L(board, "", 500, 356, 130, 22, Dim, F(9f, FontStyle.Regular));
        // 1.9.33 parity with Discord's delay: option. The scare waits here and is sent when due; "Cancel waiting" drops it.
        L(board, "Delay:", 636, 356, 46, 22, Dim, F(9.5f, FontStyle.Regular));
        boardDelay = new ComboBox { Left = 684, Top = 353, Width = 100, DropDownStyle = ComboBoxStyle.DropDownList, BackColor = Card, ForeColor = CText, FlatStyle = FlatStyle.Flat };
        foreach (var d in BoardDelays) boardDelay.Items.Add(d == 0 ? "now" : d < 60 ? d + " s" : (d / 60) + " min" + (d % 60 > 0 ? " " + (d % 60) + " s" : ""));
        boardDelay.SelectedIndex = 0;
        board.Controls.Add(boardDelay);
        BoardTiersLoad();
        B(board, "Send scare", 500, 389, 100, Ecto, (s, e) =>
        {
            string who = BoardTarget();
            if (who == null) return;
            if (boardPickId == null) { BoardLog("Pick a scare first."); return; }
            if (HauntBot.Pooled.Contains(boardPickId)) { BoardLog("That one needs friends to chip in: use /haunt-pot in Discord."); return; }
            BoardSend(who, boardPickId, boardPickName);
        });
        // 1.9.65: the same scare, ignoring its cooldown (and the big-scare gap) for +1 point per minute left
        var skb = B(board, "Skip wait", 604, 389, 90, Ecto, (s, e) =>
        {
            string who = BoardTarget();
            if (who == null) return;
            if (boardPickId == null) { BoardLog("Pick a scare first."); return; }
            if (HauntBot.Pooled.Contains(boardPickId)) { BoardLog("That one needs friends to chip in: use /haunt-pot in Discord."); return; }
            BoardSend(who, boardPickId + " skip=1", boardPickName + " (skip the wait)");
        });
        new ToolTip().SetToolTip(skb, "Send it even while on cooldown: +1 point per minute left (max " + HauntBot.SkipMax() + ")");
        var pb = B(board, "PANIC", 698, 389, 86, Eye, (s, e) =>
        {
            string who = BoardTarget();
            if (who == null) return;
            if (MessageBox.Show("Stop everything and turn the Haunt mod off for " + who + "?", "PANIC", MessageBoxButtons.YesNo) != DialogResult.Yes) return;
            BoardLog("PANIC to " + who + "..." + (boardWaits.Count > 0 ? " (your " + boardWaits.Count + " waiting scares are cancelled)" : ""));
            boardWaits.Clear();
            HauntBot.SendBoard(who, "panic");
        });
        pb.ForeColor = Eye;

        L(board, "Email subject:", 16, 434, 100, 22, Dim, F(9.5f, FontStyle.Regular));
        mailSubj = new TextBox { Left = 120, Top = 431, Width = 420, MaxLength = 80, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle };
        board.Controls.Add(mailSubj);
        // 1.9.33 parity with /haunt-email from:
        L(board, "From:", 548, 434, 44, 22, Dim, F(9.5f, FontStyle.Regular));
        mailFrom = new ComboBox { Left = 594, Top = 431, Width = 190, DropDownStyle = ComboBoxStyle.DropDownList, BackColor = Card, ForeColor = CText, FlatStyle = FlatStyle.Flat, DropDownWidth = 260 };
        mailFrom.Items.Add("(the player's menu setting)");
        foreach (var n in HauntBot.EmailFrom) mailFrom.Items.Add(n);
        mailFrom.SelectedIndex = 0;
        board.Controls.Add(mailFrom);
        L(board, "Email text:", 16, 464, 100, 22, Dim, F(9.5f, FontStyle.Regular));
        mailText = new TextBox { Left = 120, Top = 461, Width = 520, Height = 50, MaxLength = 600, Multiline = true, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle };
        board.Controls.Add(mailText);
        B(board, "Send email", 650, 461, 134, Purple, (s, e) =>
        {
            string who = BoardTarget();
            if (who == null) return;
            if (mailSubj.Text.Trim() == "" || mailText.Text.Trim() == "") { BoardLog("Write a subject and a text first."); return; }
            // the same in-game email as /haunt-email: words hex-encoded so they can't break the line
            BoardSend(who, "email " + Hex(mailSubj.Text.Trim()) + " " + Hex(mailText.Text.Trim().Replace("\r\n", "\\n")) + (mailFrom.SelectedIndex > 0 ? " " + (mailFrom.SelectedIndex - 1) : ""), "email");
        });

        boardWaitText = L(board, "", 16, 524, 620, 22, Cyan, F(9.5f, FontStyle.Regular));
        B(board, "Cancel waiting", 650, 518, 134, Line, (s, e) =>
        {
            BoardLog(boardWaits.Count == 0 ? "Nothing is waiting." : "Cancelled " + boardWaits.Count + " waiting scare" + (boardWaits.Count == 1 ? "" : "s") + ".");
            boardWaits.Clear(); BoardWaitsTick();
        });
        boardLog = new TextBox { Left = 16, Top = 556, Width = 768, Height = 154, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BackColor = Color.FromArgb(6, 4, 10), ForeColor = Ecto, BorderStyle = BorderStyle.FixedSingle, Font = new Font("Consolas", 9) };
        board.Controls.Add(boardLog);
        HauntBot.BoardResult += t => Ui(() => BoardLog(t));
        // 1.9.59: the extra height goes to the player list and info box; everything below them moves down
        boardExtra = Math.Max(0, Math.Min(BoardTall, Screen.FromControl(this).WorkingArea.Height - (Height - ClientSize.Height) - BaseH));
        foreach (Control c in board.Controls) if (c.Top > boardInfo.Bottom) c.Top += boardExtra;
        boardInfo.Height += boardExtra; boardList.Height += boardExtra;
        HauntBot.Log("Player board: info box " + boardInfo.Height + " px high (window +" + boardExtra + " px, screen allows up to +" + BoardTall + ").");
        boardTimer = new System.Windows.Forms.Timer { Interval = 1000 };
        boardTimer.Tick += (s, e) => { BoardRefresh(); BoardWaitsTick(); if (!board.Visible && boardWaits.Count == 0) boardTimer.Stop(); };
    }

    static string Hex(string text) { return BitConverter.ToString(Encoding.UTF8.GetBytes(text ?? "")).Replace("-", ""); }

    // price list from this game's prices (the same ones Discord shows); keeps the picked price when it still exists
    string boardTiersKey;
    void BoardTiersLoad()
    {
        boardTiersKey = HauntBot.BoardPriceKey(BoardTargetQuiet());
        boardTiers = HauntBot.BoardTiers(BoardTargetQuiet());
        boardBaseTiers = HauntBot.BoardTiers(BoardTargetQuiet(), false);
        boardCur = HauntBot.BoardPrices(BoardTargetQuiet());
        boardBase = HauntBot.BoardBasePrices(BoardTargetQuiet());
        if (pick != null && pick.Visible) PickFill();
        BoardFill();
    }
    void BoardFill()
    {
        // typing in the board's search box opens the scare panel with that search
        string q = boardFind.Text.Trim();
        if (q != "") { boardFind.Text = ""; ShowPick(q); return; }
        if (boardFound != null) { boardFound.Text = "or click below:"; boardFound.ForeColor = Dim; }
    }
    void ShowPick(string q)
    {
        if (pick == null) BuildPick();
        if (boardTiers == null) BoardTiersLoad();
        pick.Visible = true; pick.BringToFront();
        pickFind.Text = q ?? "";
        pickFind.Focus(); pickFind.SelectionStart = pickFind.Text.Length;
        PickFill();
    }
    void BuildPick()
    {
        pick = new Panel { Left = 0, Top = 0, Width = ClientSize.Width, Height = ClientSize.Height, BackColor = Bg, Visible = false };
        Controls.Add(pick);
        L(pick, "Pick a scare", 16, 8, 400, 40, Eye, F(20, FontStyle.Bold));
        B(pick, "Back", 684, 14, 100, Purple, (s, e) => pick.Visible = false);
        // 1.9.69 (user 2026-12-08): debug switch, off = every scare at its base price (tiers too); autosaves
        pickSales = new CheckBox { Text = "Show discounts (off = base prices)", Left = 400, Top = 20, Width = 270, ForeColor = Gold, BackColor = Color.Transparent, Checked = HauntBot.ShowSales, Font = F(9.5f, FontStyle.Bold) };
        pickSales.CheckedChanged += (s, e) => { HauntBot.ShowSales = pickSales.Checked; try { HauntBot.SaveConfig(); } catch { } PickFill(); };
        pick.Controls.Add(pickSales);
        L(pick, "Search:", 16, 58, 70, 22, Ecto, F(11, FontStyle.Bold));
        pickFind = new TextBox { Left = 90, Top = 55, Width = 694, BackColor = Color.FromArgb(8, 5, 12), ForeColor = Cyan, BorderStyle = BorderStyle.FixedSingle, Font = F(11, FontStyle.Regular) };
        pickFind.TextChanged += (s, e) => PickFill();
        pickFind.KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) { e.SuppressKeyPress = true; if (pickFind.Text != "") pickFind.Text = ""; else pick.Visible = false; } };
        pick.Controls.Add(pickFind);
        SendMessage(pickFind.Handle, 0x1501, (IntPtr)1, "type a word: light, door, steps... (searches all prices)");
        pickTiersP = new FlowLayoutPanel { Left = 16, Top = 92, Width = 150, Height = pick.Height - 104, FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true, BackColor = Bg };
        pick.Controls.Add(pickTiersP);
        pickGrid = new FlowLayoutPanel { Left = 174, Top = 92, Width = 610, Height = pick.Height - 104, FlowDirection = FlowDirection.LeftToRight, WrapContents = true, AutoScroll = true, BackColor = Bg };
        pick.Controls.Add(pickGrid);
    }
    static string TierName(int k) { return k == int.MinValue ? "All prices" : k == int.MaxValue ? "Random scare" : k < 0 ? "Teases / other" : k + (k == 1 ? " point" : " points"); }
    void PickFill()
    {
        if (pick == null || boardTiers == null) return;
        string q = pickFind.Text.Trim();
        bool sales = HauntBot.ShowSales;
        var bt = sales ? boardTiers : boardBaseTiers ?? boardTiers;   // 1.9.69 base prices: tiers by base price
        // price buttons on the left
        pickTiersP.SuspendLayout();
        foreach (Control c in pickTiersP.Controls.Cast<Control>().ToList()) c.Dispose();
        var keys = new List<int> { int.MinValue };
        keys.AddRange(bt.Select(t => t.Key));
        keys.Add(int.MaxValue);
        foreach (int k in keys)
        {
            int kk = k;
            int n = k == int.MinValue ? bt.Sum(t => t.Value.Count) : k == int.MaxValue ? 1 : bt.First(t => t.Key == k).Value.Count;
            bool on = q == "" && pickTier == k;
            var b = new Button { Text = TierName(k) + (k == int.MaxValue ? "" : "  (" + n + ")"), Width = 128, Height = 28, FlatStyle = FlatStyle.Flat, Font = F(9f, FontStyle.Bold),
                                 ForeColor = on ? Eye : CText, BackColor = Card, Cursor = Cursors.Hand, Margin = new Padding(0, 0, 0, 4), TextAlign = ContentAlignment.MiddleLeft };
            b.FlatAppearance.BorderColor = on ? Eye : Line;
            b.FlatAppearance.MouseOverBackColor = Color.FromArgb(45, 25, 65);
            b.Click += (s, e) => { pickTier = kk; if (pickFind.Text != "") pickFind.Text = ""; else PickFill(); };
            pickTiersP.Controls.Add(b);
        }
        pickTiersP.ResumeLayout();
        // scare buttons: full names, wrapped; a header per price
        pickGrid.SuspendLayout();
        foreach (Control c in pickGrid.Controls.Cast<Control>().ToList()) c.Dispose();
        pickGrid.AutoScrollPosition = new Point(0, 0);
        int bw = (pickGrid.ClientSize.Width - SystemInformation.VerticalScrollBarWidth - 12) / 2;
        Font bf = F(9.5f, FontStyle.Regular);
        Action<string, string, int> add = (id, name, c) =>
        {
            string text = name + "  (" + HauntBot.Pts(c) + ")";
            // 1.9.69 (user 2026-12-08): a scare cheaper now than its base price gets a brighter button and "(X% cheaper!)"
            int bc, off = 0;
            if (sales && c > 0 && boardBase != null && boardBase.TryGetValue(id, out bc) && bc > c) off = (int)Math.Round((bc - c) * 100.0 / bc);
            string tag = off > 0 ? "(" + off + "% cheaper!)" : "";
            bool nw = HauntBot.IsNew(id);
            int h = Math.Max(34, PickWords(null, text, tag, bf, bw - 16, Color.Empty, 0, 0, nw) + 14);
            var b = new Button { Text = "", Width = bw, Height = h, FlatStyle = FlatStyle.Flat, Font = bf, ForeColor = id == boardPickId ? Eye : CText, BackColor = off > 0 ? SaleBg : Card,
                                 Cursor = Cursors.Hand, Margin = new Padding(2), TextAlign = ContentAlignment.MiddleLeft, Tag = new[] { text, tag, nw ? "1" : "" } };
            b.Paint += (s, e) =>
            {
                var bb = (Button)s; var tt = (string[])bb.Tag;
                int th = PickWords(null, tt[0], tt[1], bb.Font, bb.Width - 16, Color.Empty, 0, 0, tt[2] != "");
                PickWords(e.Graphics, tt[0], tt[1], bb.Font, bb.Width - 16, bb.ForeColor, 8, Math.Max(0, (bb.Height - th) / 2), tt[2] != "");   // 1.9.71: TextRenderer ignores transforms
            };
            b.FlatAppearance.BorderColor = id == boardPickId ? Eye : off > 0 ? SaleLine : HauntBot.Pooled.Contains(id) ? Line : Purple;
            b.FlatAppearance.MouseOverBackColor = off > 0 ? Color.FromArgb(66, 36, 98) : Color.FromArgb(45, 25, 65);
            b.Click += (s, e) => PickChoose(id, text);
            pickGrid.Controls.Add(b);
        };
        Action<string> header = t =>
        {
            var l = new Label { Text = t, Width = bw * 2 + 4, Height = 24, ForeColor = Purple, BackColor = Bg, Font = F(10.5f, FontStyle.Bold), Margin = new Padding(2, 8, 2, 2), TextAlign = ContentAlignment.BottomLeft };
            pickGrid.Controls.Add(l);
            pickGrid.SetFlowBreak(l, true);
        };
        if (q != "")
        {
            var hits = bt.SelectMany(t => t.Value.Select(x => new { x, c = t.Key, n = HauntBot.SearchScore(q, x[1], x[0]) }))
                .Where(hh => hh.n > 0).OrderByDescending(hh => hh.n).ThenBy(hh => hh.c).ToList();
            header(hits.Count == 0 ? "Nothing matches \"" + q + "\"." : hits.Count + " found in all prices");
            foreach (var hh in hits) add(hh.x[0], hh.x[1], hh.c);
            if (HauntBot.SearchScore(q, "Random scare", "random") > 0) add("random", "Random scare (varies)", -1);
        }
        else if (pickTier == int.MaxValue) { header("Random scare"); add("random", "Random scare (varies)", -1); }
        else
        {
            if (!sales) header("Base prices (discounts hidden; friends may pay less right now)");
            foreach (var t in bt)
            {
                if (pickTier != int.MinValue && t.Key != pickTier) continue;
                header(TierName(t.Key) + (t.Key >= 13 ? "  (pool spooks: friends chip in with /haunt-pot)" : ""));
                foreach (var x in t.Value) add(x[0], x[1], t.Key);
            }
        }
        pickGrid.ResumeLayout();
    }
    // 1.9.69: draws (g != null) or measures a scare button's text word by word, wrapped to width w; the tag
    // ("(X% cheaper!)") follows the points in gold. Returns the height.
    static int PickWords(Graphics g, string text, string tag, Font f, int w, Color fore, int ox = 0, int oy = 0, bool isNew = false)
    {
        var flags = TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine;
        var big = new Size(int.MaxValue, int.MaxValue);
        Func<string, int> mw = t => TextRenderer.MeasureText(t, f, big, flags).Width;
        int lh = TextRenderer.MeasureText("Ag", f, big, flags).Height;
        int y = 0;
        string line = "";   // 1.9.71: each word's x = width of the line so far + a real space (gaps were about two spaces wide)
        var words = new List<KeyValuePair<string, bool>>();
        if (isNew) words.Add(new KeyValuePair<string, bool>("*NEW*", true));   // drawn bold in NewYellow below
        foreach (var s in text.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries)) words.Add(new KeyValuePair<string, bool>(s, false));
        if (tag != "") foreach (var s in tag.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries)) words.Add(new KeyValuePair<string, bool>(s, true));
        using (var bold = new Font(f, FontStyle.Bold))
            foreach (var wd in words)
            {
                Font ft = wd.Value ? bold : f;
                int ww = TextRenderer.MeasureText(wd.Key, ft, big, flags).Width;
                int x = line == "" ? 0 : mw(line + " " + wd.Key) - mw(wd.Key);
                if (line != "" && x + ww > w) { y += lh; line = ""; x = 0; }
                if (g != null) TextRenderer.DrawText(g, wd.Key, ft, new Point(ox + x, oy + y), wd.Value ? (isNew && wd.Key == "*NEW*" && line == "" && y == 0 ? NewYellow : Gold) : fore, flags);
                line = line == "" ? wd.Key : line + " " + wd.Key;
            }
        return y + lh;
    }
    void PickChoose(string id, string text)
    {
        boardPickId = id; boardPickName = text;
        boardPickBtn.Text = "Scare: " + text;
        boardPickBtn.ForeColor = Eye;
        pick.Visible = false;
        if (HauntBot.Pooled.Contains(id)) BoardLog("Note: " + text + " is a pool spook: friends chip in with /haunt-pot in Discord.");
    }

    void BoardLog(string t) { boardLog.AppendText(DateTime.Now.ToString("HH:mm:ss") + "  " + t + Environment.NewLine); }

    string BoardTarget()
    {
        int i = boardList.SelectedIndex;
        if (i < 0 || i >= boardNames.Count) { BoardLog("Pick a player on the left first."); return null; }
        return boardNames[i];
    }

    static bool Online(HauntBot.Remote r) { return HauntBot.IsOnline(r); }

    void BoardRefresh()
    {
        // 1.9.33: only players whose HauntBot is there now (seen in the last 40 s), keyed by their PC's id, so an old
        // name (renamed) or a closed HauntBot drops out
        var names = HauntBot.OnlinePlayers().Select(r => r.Name).Where(n => !n.Equals(HauntBot.Me, StringComparison.OrdinalIgnoreCase)).ToList();
        if (boardMe.Checked) names.Insert(0, HauntBot.Me);
        if (names.Count > 1) names.Insert(0, "everyone");
        string sel = BoardTargetQuiet();
        var shown = names.Select(n =>
        {
            if (n == "everyone") return "Everyone";
            HauntBot.Remote r = n.Equals(HauntBot.Me, StringComparison.OrdinalIgnoreCase) ? null : HauntBot.FindOnline(n);
            bool on = r != null ? Online(r) && r.Kv.ContainsKey("game") && r.Kv["game"] == "1" : n.Equals(HauntBot.Me, StringComparison.OrdinalIgnoreCase);
            return (on ? "● " : "○ ") + n;
        }).ToList();
        if (!shown.SequenceEqual(boardList.Items.Cast<string>()))
        {
            boardList.BeginUpdate();
            boardList.Items.Clear();
            foreach (var s in shown) boardList.Items.Add(s);
            boardList.EndUpdate();
            boardNames.Clear(); boardNames.AddRange(names);
            int k = sel == null ? -1 : boardNames.IndexOf(sel);
            if (k >= 0) boardList.SelectedIndex = k; else if (boardNames.Count > 0) boardList.SelectedIndex = 0;
        }
        BoardInfo();
    }

    string BoardTargetQuiet() { int i = boardList.SelectedIndex; return i >= 0 && i < boardNames.Count ? boardNames[i] : null; }

    void BoardInfo()
    {
        string who = BoardTargetQuiet();
        if (boardTiers != null && HauntBot.BoardPriceKey(who) != boardTiersKey) BoardTiersLoad();   // 1.9.53 other player picked, or prices changed
        string text;
        if (who == null)
            text = HauntBot.BusReady ? "No other player is online right now. Players show up here while their HauntBot is running and connected (and drop out about 40 s after it stops)."
                : "Only this PC is known. This list shows every player whose HauntBot runs with the same bot token (the host's). Once per server, the server owner makes a private text channel named " + HauntBot.BusName + " and adds the bot to it (View Channel, Send Messages, Read Message History). Then each player presses Stop and Start in step 2. Friends who only scare from Discord don't need HauntBot or this channel.";
        else if (who == "everyone") text = "Scares and emails go to every player in the list at once. Each one's game answers below.";
        else
        {
            HauntBot.Remote r = HauntBot.FindOnline(who);
            // this PC's own entry ("Show me too") comes back from the bus too: never show this player his own pots,
            // votes or who sent his waiting scares (1.9.7)
            text = r == null || r.Name.Equals(HauntBot.Me, StringComparison.OrdinalIgnoreCase) || r.Name.Equals(HauntBot.PlayerName, StringComparison.OrdinalIgnoreCase) ? HauntBot.StatusText() : RemoteText(r);
        }
        text = text.Replace("\r\n", "\n").Replace("\n", Environment.NewLine);
        if (boardInfo.Text != text) SetTextKeepScroll(boardInfo, text);
    }

    static string RemoteText(HauntBot.Remote r)
    {
        Func<string, string> v = k => r.Kv.ContainsKey(k) ? r.Kv[k] : "?";
        long ago = (long)(DateTime.UtcNow - r.Seen).TotalSeconds;
        if (!Online(r)) return r.Name + ": HauntBot is not running" + (r.Seen == DateTime.MinValue ? "." : " (last seen " + r.Seen.ToLocalTime().ToString("HH:mm") + ").");
        if (v("game") != "1") return r.Name + ": HauntBot is on, but the game is not running (or the Haunt mod is not loaded).";
        var sb = new StringBuilder();
        sb.Append(r.Name + "   (updated " + ago + " s ago, mod " + v("version") + ")\n\n");
        sb.Append("Haunt: " + (v("enabled") == "1" ? "ON" : "OFF (scares are refused)") + (v("allow_discord") == "0" ? ", friends' scares turned off" : "") + "\n");
        sb.Append("Right now: " + v("state") + "\n");
        string where = HauntBot.WhereText(r.Kv);   // 1.9.56
        if (where != "") sb.Append(where + "\n");
        string mine = "pool_" + HauntBot.MyWalletKey();
        sb.Append("Your Spook Points here: " + (r.Kv.ContainsKey(mine) ? r.Kv[mine] : v("budget_max")) + "/" + v("budget_max") + "\n");
        string free = HauntBot.FreeText(r.Kv, HauntBot.MyWalletKey()).Trim();
        if (free != "") sb.Append(free + "\n");
        var rm = r.Kv.Where(kv => kv.Key.StartsWith("held_") || kv.Key == "queue_min").ToDictionary(kv => kv.Key, kv => kv.Value);
        var rw = r.Kv.Where(kv => kv.Key.StartsWith("wait_")).Select(kv => { var p = kv.Value.Split(new[] { ' ' }, 3); long t; long.TryParse(p.Length > 1 ? p[1] : "0", out t); return p[0] + " " + Math.Max(0, t - ago) + " " + (p.Length > 2 ? p[2] : "?"); });
        string wt = HauntBot.WaitingText(rm, ago, rw, false) + HauntBot.BonusText(r.Kv, HauntBot.MyWalletKey());
        if (wt != "") sb.Append(wt.TrimStart('\n') + "\n");
        string heat = (HauntBot.HeatText(r.Kv) + HauntBot.CaughtText(r.Kv) + HauntBot.TeaseText(new Dictionary<string, string>(r.Kv), ago)).Trim();
        if (heat != "") sb.Append(heat + "\n");
        foreach (var kv in r.Kv.Where(kv => kv.Key.StartsWith("pot_"))) sb.Append("Open " + HauntBot.UnHex(kv.Value) + "\n  (join from your pot DM: /haunt-notify)\n");
        sb.Append("Last: " + v("last") + "\n");
        var cds = r.Kv.Where(kv => kv.Key.StartsWith("cd_")).Select(kv => { long left; long.TryParse(kv.Value, out left); return new { n = HauntBot.Label(kv.Key.Substring(3)), left = left - ago }; })
            .Where(c => c.left > 0).OrderBy(c => c.left).ToList();
        string bls; long bl;   // 1.9.64: the big-scare gap counts as a cooldown too
        if (r.Kv.TryGetValue("big_left", out bls) && long.TryParse(bls, out bl) && bl - ago > 0) cds.Insert(0, new { n = "Big scares (6+ points, normal price)", left = bl - ago });
        sb.Append(cds.Count == 0 ? "\nNothing is on cooldown." : "\nOn cooldown:");
        foreach (var c in cds) sb.Append("\n- " + c.n + ": " + (c.left >= 60 ? (c.left / 60) + " min " + (c.left % 60) + " s" : c.left + " s"));
        if (cds.Count > 0) sb.Append("\n" + HauntBot.SkipFooter(new Dictionary<string, string>(r.Kv)));   // 1.9.65
        return sb.ToString();
    }

    void ShowState(string st)
    {
        status.Text = st;
        status.ForeColor = st.StartsWith("Connected") ? Ecto : st.StartsWith("Stopped") || st.StartsWith("Not") ? Eye : Cyan;
        btnStart.Enabled = !HauntBot.Running && HauntBot.HasToken;
        btnStop.Enabled = HauntBot.Running;
        btnInvite.Enabled = HauntBot.InviteUrl() != null;
    }

    void SaveToken()
    {
        string t = tokenBox.Text;
        if (t.Trim() == "") { tokenMsg.Text = HauntBot.HasToken ? "Already saved. Paste a new one only to replace it." : "Paste your token first."; return; }
        tokenMsg.ForeColor = Cyan; tokenMsg.Text = "Checking with Discord...";
        new Thread(() =>
        {
            try
            {
                string name = HauntBot.TrySetToken(t);
                Ui(() =>
                {
                    tokenMsg.ForeColor = Ecto; tokenMsg.Text = "Works! Bot: " + name;
                    tokenBox.Text = "";
                    HauntBot.Stop(); HauntBot.Start();
                    ShowState("Connecting to Discord...");
                    string u = HauntBot.InviteUrl();
                    if (u != null) { HauntBot.Log("Next: add the bot to your server (the invite page opens now)."); HauntBot.OpenUrl(u); }
                });
            }
            catch (Exception x) { Ui(() => { tokenMsg.ForeColor = Eye; tokenMsg.Text = x.Message; HauntBot.Log(x.Message); }); }
        }) { IsBackground = true }.Start();
    }

    bool modWarned = false;
    void RefreshGame()
    {
        long age;
        var m = HauntBot.GameStatus(out age);
        if (age > 15) { game.Text = "Game not running (or the Haunt mod is not loaded)."; game.ForeColor = Dim; }
        else
        {
            bool on = m.ContainsKey("enabled") && m["enabled"] == "1";
            game.Text = (on ? "Game running, Haunt ON." : "Game running, but Haunt is OFF in the game menu.") +
                "   Spook Points " + (m.ContainsKey("budget") ? m["budget"] : "?") + "/" + (m.ContainsKey("budget_max") ? m["budget_max"] : "?");
            game.ForeColor = on ? Ecto : Eye;
            // Mod and HauntBot are released together with the same version number. Older mods (before 1.9.1) don't
            // report one, which also means "older".
            string mv = m.ContainsKey("version") ? m["version"] : "older than 1.9.1";
            if (mv != HauntBot.Version && !modWarned)
            {
                modWarned = true;
                Version pa, pb;   // also as a game popup (mods before this one ignore the line)
                if (System.Version.TryParse(mv, out pa) && System.Version.TryParse(HauntBot.Version, out pb)) HauntBot.WriteInbox("notice mismatch " + mv + " " + HauntBot.Version + HauntBot.NameArg);
                Version a, b;
                if (System.Version.TryParse(mv, out a) && System.Version.TryParse(HauntBot.Version, out b) && a > b)
                    HauntBot.Log("The Haunt mod in your game is " + mv + ", newer than this HauntBot (" + HauntBot.Version + "). Please update HauntBot too: tick \"Check for updates\" and press Update now, or download HauntBot-" + mv + ".zip from the release page.");
                else HauntBot.Log("HauntBot is up to date (" + HauntBot.Version + "), but the Haunt mod in your game is " + mv + ". Please update the mod too: download VotV_Haunt-" + HauntBot.Version + ".zip from the same release page, then in r2modman use Settings > Import local mod and pick it. Restart the game afterwards.");
            }
        }
        string mute = HauntBot.GameSetting("mute_discord");
        settingChecks = true;
        chkMute.Checked = mute != "0";
        settingChecks = false;
        btnInvite.Enabled = HauntBot.InviteUrl() != null;
    }
}

// 1.9.57 live debug log (user 2026-12-07: "a toggle to have a live debug/monitor log so I can follow what happens live
// when testing"). Own window, opened by "Live debug log" in the main window (saved as live_log, off by default).
// Shows, as they happen: new haunt.log lines (the game mod), HauntBot's own log lines, haunt_status.txt changes and
// every line HauntBot writes to haunt_inbox.txt (the bridge to the game). Cheap: one 500 ms timer that reads only the
// bytes added to haunt.log since the last tick and re-reads haunt_status.txt only when its time stamp changes; at most
// 2000 lines kept. No spoilers (HideNames) on: friends' scare activity stays hidden here too. Game lines are shown only
// when they match a list of plain housekeeping lines (loads, settings, level changes, sleep, menus, your own tests,
// errors); status keys only from a list about the player and the mod (on/off, state, Spook Points, place, activity);
// bridge lines only for update notices and HauntBot's own panic. Turning No spoilers off shows the hidden lines.
// 1.9.67: "Servers and blocks" window: friends who tried to scare you lately (name, server, time; never the scare), with
// Block friend / Block server, and the blocked list with Unblock. Blocks are this PC's own (haunt_blocked.txt).
class ServersForm : Form
{
    static readonly Color Bg = Color.FromArgb(12, 8, 18), Card = Color.FromArgb(24, 16, 34), CText = Color.FromArgb(225, 215, 235),
        Dim = Color.FromArgb(150, 135, 170), Purple = Color.FromArgb(160, 80, 220), Eye = Color.FromArgb(235, 40, 90);
    protected readonly ListView serverList, recentList, blockList;
    protected readonly System.Windows.Forms.Timer tick;
    protected int y0 = 8;

    protected ListView List(string title, int top, int h, params object[] cols)
    {
        Controls.Add(new Label { Text = title, Left = 10, Top = top, Width = 600, Height = 18, ForeColor = Purple, Font = new Font("Segoe UI", 9.5f, FontStyle.Bold) });
        var l = new ListView { Left = 10, Top = top + 20, Width = 560, Height = h, View = View.Details, FullRowSelect = true, HideSelection = false, MultiSelect = false,
                               BackColor = Card, ForeColor = CText, BorderStyle = BorderStyle.FixedSingle, HeaderStyle = ColumnHeaderStyle.Nonclickable };
        for (int i = 0; i < cols.Length; i += 2) l.Columns.Add((string)cols[i], (int)cols[i + 1]);
        Controls.Add(l);
        return l;
    }
    protected Button Btn(string text, int x, int y, int w, Color border, EventHandler click)
    {
        var b = new Button { Text = text, Left = x, Top = y, Width = w, Height = 28, FlatStyle = FlatStyle.Flat, ForeColor = CText, BackColor = Card, Cursor = Cursors.Hand };
        b.FlatAppearance.BorderColor = border; b.Click += click; Controls.Add(b); return b;
    }

    public ServersForm(Icon icon, int extraTop)
    {
        Text = "HauntBot - servers and blocks";
        if (icon != null) Icon = icon;
        BackColor = Bg; ForeColor = CText; Font = new Font("Segoe UI", 9f);
        FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false;
        StartPosition = FormStartPosition.CenterParent;
        int top = 8 + extraTop;
        // 1.9.68: every server the bot is in, with its mode (this PC only: a friend sharing the bot sets their own)
        serverList = List("Servers the bot is in (your settings, this PC only)", top, 110, "Server", 220, "Who can scare you", 200, "Home", 50, "Role", 50);
        Func<string> sel = () => Pick(serverList) as string;
        Btn("Friends (role)", 580, top + 20, 120, Purple, (s, e) => { var g = sel(); if (g != null) { HauntBot.SetServerMode(g, "friends"); Fill(); } });
        Btn("Open (anyone)", 580, top + 50, 120, Purple, (s, e) => { var g = sel(); if (g != null && Ask("Let EVERYONE in '" + HauntBot.GName(g) + "' scare you, without the role?")) { HauntBot.SetServerMode(g, "open"); Fill(); } });
        Btn("Off", 580, top + 80, 58, Eye, (s, e) => { var g = sel(); if (g != null) { HauntBot.SetServerMode(g, "off"); Fill(); } });
        Btn("Home", 642, top + 80, 58, Purple, (s, e) => { var g = sel(); if (g != null) { HauntBot.SetHome(g, !HauntBot.IsHome(g)); Fill(); } });
        top += 140;
        recentList = List("Tried to scare you lately (only on this PC, since HauntBot started)", top, 150, "Friend", 200, "Server", 230, "When", 110);
        Btn("Block friend", 580, top + 20, 120, Eye, (s, e) => { var x = Pick(recentList) as HauntBot.Seen; if (x != null && Ask("Block " + x.Name + "? They can't scare your game from any server.")) { HauntBot.Block("u" + x.Uid, x.Name); Fill(); } });
        Btn("Block server", 580, top + 52, 120, Eye, (s, e) => { var x = Pick(recentList) as HauntBot.Seen; if (x != null && x.Gid != null && Ask("Block the whole server '" + HauntBot.GName(x.Gid) + "'? Nobody there can scare your game.")) { HauntBot.Block("g" + x.Gid, HauntBot.GName(x.Gid)); Fill(); } });
        top += 184;
        blockList = List("Blocked (friends: in every server; servers: everyone in it)", top, 120, "Who", 260, "Kind", 90, "Since", 190);
        Btn("Unblock", 580, top + 20, 120, Purple, (s, e) => { var k = Pick(blockList) as string; if (k != null) { HauntBot.Unblock(k); Fill(); } });
        Controls.Add(new Label { Text = "Home = its admins can scare without the role, post the panel, PANIC and block. In Discord: /haunt-block user:@name (or server:True), /haunt-unblock.", Left = 10, Top = top + 146, Width = 690, Height = 18, ForeColor = Dim });
        ClientSize = new Size(712, top + 172);
        tick = new System.Windows.Forms.Timer { Interval = 3000 };
        tick.Tick += (s, e) => Fill();
        Load += (s, e) => { Fill(); tick.Start(); };
        FormClosed += (s, e) => tick.Stop();
    }
    protected static object Pick(ListView l) { return l.SelectedItems.Count > 0 ? l.SelectedItems[0].Tag : null; }
    protected bool Ask(string q) { return MessageBox.Show(this, q, "HauntBot", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes; }
    protected static void Keep(ListView l, List<ListViewItem> items)
    {
        // refill without losing the selection (same Tag key)
        string sel = l.SelectedItems.Count > 0 ? l.SelectedItems[0].Name : null;
        l.BeginUpdate(); l.Items.Clear(); foreach (var i in items) l.Items.Add(i);
        if (sel != null) { var f = l.Items.Find(sel, false); if (f.Length > 0) f[0].Selected = true; }
        l.EndUpdate();
    }
    protected virtual void Fill()
    {
        Keep(serverList, HauntBot.ServerList().Select(x => new ListViewItem(new[] { x[1], x[2] == "open" ? "Open: anyone" : x[2] == "off" ? "Off: nobody" : "Friends: Haunter role",
            x[3] == "1" ? "yes" : "", x[4] == "1" ? "found" : "none" }) { Tag = x[0], Name = x[0], ForeColor = x[2] == "off" ? Dim : x[2] == "open" ? Eye : CText }).ToList());
        Keep(recentList, HauntBot.RecentHaunters().Select(x => new ListViewItem(new[] { x.Name, HauntBot.GName(x.Gid), x.At.ToString("HH:mm:ss") }) { Tag = x, Name = x.Uid + "/" + x.Gid,
            ForeColor = HauntBot.IsBlocked(x.Uid, x.Gid) ? Dim : CText }).ToList());
        Keep(blockList, HauntBot.BlockList().Select(b => new ListViewItem(new[] { b[1], b[0][0] == 'u' ? "friend" : "server", b[2] }) { Tag = b[0], Name = b[0] }).ToList());
    }
}

class LiveLogForm : Form
{
    class Entry { public string Time, Src, Text; public bool Spoiler; }
    const int Cap = 2000;
    static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
    static readonly System.Text.RegularExpressions.Regex GameSafe = new System.Text.RegularExpressions.Regex(
        @"^(haunt \d|settings in effect|level changed|refill|slow scan|player fell asleep|woke at|flat menu|test |test:|in function|stack traceback|scares \d+-\d+ loaded|fnaf: \d+ scares ready|showed game popup|[\w/ -]+: loaded|\w+ loaded|.*\bERROR\b)",
        System.Text.RegularExpressions.RegexOptions.IgnoreCase);
    static readonly HashSet<string> StatusSafe = new HashSet<string> { "enabled", "allow_discord", "state", "version", "budget", "budget_max",
        "held", "where", "doing", "weather", "where_on", "volume", "mute_discord" };
    static readonly HashSet<string> StatusQuiet = new HashSet<string> { "time", "gtime" };   // change every few seconds: shown only in the first snapshot
    readonly System.Collections.Concurrent.ConcurrentQueue<Entry> pending = new System.Collections.Concurrent.ConcurrentQueue<Entry>();
    readonly List<Entry> buf = new List<Entry>();
    readonly TextBox box;
    readonly Label head;
    readonly CheckBox cGame, cBot, cStatus, cBridge, cPause, cTop;
    readonly System.Windows.Forms.Timer tick;
    long gamePos = -1;
    string gamePart = "";
    DateTime statusStamp = DateTime.MinValue;
    Dictionary<string, string> lastStatus;
    bool lastHide;
    readonly Action<string, string, bool> onLine;

    public LiveLogForm(Icon icon)
    {
        Text = "HauntBot - live debug log";
        if (icon != null) Icon = icon;
        BackColor = Color.FromArgb(12, 8, 18); ForeColor = Color.FromArgb(225, 215, 235);
        Font = new Font("Segoe UI", 9f);
        ClientSize = new Size(980, 520); MinimumSize = new Size(560, 260);
        StartPosition = FormStartPosition.Manual;
        var wa = Screen.PrimaryScreen.WorkingArea;
        Location = new Point(Math.Max(wa.Left, wa.Right - 1000), Math.Max(wa.Top, wa.Bottom - 580));
        head = new Label { Left = 8, Top = 6, Width = 960, Height = 18, ForeColor = Color.FromArgb(150, 135, 170), Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
        Controls.Add(head);
        int x = 8;
        Func<string, int, CheckBox> C = (t, w) => { var c = new CheckBox { Text = t, Left = x, Top = 26, Width = w, Checked = true, ForeColor = ForeColor, BackColor = Color.Transparent }; x += w; Controls.Add(c); return c; };
        cGame = C("Game (haunt.log)", 130); cBot = C("HauntBot", 85); cStatus = C("Status changes", 115); cBridge = C("Bridge to game", 120);
        cPause = C("Pause", 70); cPause.Checked = false;
        cTop = C("Always on top", 115); cTop.Checked = false;
        foreach (var c in new[] { cGame, cBot, cStatus, cBridge }) c.CheckedChanged += (s, e) => Render();
        cPause.CheckedChanged += (s, e) => { if (!cPause.Checked) Render(); };
        cTop.CheckedChanged += (s, e) => TopMost = cTop.Checked;
        Func<string, int, EventHandler, Button> Bt = (t, w, h) =>
        {
            var b = new Button { Text = t, Left = x, Top = 23, Width = w, Height = 24, FlatStyle = FlatStyle.Flat, ForeColor = ForeColor, BackColor = Color.FromArgb(24, 16, 34) };
            b.FlatAppearance.BorderColor = Color.FromArgb(160, 80, 220); b.Click += h; x += w + 6; Controls.Add(b); return b;
        };
        Bt("Clear", 60, (s, e) => { buf.Clear(); Render(); });
        Bt("Copy", 60, (s, e) => { try { if (box.Text.Length > 0) Clipboard.SetText(box.Text); } catch { } });
        Bt("Open folder", 90, (s, e) => { try { System.Diagnostics.Process.Start("explorer.exe", "\"" + Dir + "\""); } catch { } });
        box = new TextBox { Left = 8, Top = 52, Width = 964, Height = 460, Multiline = true, ReadOnly = true, WordWrap = false, ScrollBars = ScrollBars.Both,
                            BackColor = Color.FromArgb(6, 4, 10), ForeColor = Color.FromArgb(110, 220, 170), BorderStyle = BorderStyle.FixedSingle, Font = new Font("Consolas", 9),
                            Anchor = AnchorStyles.Top | AnchorStyles.Bottom | AnchorStyles.Left | AnchorStyles.Right };
        Controls.Add(box);

        lastHide = HauntBot.HideNames;
        Backfill();
        onLine = (src, line, spoiler) => pending.Enqueue(Split(src, line, spoiler));
        HauntBot.LiveLine += onLine;
        tick = new System.Windows.Forms.Timer { Interval = 500 };
        tick.Tick += (s, e) => Poll();
        tick.Start();
        FormClosed += (s, e) => { tick.Stop(); HauntBot.LiveLine -= onLine; };
        Header();
        Render();
    }

    static Entry Split(string src, string line, bool spoiler)
    {
        // "HH:mm:ss text" (both logs) keeps its own time; other lines get the time they were seen
        if (line.Length > 9 && line[2] == ':' && line[5] == ':' && line[8] == ' ') return new Entry { Time = line.Substring(0, 8), Src = src, Text = line.Substring(9), Spoiler = spoiler };
        return new Entry { Time = DateTime.Now.ToString("HH:mm:ss"), Src = src, Text = line, Spoiler = spoiler };
    }

    static bool GameSpoiler(string line)
    {
        string t = line.Length > 9 && line[2] == ':' && line[8] == ' ' ? line.Substring(9) : line;
        if (t.IndexOf("discord:", StringComparison.OrdinalIgnoreCase) >= 0 || t.IndexOf("board-", StringComparison.OrdinalIgnoreCase) >= 0) return true;
        return !GameSafe.IsMatch(t);
    }

    internal static bool BridgeSpoiler(string line) { return !(line.StartsWith("notice ") || line == "panic from=hauntbot"); }

    void Header()
    {
        head.Text = "Live: game log, HauntBot log, status changes, lines sent to the game. Files: " + Dir +
            (HauntBot.HideNames ? "   |   No spoilers ON: friends' scare lines are hidden." : "   |   No spoilers off: everything is shown.");
    }

    // last 100 lines of haunt.log, and of hauntbot.log only with No spoilers off (lines from before 1.9.57 can't be told apart)
    void Backfill()
    {
        try
        {
            string f = Path.Combine(Dir, "haunt.log");
            if (File.Exists(f))
            {
                string[] tail = ReadTail(f, 64 * 1024, out gamePos);
                foreach (string l in tail.Skip(Math.Max(0, tail.Length - 100))) buf.Add(Split("game", l, GameSpoiler(l)));
            }
            else gamePos = 0;
        }
        catch { gamePos = 0; }
        if (!HauntBot.HideNames)
            try
            {
                long dummy;
                string[] tail = ReadTail(Path.Combine(Dir, "hauntbot.log"), 32 * 1024, out dummy);
                foreach (string l in tail.Skip(Math.Max(0, tail.Length - 100))) buf.Add(Split("bot", l, true));
            }
            catch { }
        buf.Sort((a, b) => string.CompareOrdinal(a.Time, b.Time));   // same day: puts the two logs in order
        buf.Add(new Entry { Time = DateTime.Now.ToString("HH:mm:ss"), Src = "live", Text = "---- live from here ----" });
    }

    static string[] ReadTail(string path, int max, out long end)
    {
        using (var fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
        {
            end = fs.Length;
            long start = Math.Max(0, end - max);
            fs.Seek(start, SeekOrigin.Begin);
            var b = new byte[end - start];
            int n = 0; while (n < b.Length) { int r = fs.Read(b, n, b.Length - n); if (r <= 0) break; n += r; }
            var lines = Encoding.UTF8.GetString(b, 0, n).Replace("\r", "").Split('\n').Where(l => l.Length > 0).ToArray();
            return start > 0 && lines.Length > 0 ? lines.Skip(1).ToArray() : lines;   // first line may be cut
        }
    }

    void Poll()
    {
        var add = new List<Entry>();
        Entry q;
        while (pending.TryDequeue(out q)) add.Add(q);
        try { PollGame(add); } catch { }
        try { PollStatus(add); } catch { }
        if (lastHide != HauntBot.HideNames) { lastHide = HauntBot.HideNames; Header(); Render(); }
        if (add.Count == 0) return;
        buf.AddRange(add);
        if (buf.Count > Cap) { buf.RemoveRange(0, buf.Count - Cap + 500); if (!cPause.Checked) Render(); return; }
        if (cPause.Checked) return;
        var sb = new StringBuilder();
        foreach (var e in add) if (Visible(e)) sb.Append(Fmt(e)).Append("\r\n");
        if (sb.Length > 0) box.AppendText(sb.ToString());
    }

    void PollGame(List<Entry> add)
    {
        string f = Path.Combine(Dir, "haunt.log");
        if (!File.Exists(f)) return;
        using (var fs = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
        {
            long len = fs.Length;
            if (gamePos < 0 || len < gamePos) { gamePos = 0; gamePart = ""; add.Add(new Entry { Time = DateTime.Now.ToString("HH:mm:ss"), Src = "live", Text = "haunt.log started again" }); }
            if (len == gamePos) return;
            if (len - gamePos > 256 * 1024) { gamePos = len - 256 * 1024; gamePart = ""; }
            fs.Seek(gamePos, SeekOrigin.Begin);
            var b = new byte[len - gamePos];
            int n = 0; while (n < b.Length) { int r = fs.Read(b, n, b.Length - n); if (r <= 0) break; n += r; }
            gamePos += n;
            string text = gamePart + Encoding.UTF8.GetString(b, 0, n).Replace("\r", "");
            int cut = text.LastIndexOf('\n');
            gamePart = cut < 0 ? text : text.Substring(cut + 1);   // keep a half-written last line for the next tick
            if (cut < 0) return;
            foreach (string l in text.Substring(0, cut).Split('\n')) if (l.Length > 0) add.Add(Split("game", l, GameSpoiler(l)));
        }
    }

    void PollStatus(List<Entry> add)
    {
        string f = Path.Combine(Dir, "haunt_status.txt");
        if (!File.Exists(f)) return;
        DateTime t = File.GetLastWriteTimeUtc(f);
        if (t == statusStamp) return;
        string text;
        using (var fs = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
        using (var r = new StreamReader(fs, Encoding.UTF8)) text = r.ReadToEnd();
        var m = new Dictionary<string, string>();
        foreach (string raw in text.Replace("\r", "").Split('\n'))
        {
            int eq = raw.IndexOf('=');
            if (eq > 0) m[raw.Substring(0, eq)] = raw.Substring(eq + 1);
        }
        if (!m.ContainsKey("version")) return;   // caught mid-write by the game: try again next tick
        statusStamp = t;
        string now = DateTime.Now.ToString("HH:mm:ss");
        if (lastStatus == null)
        {
            var parts = new List<string>();
            foreach (string k in new[] { "version", "enabled", "state", "budget", "budget_max", "held", "gtime", "where", "doing" })
                if (m.ContainsKey(k)) parts.Add(k + "=" + m[k]);
            add.Add(new Entry { Time = now, Src = "status", Text = "now: " + string.Join(", ", parts) });
        }
        else
        {
            var safe = new List<string>(); var spoil = new List<string>();
            foreach (var kv in m)
            {
                if (StatusQuiet.Contains(kv.Key)) continue;
                string old;
                if (lastStatus.TryGetValue(kv.Key, out old) && old == kv.Value) continue;
                string s = kv.Key + ": " + (old == null ? "(new)" : old) + " -> " + kv.Value;
                (StatusSafe.Contains(kv.Key) ? safe : spoil).Add(s);
            }
            foreach (var kv in lastStatus)
                if (!m.ContainsKey(kv.Key) && !StatusQuiet.Contains(kv.Key)) (StatusSafe.Contains(kv.Key) ? safe : spoil).Add(kv.Key + ": removed");
            if (safe.Count > 0) add.Add(new Entry { Time = now, Src = "status", Text = string.Join("   ", safe) });
            if (spoil.Count > 0) add.Add(new Entry { Time = now, Src = "status", Text = string.Join("   ", spoil), Spoiler = true });
        }
        lastStatus = m;
    }

    bool Visible(Entry e)
    {
        if (e.Spoiler && HauntBot.HideNames) return false;
        if (e.Src == "game") return cGame.Checked;
        if (e.Src == "bot") return cBot.Checked;
        if (e.Src == "status") return cStatus.Checked;
        if (e.Src == "bridge") return cBridge.Checked;
        return true;
    }

    static string Fmt(Entry e) { return e.Time + " " + e.Src.PadRight(6) + " " + e.Text; }

    void Render()
    {
        var sb = new StringBuilder();
        foreach (var e in buf) if (Visible(e)) sb.Append(Fmt(e)).Append("\r\n");
        box.Text = sb.ToString();
        box.SelectionStart = box.TextLength;
        box.ScrollToCaret();
    }
}

// "Bug report" button: one text file on the desktop that the player sends to the mod's author. Local only, nothing is
// uploaded. Never reads haunt_discord.txt (the bot token); the Windows user name and anything token-like are masked.
static class BugReport
{
    static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
    static readonly string GameFile = Path.Combine(Dir, "hauntbot_gamedir.txt");   // where the game ran last (for UE4SS.log)

    public static void RememberGame()
    {
        try
        {
            foreach (var p in System.Diagnostics.Process.GetProcessesByName("VotV-Win64-Shipping"))
            {
                string d = Path.GetDirectoryName(p.MainModule.FileName);
                if (!File.Exists(GameFile) || File.ReadAllText(GameFile).Trim() != d) File.WriteAllText(GameFile, d);
                return;
            }
        }
        catch { }
    }

    static string GameDir()
    {
        RememberGame();
        try { return File.ReadAllText(GameFile).Trim(); } catch { return null; }
    }

    // Windows' own "Application Error" entries for the game (what Event Viewer shows), newest first.
    static List<string> Crashes(double hours)
    {
        var list = new List<string>();
        try
        {
            using (var log = new System.Diagnostics.EventLog("Application"))
            {
                var en = log.Entries;
                var since = DateTime.Now.AddHours(-hours);
                for (int i = en.Count - 1; i >= 0 && list.Count < 5; i--)
                {
                    var e = en[i];
                    if (e.TimeGenerated < since) break;
                    if (e.Source == "Application Error" && e.Message.Contains("VotV-Win64-Shipping"))
                        list.Add(e.TimeGenerated.ToString("yyyy-MM-dd HH:mm:ss") + "  " + string.Join(" | ", e.Message.Split('\n').Take(5).Select(l => l.Trim())));
                }
            }
        }
        catch { }
        return list;
    }

    static string[] Lines(string path)
    {
        try
        {
            using (var f = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var r = new StreamReader(f, Encoding.UTF8)) return r.ReadToEnd().Split('\n').Select(l => l.TrimEnd('\r')).ToArray();
        }
        catch { return null; }
    }

    static void Section(StringBuilder sb, string title, IEnumerable<string> lines)
    {
        sb.AppendLine().AppendLine("== " + title);
        if (lines == null) { sb.AppendLine("(not found)"); return; }
        foreach (var l in lines) sb.AppendLine(l);
    }

    static string Mask(string text)
    {
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        if (home.Length > 3) text = text.Replace(home, "%USERPROFILE%");
        string user = Environment.UserName;
        if (user.Length >= 3) text = System.Text.RegularExpressions.Regex.Replace(text, System.Text.RegularExpressions.Regex.Escape(user), "<user>", System.Text.RegularExpressions.RegexOptions.IgnoreCase);
        return System.Text.RegularExpressions.Regex.Replace(text, @"[A-Za-z0-9_-]{23,28}\.[A-Za-z0-9_-]{6,7}\.[A-Za-z0-9_-]{27,40}", "<token removed>");
    }

    public static string Write()
    {
        var sb = new StringBuilder();
        string game = GameDir();
        int bots = 0; bool running = false;
        try { bots = System.Diagnostics.Process.GetProcessesByName("HauntBot").Length; running = System.Diagnostics.Process.GetProcessesByName("VotV-Win64-Shipping").Length > 0; } catch { }
        sb.AppendLine("Haunt bug report, " + DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss"));
        sb.AppendLine("HauntBot " + HauntBot.Version + ", player name '" + HauntBot.PlayerName + "', HauntBot.exe running: " + bots + ", game running now: " + (running ? "yes" : "no"));
        sb.AppendLine("Windows " + Environment.OSVersion.Version + ", .NET " + Environment.Version + ", game folder: " + (game ?? "unknown (start the game once while HauntBot runs)"));
        Section(sb, "Game crashes Windows recorded (last 3 days)", Crashes(72));
        Section(sb, "haunt_status.txt (the game mod's state)", Lines(Path.Combine(Dir, "haunt_status.txt")));
        Section(sb, "haunt_settings.txt", Lines(Path.Combine(Dir, "haunt_settings.txt")));
        var hl = Lines(Path.Combine(Dir, "haunt.log"));
        Section(sb, "haunt.log (last 150 lines)", hl == null ? null : hl.Skip(Math.Max(0, hl.Length - 150)));
        var bl = Lines(Path.Combine(Dir, "hauntbot.log"));
        Section(sb, "hauntbot.log (last 150 lines)", bl == null ? null : bl.Skip(Math.Max(0, bl.Length - 150)));
        var ul = game == null ? null : Lines(Path.Combine(game, "UE4SS.log"));
        var rx = new System.Text.RegularExpressions.Regex(@"(?i)error|panic|exception|fatal|UE4SS - v|Loading mods from|Starting Lua mod|Mod '|Loading mod:");
        Section(sb, "UE4SS.log: version, mods, errors", ul == null ? null : ul.Where(l => rx.IsMatch(l)).Take(200));
        Section(sb, "UE4SS.log (last 40 lines)", ul == null ? null : ul.Skip(Math.Max(0, ul.Length - 40)));
        string file = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Haunt-bugreport-" + DateTime.Now.ToString("yyyyMMdd-HHmm") + ".txt");
        File.WriteAllText(file, Mask(sb.ToString()), Encoding.UTF8);
        return file;
    }

    // At start: a game crash in the last 12 h, or errors in the game mod's log, get one line pointing at the button.
    public static void Hint()
    {
        try
        {
            var c = Crashes(12);
            if (c.Count > 0) { HauntBot.Log("The game crashed at " + c[0].Substring(11, 5) + ". If that keeps happening, press Bug report and send the file it makes."); return; }
            var hl = Lines(Path.Combine(Dir, "haunt.log"));
            if (hl != null && hl.Skip(Math.Max(0, hl.Length - 300)).Any(l => l.Contains(" ERROR") || l.Contains("PANIC"))) HauntBot.Log("The Haunt mod logged an error. If something isn't working, press Bug report and send the file it makes.");
        }
        catch { }
    }
}