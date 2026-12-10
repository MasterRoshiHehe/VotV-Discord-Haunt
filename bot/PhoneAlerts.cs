// HauntBot alerts for the Haunt Companion phone app (1.9.85). Built with HauntBot.cs and PhoneGate.cs (scripts\build-bot.ps1).
// C# 5 (Windows' own csc): no $"", no ?., no out var.
//
// Short notices the app shows as phone notifications. Each comes from data HauntBot already has:
//  online  the player's game started with Haunt on (haunt_status.txt fresh + enabled=1; again only after 10 min away)
//  sale    discounts began on this player (Pick a scare's "cheaper" list goes from none to some; at most every 10 min)
//  team    a fear pot, vote or ritual was opened for this player (by this HauntBot, so it is sent once)
//  reset   a friend's (or a pot's) "Clear all cooldowns" happened in this game
//  full    a haunter's Spook Points reached the cap (status pool_u<id>; while the game is closed: haunt_wallets.txt
//          with the mod's closed-time speed, the same numbers the game will load); only that friend gets it
//  night   the game clock reached 21:00 (VOTV's night; NIGHTFALL.md), or a nightfall spook began (nightfall=fall/pending)
//  cd      the cooldown of a scare YOU sent here is over (only cooldowns of 60 s or more); only you get it
//  mission a bonus mission was posted for this player
// Only while "Phone app" is on and connected. The relay sends each one to the phones of this HauntBot's servers; skip =
// Discord ids that never get it: this PC's player (/haunt-iam, paired phones) and whoever started it themselves.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading;

static partial class HauntBot
{
    internal const int NightFrom = 21, NightTo = 6;   // VOTV: the night skip targets about 21:00, dawn about 06:00
    static bool alPrimed, alGame;
    static DateTime alGameOff = DateTime.MinValue, alSaleAt = DateTime.MinValue;
    static int alSale = -1, alHour = -1;
    static string alNight = null;
    static readonly Dictionary<string, int> alPool = new Dictionary<string, int>();
    class CdWatch { public string Uid, Scare; public DateTime At; public int Max; }
    static readonly List<CdWatch> alCd = new List<CdWatch>();
    static bool alErr;

    internal static Action<string> AlertSink;   // tests (test/t_alerts.cs): gets each alert instead of the relay
    static void PhAlert(string k, string key, string title, string text, string to = null, IEnumerable<string> skip = null)
    {
        if (AlertSink == null && (!PhoneOn || phoneWs == null)) return;
        var sk = new HashSet<string>(skip ?? new string[0]);
        if (to == null) foreach (var u in PlayerUids()) sk.Add(u);
        var o = new Dictionary<string, object> { { "op", "ev" }, { "k", k }, { "key", key }, { "title", title }, { "text", text },
            { "skip", sk.Where(x => !string.IsNullOrEmpty(x) && x.All(char.IsDigit)).ToArray() } };
        if (to != null) o["to"] = to;
        string s = Json.Serialize(o);
        if (AlertSink != null) { AlertSink(s); return; }
        ThreadPool.QueueUserWorkItem(_ => PhoneSendRaw(s));
        LogSpoiler("Phone alert (" + k + "): " + title);
    }
    // Discord ids of this PC's player: "This is me" (/haunt-iam) and the phones paired in this window
    static List<string> PlayerUids()
    {
        var l = KvFile(IamFile, null, null).Keys.Where(IsMe).ToList();
        lock (phoneOwners) l.AddRange(phoneOwners.Keys);
        return l;
    }
    static string Stamp() { return DateTime.UtcNow.ToString("yyyyMMddHHmm", CultureInfo.InvariantCulture); }

    // A scare sent by a friend (FireScare: Discord and app, RunBoard: player board, PotClose: pots) and its answer
    internal static void PhScared(string scare, string uid, string who, string text)
    {
        if (text == null || !text.StartsWith("Done") || (!PhoneOn && AlertSink == null)) return;
        if (scare == "clear_cd")
        {
            lock (alCd) alCd.Clear();   // every cooldown is gone: one "reset" notice instead of many "ready again"
            PhAlert("reset", "rst:" + PlayerId + ":" + Stamp(), "Cooldowns reset on " + Me,
                (string.IsNullOrEmpty(who) ? "A friend" : who) + " used Clear all cooldowns: every scare on " + Me + " is ready right now.", null, uid == null ? null : new[] { uid });
            return;
        }
        if (uid == null || uid.Length < 5 || !uid.All(char.IsDigit)) return;
        lock (alCd)
        {
            alCd.RemoveAll(w => w.Uid == uid && w.Scare == scare);
            alCd.Add(new CdWatch { Uid = uid, Scare = scare, At = DateTime.UtcNow });
        }
    }
    internal static void PhTeam(string key, string title, string text, string starter)
    {
        PhAlert("team", key + ":" + PlayerId, title, text, null, starter == null ? null : new[] { starter });
    }
    internal static void PhMission(string id, string text)
    {
        PhAlert("mission", "mis:" + PlayerId + ":" + id, "Mission for " + Me, text);
    }

    static void PhAlertLoop()
    {
        while (true)
        {
            Thread.Sleep(5000);
            try
            {
                if (PhoneOn && phoneWs != null && running) { PhAlertTick(); alErr = false; }
                else alPrimed = false;   // the first look after (re)connecting only learns the state
            }
            catch (Exception e) { if (!alErr) Log("Phone alerts: " + e.Message); alErr = true; }
        }
    }

    static void PhAlertTick()
    {
        long age;
        var m = ReadStatus(out age);
        var now = DateTime.UtcNow;
        bool prime = !alPrimed;
        alPrimed = true;
        bool game = age <= 15 && m.ContainsKey("enabled") && m["enabled"] == "1";

        // online
        if (game && !alGame && !prime && (now - alGameOff).TotalMinutes >= 10)
            PhAlert("online", "on:" + PlayerId + ":" + Stamp(), Me + " is playing", Me + " started Voices of the Void with Haunt on. Time to haunt them.");
        if (!game && alGame) alGameOff = now;
        alGame = game;

        // discounts
        if (game)
        {
            int sale = SearchHits(null, null, 0, true, Prices(), BoardBasePrices(null), m, age).Count;
            if (sale > 0 && alSale == 0 && !prime && (now - alSaleAt).TotalMinutes >= 10)
            {
                alSaleAt = now;
                PhAlert("sale", "sale:" + PlayerId + ":" + Stamp(), "Discounts on " + Me,
                    sale + " scare" + (sale == 1 ? " is" : "s are") + " cheaper right now. Pick a scare shows them in gold.");
            }
            alSale = sale;
        }
        else alSale = -1;

        // night: the game clock (gtime=Day N, HH:MM) and the nightfall spooks
        int hour = -1;
        string gt;
        if (game && m.TryGetValue("gtime", out gt))
        {
            int c = gt.LastIndexOf(':');
            int h;
            if (c >= 2 && int.TryParse(gt.Substring(c - 2, 2).Trim(), out h)) hour = h;
        }
        Func<int, bool> isNight = h => h >= NightFrom || (h >= 0 && h < NightTo);
        if (hour >= 0 && alHour >= 0 && isNight(hour) && !isNight(alHour) && !prime)
            PhAlert("night", "night:" + PlayerId + ":" + Stamp(), "Night in " + Me + "'s game",
                "It's " + hour.ToString("00") + ":00 at night where " + Me + " is. The dark makes everything scarier.");
        alHour = hour;
        string nf = game && m.ContainsKey("nightfall") ? m["nightfall"] : "idle";
        if (alNight != null && alNight == "idle" && nf != "idle" && !prime)
            PhAlert("night", "nf:" + PlayerId + ":" + Stamp(), "Nightfall on " + Me, "A nightfall spook just started: the day is turning into night in " + Me + "'s game.");
        alNight = game ? nf : null;

        // your scare's cooldown is over
        if (game)
        {
            var told = new List<CdWatch>();
            lock (alCd)
            {
                foreach (var w in alCd.ToList())
                {
                    int left = Num(m, "cd_" + w.Scare, 0);
                    if (left > 0) { w.Max = Math.Max(w.Max, left); continue; }
                    if (w.Max > 0 || (now - w.At).TotalSeconds > 30 || (now - w.At).TotalMinutes > 15) alCd.Remove(w);
                    if (w.Max >= 60) told.Add(w);
                }
            }
            foreach (var w in told)
                PhAlert("cd", "cd:" + PlayerId + ":" + w.Scare + ":" + Stamp(), Label(w.Scare).Replace("POOL: ", "") + " is ready",
                    "Its cooldown in " + Me + "'s game is over. You can send it again.", w.Uid);
        }

        // Spook Points full
        int max = Num(m, "budget_max", 0);
        if (max <= 0) { int g; max = int.TryParse(GameSetting("budget_max") ?? "", out g) ? g : 10; }
        var pools = game ? StatusPools(m) : ClosedPools(max);
        foreach (var kv in pools)
        {
            int was;
            bool known = alPool.TryGetValue(kv.Key, out was);
            alPool[kv.Key] = kv.Value;
            if (known && was < max && kv.Value >= max && !prime)
                PhAlert("full", "full:" + kv.Key + ":" + Stamp(), "Spook Points full: " + max + "/" + max,
                    "Your Spook Points for " + Me + " are full. Spend some, more won't come until you do.", kv.Key);
        }
    }

    // pool_u<Discord id>=<points> in haunt_status.txt (the game's own numbers)
    static Dictionary<string, int> StatusPools(Dictionary<string, string> m)
    {
        var d = new Dictionary<string, int>();
        foreach (var kv in m)
        {
            if (!kv.Key.StartsWith("pool_u")) continue;
            string uid = kv.Key.Substring(6);
            int b;
            if (uid.Length >= 5 && uid.All(char.IsDigit) && int.TryParse(kv.Value, out b)) d[uid] = b;
        }
        return d;
    }
    // While the game is closed: haunt_wallets.txt (u<id>=points next_point_time version day) filled the way the mod
    // will fill it at its next start: normal speed until haunt_lastrun.txt, closed_x times as fast after it.
    static Dictionary<string, int> ClosedPools(int max)
    {
        var d = new Dictionary<string, int>();
        double per = 600, cx = 4;
        double v;
        if (double.TryParse(GameSetting("budget_refill") ?? "", NumberStyles.Float, CultureInfo.InvariantCulture, out v) && v >= 1) per = v;
        if (double.TryParse(GameSetting("closed_x") ?? "", NumberStyles.Float, CultureInfo.InvariantCulture, out v) && v >= 1) cx = v;
        long now = Unix(DateTime.UtcNow), last = 0;
        try { long.TryParse((File.ReadAllLines(Path.Combine(Dir, "haunt_lastrun.txt")).FirstOrDefault() ?? "").Trim(), out last); } catch { }
        string[] lines;
        try { lines = File.ReadAllLines(Path.Combine(Dir, "haunt_wallets.txt")); } catch { return d; }
        foreach (var l in lines)
        {
            if (!l.StartsWith("u")) continue;
            int eq = l.IndexOf('=');
            if (eq < 6) continue;
            string uid = l.Substring(1, eq - 1);
            var f = l.Substring(eq + 1).Split(' ');
            int b; long at;
            if (!uid.All(char.IsDigit) || f.Length < 2 || !int.TryParse(f[0], out b) || !long.TryParse(f[1], out at)) continue;
            if (b < max)
            {
                long from = Math.Max(at, last);
                double secs = Math.Max(0, Math.Min(now, Math.Max(last, at)) - at) + Math.Max(0, now - from) * (last > 0 ? cx : 1);
                b = (int)Math.Min(max, b + Math.Floor(secs / per));
            }
            d[uid] = b;
        }
        return d;
    }
}
