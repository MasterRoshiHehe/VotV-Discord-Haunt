// ---- HAUNT HELP BEGIN (how-to pages, 1.9.35) ----
// How-to pages for haunters (user 2026-12-04): the same text in Discord (/haunt-help, page buttons) and in the window
// ("How to haunt"). Spoiler-free: no scare is described, no heat/stakes. Numbers are read from haunt_settings.txt each
// time a page is shown (economy defaults may change), so nothing here needs editing when a value changes.
static class HauntHelp
{
    public static readonly string[] Titles = { "Start here", "Fear points", "Sending scares", "Teamwork", "Bonuses", "Player and PANIC", "The HauntBot app" };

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
                a("1. Type /haunt-status: is the game on, and how many fear points do you have?");
                a("2. Type /spook, write a word (light, door, steps...) and pick a scare from the list. Its price is shown.");
                a("3. HauntBot answers you (only you): did it happen, and how many points you have left.");
                a("");
                a("**Good to know**");
                a("\u2022 HauntBot's answers are only visible to you, so the player can't read along.");
                a("\u2022 Keep it a surprise: don't tell the player what you sent.");
                a("\u2022 Fewer, well-timed scares are scarier than many. Wait for a quiet moment.");
                a("\u2022 Several players run HauntBot here? Pick who with player: (only players online now). HauntBot remembers your pick.");
                a("\u2022 Pages: Fear points, Sending scares, Teamwork, Bonuses, Player and PANIC, The HauntBot app.");
                break;
            case 1:
                a("Every scare costs **fear points**. You have your own wallet; every friend has their own.");
                a("");
                a("\u2022 Wallet size: **" + N(D("budget_max", 10)) + " points**.");
                a("\u2022 You get **1 point every " + Secs(D("budget_refill", 260)) + "** while the player's game runs" +
                  (D("pause_refill", 2) > 1 ? " (" + N(D("pause_refill", 2)) + "x as fast while they are paused)." : "."));
                a("\u2022 Your wallet stops filling when it is full, so spend now and then instead of saving forever.");
                a("\u2022 Prices: small scares cost 1-2, medium 3-5, big ones 6 or more. Every list shows the price.");
                a("\u2022 You only pay when the scare really happened. Refused or missed = no points used.");
                if (On("sleep_refill")) a("\u2022 When the player sleeps through the night in the game, every wallet gets part of its missing points back.");
                a("\u2022 Check your points any time: /haunt-status.");
                a("");
                a("Points can also come from bonuses (see Bonuses) and teamwork (see Teamwork).");
                break;
            case 2:
                a("**Ways to scare**");
                a("\u2022 /spook: search every scare by name, any price.");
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
                if (On("daily_free")) { a("\u2022 **Daily free scare**: your first scare each real day costs nothing."); any = true; }
                if (On("streak_on")) { a("\u2022 **Streak**: +" + N(D("streak_pts", 3)) + " points on every 3rd day in a row that you haunt."); any = true; }
                if (On("pair_on")) { a("\u2022 **Pair bonus**: you and another friend both land a paid scare within " + Secs(D("pair_s", 30)) + ": +" + N(D("pair_pts", 1)) + " point each."); any = true; }
                if (On("mission_on")) { a("\u2022 **Missions**: now and then HauntBot sets a mission, like \"scare them while they sit at the computer\". The first friend whose scare lands while the player is doing that gets extra points. /haunt-status shows the mission and its time left; with /haunt-notify on you also get a DM."); any = true; }
                if (D("quiet_min", 60) > 0) { a("\u2022 **Quiet time**: when nobody has scared the player for " + N(D("quiet_min", 60)) + " min, wallets can fill " + N(D("quiet_extra", 4)) + " points past the normal size."); any = true; }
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
                a("\u2022 Shows every player who runs HauntBot right now: Haunt on or off, fear points, cooldowns, waiting scares.");
                a("\u2022 Send scares (search box, price lists, random, teases), with a delay if you like.");
                a("\u2022 Send an in-game email, cancel your waiting scares, PANIC.");
                a("\u2022 The board pays from its own fear points, like a Discord friend.");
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
