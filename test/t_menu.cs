// HauntBot 1.9.81 /haunt-menu cards. Run: build /tmp/hb.exe (see docs/SEARCH.md, add bot/PhoneGate.cs), then
// mcs t_menu.cs -r:System.Web.Extensions.dll; mono t_menu.exe
using System; using System.Reflection; using System.Collections.Generic; using System.IO; using System.Linq;
class T {
  static int fails = 0, passes = 0;
  static void Check(string n, bool c) { if (c) passes++; else { fails++; Console.WriteLine("FAIL " + n); } }
  static List<string> ids = new List<string>();
  // Discord limits: <=5 rows, <=5 buttons per row or 1 select, custom_id <=100, button label <=80, select <=25 options
  static bool Valid(Dictionary<string, object> card, string what)
  {
    bool ok = true; ids.Clear();
    var rows = (object[])card["components"];
    if (rows.Length > 5) { Console.WriteLine(what + ": rows " + rows.Length); ok = false; }
    if (((string)card["content"] ?? "").Length > 2000) { Console.WriteLine(what + ": too long"); ok = false; }
    foreach (Dictionary<string, object> r in rows)
    {
      var cs = (object[])r["components"];
      if (cs.Length == 0 || cs.Length > 5) { Console.WriteLine(what + ": row size " + cs.Length); ok = false; }
      foreach (Dictionary<string, object> c in cs)
      {
        int t = (int)c["type"];
        if (t != 2 && cs.Length > 1) { Console.WriteLine(what + ": select not alone"); ok = false; }
        string cid = (string)c["custom_id"];
        if (cid.Length > 100) { Console.WriteLine(what + ": cid long"); ok = false; }
        if (ids.Contains(cid)) { Console.WriteLine(what + ": dup cid " + cid); ok = false; }
        ids.Add(cid);
        if (t == 2 && ((string)c["label"]).Length > 80) { Console.WriteLine(what + ": label long"); ok = false; }
        if (t == 3)
        {
          var o = (object[])c["options"];
          if (o.Length == 0 || o.Length > 25) { Console.WriteLine(what + ": options " + o.Length); ok = false; }
          if (o.Cast<Dictionary<string, object>>().Select(x => (string)x["value"]).Distinct().Count() != o.Length) { Console.WriteLine(what + ": dup values"); ok = false; }
          if (o.Cast<Dictionary<string, object>>().Any(x => ((string)x["label"]).Length > 100 || (x.ContainsKey("description") && ((string)x["description"]).Length > 100))) { Console.WriteLine(what + ": option text long"); ok = false; }
          if (c.ContainsKey("max_values") && (int)c["max_values"] > o.Length) { Console.WriteLine(what + ": max_values"); ok = false; }
        }
      }
    }
    return ok;
  }
  static void Main() {
    var a = Assembly.LoadFrom("/tmp/hb.exe");
    var hb = a.GetType("HauntBot");
    BindingFlags F = BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public;
    Func<string, object[], object> Call = (m, args) => hb.GetMethod(m, F).Invoke(null, args);
    Func<string, object[], Dictionary<string, object>> Cd = (m, args) => (Dictionary<string, object>)Call(m, args);
    string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
    Directory.CreateDirectory(dir);
    string st = Path.Combine(dir, "haunt_status.txt");
    long now = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds;
    Check("version", (string)hb.GetField("Version", F).GetValue(null) == "1.9.89");
    // offline
    File.Delete(st);
    var h = Cd("MenuHome", new object[] { null, "42", false, null });
    Check("home offline note", ((string)h["content"]).Contains("not running"));
    Check("home valid", Valid(h, "home"));
    Check("home has pick", ids.Contains("pot:hm:pick:") && ids.Contains("pot:hm:disc:") && ids.Contains("pot:hm:stat:") && ids.Contains("pot:hm:team:") && ids.Contains("pot:hm:help:") && ids.Contains("pot:hm:iam:") && ids.Contains("pot:hm:send:") && ids.Contains("pot:hm:mail:") && ids.Contains("pot:hm:blk:"));
    Check("no admin row", !ids.Contains("pot:hm:panic:") && !ids.Contains("pot:hm:post:"));
    h = Cd("MenuHome", new object[] { null, "42", true, null });
    Valid(h, "home admin");
    Check("admin row", ids.Contains("pot:hm:post:") && !ids.Contains("pot:hm:panic"));   // 1.9.89 no Discord PANIC
    // multi: player list, target carried in every id
    hb.GetField("Multi", F).SetValue(null, true);
    h = Cd("MenuHome", new object[] { "everyone", "42", true, null });
    Check("multi valid", Valid(h, "home multi"));
    Check("multi player list", ids.Contains("pot:hm:who:"));
    Check("multi target ids", ids.Contains("pot:hm:pick:everyone") && ids.Contains("pot:hm:post:everyone"));
    hb.GetField("Multi", F).SetValue(null, false);
    // live: points, discounts, mission
    File.WriteAllText(st, "time=" + now + "\nenabled=1\nbudget_max=10\npool_u42=7\nprice_rule=4 50 75\ncost_mannequin=3\nbase_mannequin=7\ncost_knock=1\nbase_knock=1\nmission=x|" + (now + 300) + "|2|sit|sit at the computer\nmission_free=4\n");
    h = Cd("MenuHome", new object[] { null, "42", false, null });
    string c = (string)h["content"];
    Check("home points", c.Contains("7/10"));
    Check("home discounts", c.Contains("cheaper right now"));
    Check("home mission", c.Contains("Mission: scare them while they sit at the computer"));
    // status, send options
    var s = Cd("MenuStatus", new object[] { null, "42", null });
    Check("status valid", Valid(s, "status") && ids.Contains("pot:hm:home:") && ids.Contains("pot:hm:cncl:"));
    Check("status text", ((string)s["content"]).Contains("Your Spook Points 7/10"));
    Check("send none", (string)Call("MenuSendText", new object[] { "42" }) == "");
    Call("MenuSendSet", new object[] { "42", 60, 1 });
    var so = (string)Call("MenuSendText", new object[] { "42" });
    Check("send text", so.Contains("after 1 min") && so.Contains("skip cooldowns"));
    var sc = Cd("MenuSendCard", new object[] { null, "42" });
    Check("send card valid", Valid(sc, "send") && ids.Contains("pot:hm:dly:") && ids.Contains("pot:hm:skp:") && ids.Contains("pot:hm:home:"));
    var dsel = (Dictionary<string, object>)((object[])((Dictionary<string, object>)((object[])sc["components"])[0])["components"])[0];
    Check("delay default", ((object[])dsel["options"]).Cast<Dictionary<string, object>>().Any(o => (string)o["value"] == "60" && (bool)o["default"]));
    var card = Cd("SearchCard", new object[] { "mannequin", null, 0, false, null, "42" });
    Check("search shows send options", ((string)card["content"]).Contains("after 1 min"));
    Check("search card valid + home", Valid(card, "search") && ids.Contains("pot:hm:home:"));
    Call("MenuSendSet", new object[] { "42", 0, 0 });
    Check("send cleared", (string)Call("MenuSendText", new object[] { "42" }) == "");
    card = Cd("SearchCard", new object[] { "mannequin", null, 0, false, null, "42" });
    Check("search hint", ((string)card["content"]).Contains("Send options in /haunt."));
    var dc = Cd("DiscountCard", new object[] { null, "42" });
    Check("discount valid + home", Valid(dc, "disc") && ids.Contains("pot:hm:home:"));
    // teamwork
    var pl = (List<string[]>)Call("MenuPotList", new object[] { false });
    var pooled = (string[])hb.GetField("Pooled", F).GetValue(null);
    Check("pot list 25", pl.Count > 0 && pl.Count <= 25);
    Check("pot list pooled first", pooled.Contains(pl[0][0]));
    var vl = (List<string[]>)Call("MenuPotList", new object[] { true });
    Check("vote no pooled", vl.Count >= 2 && !vl.Any(x => pooled.Contains(x[0])));
    var nopot = (string[])hb.GetField("NoPot", F).GetValue(null);
    Check("no NoPot", !pl.Concat(vl).Any(x => nopot.Contains(x[0])));
    var tm = Cd("MenuTeam", new object[] { null, "42", null });
    Check("team valid", Valid(tm, "team") && ids.Contains("pot:hm:pot:") && ids.Contains("pot:hm:vote:") && ids.Contains("pot:hm:rit:") && ids.Contains("pot:hm:ntf1:"));
    Check("team empty", ((string)tm["content"]).Contains("No pot or vote is open"));
    // how-to
    var hp = Cd("MenuHelp", new object[] { 2, "" });
    Check("help valid", Valid(hp, "help") && ids.Contains("pot:hm:hlp:") && ids.Contains("pot:hm:home:"));
    Check("help embed", ((object[])hp["embeds"]).Length == 1);
    // blocks
    var bk = Cd("MenuBlocks", new object[] { null, "", true, null });
    Check("blocks valid", Valid(bk, "blocks") && ids.Contains("pot:hm:ubk:") && ids.Contains("pot:hm:gbk:"));
    bk = Cd("MenuBlocks", new object[] { null, "", false, null });
    Check("blocks refused", ((string)bk["content"]).Contains("Only the player"));
    // email pop-up
    var mm = Cd("MailModal", new object[] { "" });
    Check("mail modal", (string)mm["custom_id"] == "pot:hm:mails:" && ((object[])mm["components"]).Length == 3);
    File.Delete(st);
    Console.WriteLine("RESULT: " + passes + " passed, " + fails + " failed");
  }
}
