import sys, io
p = sys.argv[1]
s = io.open(p, encoding="utf-8", newline="").read()
def rep(old, new, n=1):
    global s
    c = s.count(old)
    if c != n:
        sys.exit("expected %d x %r, found %d" % (n, old[:90], c))
    s = s.replace(old, new)
NL = "\r\n" if "\r\n" in s else "\n"
def L(t): return t.replace("\n", NL)

rep('internal const string Version = "1.9.35";', 'internal const string Version = "1.9.36";')

# help pages (how-to thread's requests + economy change)
rep('a("Every scare costs **fear points**. You have your own wallet; every friend has their own.");',
    'a("Every scare costs **Spook Points**. You have your own wallet. It is the same for every player you haunt, and it keeps its points when the game restarts.");')
i = s.index('a("\\u2022 You get **1 point every " + Secs(D("budget_refill", 260))')
j = s.index(';', s.index('"x as fast while they are paused).', i)) + 1
s = s[:i] + 'a("\\u2022 You get **1 point every " + Secs(D("budget_refill", 600)) + "**, also while nobody plays.");' + s[j:]
rep('every wallet gets part of its missing points back.', 'every friend who scared them that session gets half of their missing points back.')
rep('**Daily free scare**: your first scare each real day costs nothing.");',
    '**Daily free scare**: your first scare each real day costs nothing (scares up to " + N(D("daily_free_max", 4)) + " points).");')
i = s.index('if (D("quiet_min", 60) > 0) {')
j = s.index(NL, i) + len(NL)
k = s.rindex(NL, 0, i) + len(NL)
s = s[:k] + s[j:]

# wording that the generic pass would get wrong
rep('"Is the game running, and how much fear budget is left"', '"Is the game running, and how many Spook Points are left"')
rep('The fear budget is checked when it happens.', 'Spook Points are checked when it happens.')
rep('The fear budget is checked when it plays.', 'Spook Points are checked when it plays.')
rep('" Your fear budget now "', '" Your Spook Points now "')
rep('ans.IndexOf(" Your fear budget now")', 'ans.IndexOf(" Your Spook Points now")')
rep('" Your fear budget "', '" Your Spook Points "')
rep('" Fear budget (random scares, menu) "', '" Spook Points (random scares, menu) "')
rep('"Your fear budget here: "', '"Your Spook Points here: "')
rep('"   Fear budget "', '"   Spook Points "')
for a, b in (("fear budget points", "Spook Points"), ("fear budget", "Spook Points"), ("Fear budget", "Spook Points"),
             ("fear points", "Spook Points"), ("Fear points", "Spook Points"), ("fear point", "Spook Point")):
    s = s.replace(a, b)

# wallet sync through #haunt-bus
rep(L('''                else if (c.StartsWith("HB1 cmd ") || c.StartsWith("HB1 res ")) try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { }'''),
    L('''                else if (c.StartsWith("HB1 wal "))   // 1.9.36 Spook Points wallets: reuse this PC's message, take newer wallets
                {
                    if (WalPid(c) == PlayerId) { if (walMsgId == null) walMsgId = mid; else try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { } }
                    else OnWallets(c);
                }
                else if (c.StartsWith("HB1 cmd ") || c.StartsWith("HB1 res ")) try { Http("DELETE", BusUrl("/" + mid), null, true); } catch { }'''))
rep('            if (running) try { Publish(); busErrLogged = false; }', '            if (running) try { Publish(); PublishWallets(); busErrLogged = false; }')
rep('''        if (c.StartsWith("HB1 st ")) { var r = ParseStatus(c); if (r != null) { r.MsgId = mid; BoardPut(r); } return; }''',
    '''        if (c.StartsWith("HB1 st ")) { var r = ParseStatus(c); if (r != null) { r.MsgId = mid; BoardPut(r); } return; }''' + NL +
    '''        if (c.StartsWith("HB1 wal ")) { try { OnWallets(c); } catch (Exception e) { Log("Spook Points: " + e.Message); } return; }''')
rep('    static Remote ParseStatus(string c)', L('''    // ---------------------------------------------------------------- Spook Points wallets (1.9.36)
    // One wallet per haunter for every player (user 2026-12-04). The game mod keeps the wallets in haunt_wallets.txt
    // (key=points next_point_time version day). Each copy posts them in ONE "HB1 wal <player_id>" message in #haunt-bus
    // when they change; a copy that sees a newer version (higher v) of a wallet writes "wallet <key> ..." into its
    // game's inbox, and the mod takes it. The player's own "host" wallet is never shared.
    static string walMsgId, walLast;
    static readonly Dictionary<string, long> walSent = new Dictionary<string, long>();
    static Dictionary<string, string[]> ReadWallets(string text)
    {
        var d = new Dictionary<string, string[]>();
        foreach (string raw in text.Split('\\n'))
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
    static string WalPid(string c) { int nl = c.IndexOf('\\n'); string h = nl < 0 ? c : c.Substring(0, nl); return h.Length > 8 ? h.Substring(8).Trim() : ""; }
    static void PublishWallets()
    {
        var w = LocalWallets();
        if (w.Count == 0) return;
        var sb = new StringBuilder("HB1 wal " + PlayerId + "\\n");
        foreach (var kv in w.OrderByDescending(kv => long.Parse(kv.Value[2])))
        {
            string l = kv.Key + "=" + string.Join(" ", kv.Value) + "\\n";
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

    static Remote ParseStatus(string c)'''))

io.open(p, "w", encoding="utf-8", newline="").write(s)
left = [l.strip()[:170] for l in s.splitlines() if "fear" in l.lower()]
print("patched; lines still saying fear:", len(left))
for l in left: print("  ", l)
print("pause_refill", s.count("pause_refill"), "quiet_", s.count("quiet_min"))
