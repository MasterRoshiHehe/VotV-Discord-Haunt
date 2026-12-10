# Haunt 1.9.89: PANIC only from the player (F7, HauntBot window, own phone), and PANIC no longer turns Haunt off.
import sys, os
root = sys.argv[1]
def patch(rel, pairs):
    p = os.path.join(root, rel)
    t = open(p, encoding="utf-8").read()
    for old, new in pairs:
        c = t.count(old)
        if c != 1: sys.exit("%s: %d matches for %r" % (rel, c, old[:80]))
        t = t.replace(old, new)
    bak = p + ".pre1989.bak"
    if not os.path.exists(bak): open(bak, "w", encoding="utf-8", newline="").write(open(p, encoding="utf-8").read())
    open(p, "w", encoding="utf-8", newline="").write(t)
    print("patched", rel)

B = "bot/HauntBot.cs"
patch(B, [
 ('internal const string Version = "1.9.88";', 'internal const string Version = "1.9.89";'),
 ('// server), off (nobody). Home servers: their admins have admin powers (scare without the role or cooldown, panel, PANIC,\n    // /haunt-block).',
  '// server), off (nobody). Home servers: their admins have admin powers (scare without the role or cooldown, panel,\n    // /haunt-block). 1.9.89: no PANIC from Discord (user 2026-12-10), only the player presses it.'),
 ('its admins can scare without the role, post the panel, PANIC and block." :', 'its admins can scare without the role, post the panel and block." :'),
 ('public static void Panic() { WriteInbox("panic from=hauntbot"); ClearQueue("PANIC"); Log("PANIC sent: everything stopped and the Haunt mod turned off."); }',
  'public static void Panic() { WriteInbox("panic from=hauntbot"); ClearQueue("PANIC"); Log("PANIC sent: every running and waiting scare stopped. The Haunt mod stays on."); }'),
 ('''        if (line == "panic")
        {
            WriteInbox("panic from=board:" + Safe(from));
            ClearQueue("PANIC");
            Log(from + " pressed PANIC on the player board.");
            return "PANIC: everything stopped and the Haunt mod is off.";
        }''',
  '''        if (line == "panic")   // 1.9.89 (user 2026-12-10): only the player presses PANIC, never another player's board
        {
            Log(from + " tried PANIC from the player board: refused, only the player can press PANIC.");
            return "PANIC is not available to friends. Only the player can press it.";
        }'''),
 ('if (admin) rows.Add(Row(Btn(2, "\\U0001F4CC Post menu button here", Hm("post", tg)), Btn(4, "PANIC", Hm("panic", tg))));',
  'if (admin) rows.Add(Row(Btn(2, "\\U0001F4CC Post menu button here", Hm("post", tg))));   // 1.9.89 PANIC button removed'),
 ('''    static void DoPanic(string id, string tok, string uname, string gid, Dictionary<string, object> card = null)
    {
        WriteInbox("panic from=discord:" + Safe(uname) + Srv(gid));
        ClearQueue("PANIC");
        const string t = "PANIC sent: everything stopped and the Haunt mod is off. The player turns it back on in their Haunt menu.";
        if (card != null) { card["content"] = Tag(t); TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", card } })); }
        else Reply(id, tok, t, true);
        Log(WhoAt(uname, gid) + " pressed PANIC.");
    }''',
  '''    // 1.9.89 (user 2026-12-10, after a server admin's PANIC turned Haunt off): no PANIC from Discord. Old buttons and a
    // left-over /haunt-panic only get this answer; nothing is sent to the game.
    const string NoDiscordPanic = "PANIC is not in Discord any more: only the player can press it (Haunt menu F7 or the HauntBot app).";'''),
 ('''            case "panic":
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can use panic.", tgt); return true; }
                show(Card("**PANIC** stops every scare and sound at once and turns the Haunt mod off" + (tgt != null ? " for " + tgt : "") + ". Sure?",
                    HomeRow(tg, Btn(4, "Yes, PANIC", Hm("panicgo", tg)))));
                return true;
            case "panicgo":
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can use panic.", tgt); return true; }
                if (BlockedFail(id, tok, uid, gid, tgt)) return true;
                DoPanic(id, tok, uname, gid, Card("", HomeRow(tg)));
                return true;''',
  '''            case "panic":
            case "panicgo":   // 1.9.89 buttons on old menu cards
                Fail(id, tok, NoDiscordPanic, tgt);
                return true;'''),
 ('''            new Dictionary<string, object> { { "name", "haunt-panic" }, { "description", "Stop everything and turn the Haunt mod off (admins)" }, { "type", 1 }, { "default_member_permissions", "8" }, { "options", Options(multi ? PlayerOption(false) : null) } },
''', ''),
 ('''            else if (name == "haunt-panic")
            {
                if (!admin) { Fail(id, tok, "Only admins of the player's home server can use panic.", target ?? "everyone"); return; }
                DoPanic(id, tok, uname, gid);
                return;
            }''',
  '''            else if (name == "haunt-panic")   // 1.9.89 not registered any more; a cached old command gets this
            {
                Fail(id, tok, NoDiscordPanic, target ?? "everyone");
                return;
            }'''),
 ('{ "name", "haunt-help" }, { "description", "How haunting works: Spook Points, scares, pots, votes, rituals, PANIC" }',
  '{ "name", "haunt-help" }, { "description", "How haunting works: Spook Points, scares, pots, votes, rituals" }'),
 ('a("\\u2022 /haunt-panic (server admins) or the PANIC button in the app stops every scare and sound at once and turns the Haunt mod off. The player turns it back on in their Haunt menu.");',
  'a("\\u2022 Only the player can press PANIC (Haunt menu F7, the HauntBot app or their phone). It stops every running and waiting scare and sound at once; the Haunt mod stays on.");'),
 ('a("\\u2022 Send an in-game email, cancel your waiting scares, PANIC.");', 'a("\\u2022 Send an in-game email, cancel your waiting scares.");'),
 ('PANIC stops everything.");', 'PANIC stops every running and waiting scare (Haunt stays on).");'),
 ('''        var pb = B(board, "PANIC", 698, 389, 86, Eye, (s, e) =>
        {
            string who = BoardTarget();
            if (who == null) return;
            if (MessageBox.Show("Stop everything and turn the Haunt mod off for " + who + "?", "PANIC", MessageBoxButtons.YesNo) != DialogResult.Yes) return;
            BoardLog("PANIC to " + who + "..." + (boardWaits.Count > 0 ? " (your " + boardWaits.Count + " waiting scares are cancelled)" : ""));
            boardWaits.Clear();
            HauntBot.SendBoard(who, "panic");
        });
        pb.ForeColor = Eye;
''', '        // 1.9.89: no PANIC on the player board (only the player presses PANIC, in the main window)\n'),
 ('Text = "Home = its admins can scare without the role, post the panel, PANIC and block.', 'Text = "Home = its admins can scare without the role, post the panel and block.'),
])
patch("test/t_menu.cs", [
 ('== "1.9.88");', '== "1.9.89");'),
 ('Check("admin row", ids.Contains("pot:hm:panic:") && ids.Contains("pot:hm:post:"));', 'Check("admin row", ids.Contains("pot:hm:post:") && !ids.Contains("pot:hm:panic"));   // 1.9.89 no Discord PANIC'),
 ('ids.Contains("pot:hm:pick:everyone") && ids.Contains("pot:hm:panic:everyone")', 'ids.Contains("pot:hm:pick:everyone") && ids.Contains("pot:hm:post:everyone")'),
])
patch("bot/PhoneGate.cs", [
 ('return done("PANIC pressed: everything stopped and the Haunt mod is off.");', 'return done("PANIC pressed: every running and waiting scare stopped. Haunt stays on.");'),
])
A = "android/app/src/main/java/com/haunt/companion/"
patch(A + "Board.kt", [
 ('    var panicAsk by remember { mutableStateOf(false) }\n', ''),
 ('            HButton("PANIC", C.Eye, Modifier.weight(1f), textColor = C.Eye) { if (vm.selected == null) vm.note("Pick a player first.") else panicAsk = true }\n', ''),
 ('''    if (panicAsk) Confirm("PANIC", "Stop everything and turn the Haunt mod off for " + (vm.targetName() ?: "?") + "?", "PANIC",
        onYes = { panicAsk = false; vm.panic() }, onNo = { panicAsk = false })
''', ''),
])
patch(A + "AppVm.kt", [
 ('''    fun panic() {
        val s = selected ?: run { note("Pick a player first."); return }
        val i = infos[s]
        if (i != null && i.owner) { hostDo(s, "panic"); return }   // your own PC: PANIC like the window's button
        val p = playerOpt() ?: return
        command("haunt-panic", p, "PANIC to " + targetName(), gateFor())
    }
''', '    // 1.9.89: no PANIC for other players (only the player, on the You page for their own PC)\n'),
])
patch(A + "You.kt", [
 ('Confirm("PANIC", "Stop everything and turn the Haunt mod off on your PC?", "PANIC"', 'Confirm("PANIC", "Stop every running and waiting scare on your PC? Haunt stays on.", "PANIC"'),
 ('Dim("Home = its admins can scare without the role, post the panel, PANIC and block.", size = 12)', 'Dim("Home = its admins can scare without the role, post the panel and block.", size = 12)'),
])
M = "mod/Scripts/main.lua"
patch(M, [
 ('local VERSION = "haunt 1.9.88"', 'local VERSION = "haunt 1.9.89"'),
 ('''    restore_all("panic")
    S.enabled = 0; S.random = 0
    save_settings()
    status = "PANIC: everything off"
    log("panic: everything stopped, Haunt mod and random scares turned off")''',
  '''    restore_all("panic")
    -- 1.9.89 (user 2026-12-10): PANIC stops what is running and waiting, it no longer turns Haunt or random scares off
    status = "PANIC: everything stopped"
    log(string.format("panic: every running scare and sound stopped, %d waiting scare(s) dropped; Haunt mod stays on (enabled=%d random=%d)", held, S.enabled, S.random))'''),
 ('''    elseif w[1] == "panic" then if from ~= "inbox" then log("PANIC from " .. from .. via_of(srv)) end; panic()''',
  '''    elseif w[1] == "panic" and (from:match("^discord:") or from:match("^board:")) then   -- 1.9.89 only the player presses PANIC
        log("PANIC from " .. from .. via_of(srv) .. " ignored: only the player can press PANIC")
    elseif w[1] == "panic" then if from ~= "inbox" then log("PANIC from " .. from .. via_of(srv)) end; local n = #HELD.list; HELD.list = {}; panic(n)'''),
 ('elseif m.panic then panic() end', 'elseif m.panic then local n = #HELD.list; HELD.list = {}; panic(n) end'),   # 1.9.89 waiting scares go too (HELD is defined after panic())
 ('local function panic()\n    stress_gen', 'local function panic(held)\n    held = held or 0\n    stress_gen'),
 ('add("top", { panic = true, label = "PANIC: stop and turn everything off" })', 'add("top", { panic = true, label = "PANIC: stop every running scare" })'),
])
