# Adds the phone gate hooks to bot/HauntBot.cs (idempotent). Usage: python apply_hauntbot.py <path to HauntBot.cs>
import sys
p = sys.argv[1]
raw = open(p, encoding="utf-8", newline="").read()
crlf = "\r\n" in raw
s = raw.replace("\r\n", "\n")
orig = s
if "\nstatic partial class HauntBot\n" not in s:
    assert s.count("\nstatic class HauntBot\n") == 1, "class line not found"
    s = s.replace("\nstatic class HauntBot\n", "\nstatic partial class HauntBot\n")
hook = "        if (PhoneUrl(url)) return PhRoute(method, url, body);"
if hook not in s:
    old = "    static string Http(string method, string url, string body, bool auth)\n    {\n"
    assert s.count(old) == 1, "Http() not found"
    s = s.replace(old, old + hook + "   // phone app requests answer through the relay (PhoneGate.cs)\n")
if "PhoneForm.ShowFor(this)" not in s:
    old = '        B(this, "Servers and blocks", 572, 376, 212, Purple, (s, e) => ShowServers());   // 1.9.67'
    assert s.count(old) == 1, "Servers and blocks button not found"
    s = s.replace(old, '        B(this, "Servers and blocks", 572, 376, 140, Purple, (s, e) => ShowServers());   // 1.9.67\n'
                       '        B(this, "Phone app", 716, 376, 68, Ecto, (s, e) => PhoneForm.ShowFor(this));   // Haunt Companion link (PhoneGate.cs)\n'
                       '        HauntBot.PhoneBoot();')
if s != orig:
    open(p + ".pre-phone.bak", "w", encoding="utf-8", newline="").write(raw)
    open(p, "w", encoding="utf-8", newline="").write(s.replace("\n", "\r\n") if crlf else s)
    print("patched", p)
else:
    print("already patched", p)
