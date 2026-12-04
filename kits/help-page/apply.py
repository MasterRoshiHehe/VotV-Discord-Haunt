"""Splices the how-to pages (HauntHelp, /haunt-help, "How to haunt" window page) into bot/HauntBot.cs.
Idempotent: run again after HauntBot.cs changed; each piece is found by an anchor line and skipped if already there.
Usage: python apply.py <path to HauntBot.cs>   (writes HauntBot.cs.pre-help.bak once)"""
import os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
path = sys.argv[1]
src = open(path, encoding="utf-8-sig").read()
nl = "\r\n" if "\r\n" in src else "\n"
s = src.replace("\r\n", "\n")
cls = open(os.path.join(here, "help_class.cs"), encoding="utf-8").read().replace("\r\n", "\n").rstrip("\n") + "\n\n"

def once(anchor):
    n = s.count(anchor)
    if n != 1: sys.exit("anchor found %d times (need 1): %s" % (n, anchor[:90]))
    return s.index(anchor)

def insert_before(anchor, text, marker):
    global s
    if marker in s: print("skip (already there):", marker); return
    i = once(anchor); i = s.rfind("\n", 0, i) + 1
    s = s[:i] + text + s[i:]; print("added:", marker)

def insert_after_line(anchor, text, marker):
    global s
    if marker in s: print("skip (already there):", marker); return
    i = once(anchor); j = s.index("\n", i) + 1
    s = s[:j] + text + s[j:]; print("added:", marker)

# 1. the class (replaced as a whole when it is already there, so text edits re-apply)
b, e = "// ---- HAUNT HELP BEGIN", "// ---- HAUNT HELP END ----\n"
if b in s:
    i = s.index(b); j = s.index(e, i) + len(e)
    while s[j:j+1] == "\n": j += 1
    s = s[:i] + cls + s[j:]; print("replaced: HauntHelp class")
else:
    insert_before("class HauntForm : Form", cls, "class HauntHelp")

# 2. the command
insert_before('new Dictionary<string, object> { { "name", "haunt-panel" }',
    '            new Dictionary<string, object> { { "name", "haunt-help" }, { "description", "How haunting works: fear points, scares, pots, votes, rituals, PANIC" }, { "type", 1 },\n'
    '                { "options", Options(new Dictionary<string, object> { { "name", "page" }, { "description", "Which page (empty = Start here)" }, { "type", 3 }, { "required", false }, { "choices", HauntHelp.Choices() } }) } },\n',
    '"name", "haunt-help"')
if "/haunt-panic /haunt-help ready" not in s:
    once('/haunt-panic ready"'); s = s.replace('/haunt-panic ready"', '/haunt-panic /haunt-help ready"'); print("added: /haunt-help in the commands log line")

# 3. answering it (before the role/member checks: anyone may read help, even in DMs)
insert_before('if (type == 3 && (Str(data, "custom_id") ?? "").StartsWith("pot:"))',
    '        // how-to pages (HauntHelp): no role needed. Every HauntBot copy tries to answer; Discord keeps the first.\n'
    '        if (type == 2 && Str(data, "name") == "haunt-help")\n'
    '        {\n'
    '            var hm = HauntHelp.Message(HauntHelp.Page(Opt(data, "page")));\n'
    '            hm["flags"] = 64;\n'
    '            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 4 }, { "data", hm } }));\n'
    '            return;\n'
    '        }\n'
    '        if (type == 3 && (Str(data, "custom_id") ?? "").StartsWith("help:"))\n'
    '        {\n'
    '            TryCallback(id, tok, Json.Serialize(new Dictionary<string, object> { { "type", 7 }, { "data", HauntHelp.Message(HauntHelp.Page(Str(data, "custom_id").Substring(5))) } }));\n'
    '            return;\n'
    '        }\n',
    'StartsWith("help:")')

# 4. window: button on the main window, on the player board, and the page itself
insert_after_line('B(this, "Player board", 680, 508, 104, Purple, (s, e) => ShowBoard(true));',
    '        B(this, "How to haunt", 452, 24, 112, Ecto, (s, e) => ShowHelp(true)).BringToFront();   // HauntHelp pages, same as /haunt-help\n',
    '"How to haunt", 452, 24')
insert_after_line('B(board, "Back", 684, 14, 100, Purple, (s, e) => ShowBoard(false));',
    '        B(board, "How to", 576, 14, 100, Ecto, (s, e) => ShowHelp(true));\n',
    'B(board, "How to", 576, 14')
insert_before('    void ShowBoard(bool on)',
    '    // how-to pages for haunters (HauntHelp): a full-window panel over the main window or the board; Back closes it\n'
    '    Panel help;\n'
    '    TextBox helpText;\n'
    '    readonly List<Button> helpBtns = new List<Button>();\n'
    '    void ShowHelp(bool on)\n'
    '    {\n'
    '        if (help == null) BuildHelp();\n'
    '        help.Visible = on;\n'
    '        if (on) { help.BringToFront(); HelpShow(0); }\n'
    '    }\n'
    '    void BuildHelp()\n'
    '    {\n'
    '        help = new Panel { Left = 0, Top = 0, Width = ClientSize.Width, Height = ClientSize.Height, BackColor = Bg, Visible = false };\n'
    '        Controls.Add(help);\n'
    '        L(help, "How to haunt", 16, 8, 400, 40, Eye, F(20, FontStyle.Bold));\n'
    '        B(help, "Back", 684, 14, 100, Purple, (s, e) => ShowHelp(false));\n'
    '        L(help, "For the friends who haunt you. The same pages are in Discord: /haunt-help", 18, 52, 760, 20, Dim, F(9.5f, FontStyle.Italic));\n'
    '        for (int i = 0; i < HauntHelp.Titles.Length; i++)\n'
    '        {\n'
    '            int k = i;\n'
    '            helpBtns.Add(B(help, HauntHelp.Titles[i], 16, 80 + i * 38, 200, Purple, (s, e) => HelpShow(k)));\n'
    '        }\n'
    '        B(help, "Copy this page", 16, 80 + HauntHelp.Titles.Length * 38 + 12, 200, Line, (s, e) => { try { Clipboard.SetText(helpText.Text); HauntBot.Log("How-to page copied: paste it to your friends."); } catch { } });\n'
    '        helpText = new TextBox { Left = 228, Top = 80, Width = 556, Height = 610, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BackColor = Color.FromArgb(6, 4, 10),\n'
    '                                 ForeColor = CText, BorderStyle = BorderStyle.FixedSingle, Font = F(10.5f, FontStyle.Regular) };\n'
    '        help.Controls.Add(helpText);\n'
    '    }\n'
    '    void HelpShow(int k)\n'
    '    {\n'
    '        helpText.Text = HauntHelp.Plain(k);   // read fresh: the numbers follow haunt_settings.txt\n'
    '        helpText.SelectionStart = 0; helpText.SelectionLength = 0;\n'
    '        for (int i = 0; i < helpBtns.Count; i++) { helpBtns[i].FlatAppearance.BorderColor = i == k ? Eye : Purple; helpBtns[i].ForeColor = i == k ? Eye : CText; }\n'
    '    }\n'
    '\n',
    'void ShowHelp(bool on)')

if s != src.replace("\r\n", "\n"):
    bak = path + ".pre-help.bak"
    if not os.path.exists(bak): open(bak, "w", encoding="utf-8", newline="").write(src)
    open(path, "w", encoding="utf-8", newline="").write(s.replace("\n", nl))
    print("written:", path)
else: print("no change")
