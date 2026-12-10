// Phone alerts (1.9.85, bot/PhoneAlerts.cs). Build /tmp/hb.exe as in docs/SEARCH.md (+ bot/PhoneGate.cs bot/PhoneAlerts.cs),
// then: mcs t_alerts.cs -r:/tmp/hb.exe -r:System.Web.Extensions.dll; mono t_alerts.exe
// Writes a fake haunt_status.txt / haunt_wallets.txt into HauntBot's folder (LocalApplicationData/VotV): run on a test box only.
using System; using System.IO; using System.Reflection; using System.Collections.Generic; using System.Linq;
using System.Web.Script.Serialization;
class T {
  static int fails = 0, passes = 0;
  static void Check(string n, bool c) { if (c) passes++; else { fails++; Console.WriteLine("FAIL " + n); } }
  static Type hb; static BindingFlags F = BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public;
  static List<Dictionary<string, object>> got = new List<Dictionary<string, object>>();
  static string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
  static long Now() { return DateTimeOffset.UtcNow.ToUnixTimeSeconds(); }
  static void Status(string extra, long age = 0) {
    File.WriteAllText(Path.Combine(dir, "haunt_status.txt"), "budget=5\nbudget_max=10\nenabled=1\ntime=" + (Now() - age) + "\n" + extra.Replace("|", "\n") + "\n");
  }
  static List<Dictionary<string, object>> Tick() { got.Clear(); hb.GetMethod("PhAlertTick", F).Invoke(null, null); return got.ToList(); }
  static string Ks(List<Dictionary<string, object>> l) { return string.Join(",", l.Select(x => (string)x["k"])); }
  static void Main() {
    Directory.CreateDirectory(dir);
    var hbAsm = Assembly.LoadFrom("/tmp/hb.exe"); hb = hbAsm.GetType("HauntBot");
    var js = new JavaScriptSerializer();
    hb.GetField("AlertSink", F).SetValue(null, (Action<string>)(s => got.Add((Dictionary<string, object>)js.DeserializeObject(s))));
    File.WriteAllText(Path.Combine(dir, "haunt_settings.txt"), "budget_refill=600\nclosed_x=4\nbudget_max=10\n");
    string basel = "gtime=Day 1, 20:50|nightfall=idle|cost_hunt=8|base_hunt=8|pool_u11111=5|pool_u66666=10";
    Status(basel);
    Check("first look only learns", Tick().Count == 0);
    Check("nothing changed: quiet", Tick().Count == 0);
    Status("gtime=Day 1, 21:02|nightfall=idle|cost_hunt=4|base_hunt=8|pool_u11111=10|pool_u66666=10");
    var a = Tick();
    Check("night + sale + full (" + Ks(a) + ")", Ks(a).Split(',').OrderBy(x => x).SequenceEqual(new[] { "full", "night", "sale" }));
    var full = a.FirstOrDefault(x => (string)x["k"] == "full");
    Check("full goes only to that friend", full != null && (string)full["to"] == "11111");
    Check("already full friend not told again", a.Count(x => (string)x["k"] == "full") == 1);
    Check("night still night: quiet", Tick().Count == 0);
    Status("gtime=Day 1, 21:05|nightfall=fall|cost_hunt=4|base_hunt=8|pool_u11111=10");
    a = Tick();
    Check("nightfall spook (" + Ks(a) + ")", Ks(a) == "night" && ((string)a[0]["title"]).StartsWith("Nightfall"));
    // offline, back within 10 min: quiet; after 10 min: online
    Status("", 100); Tick();
    Status(basel);
    a = Tick();
    Check("back within 10 min: no online alert (" + Ks(a) + ")", !Ks(a).Contains("online"));
    Status("", 100); Tick();
    hb.GetField("alGameOff", F).SetValue(null, DateTime.UtcNow.AddMinutes(-11));
    Status(basel);
    a = Tick();
    Check("online after 10 min away (" + Ks(a) + ")", Ks(a) == "online");
    Check("online goes to everyone (no to)", a.Count == 1 && !a[0].ContainsKey("to"));
    // cooldown over
    var scared = hb.GetMethod("PhScared", F);
    scared.Invoke(null, new object[] { "hunt", "22222", "bob", "Done: hunt." });
    scared.Invoke(null, new object[] { "flicker", "22222", "bob", "Done: flicker." });
    scared.Invoke(null, new object[] { "lurker", "22222", "bob", "Did not happen: no." });
    Status(basel + "|cd_hunt=120|cd_flicker=30");
    Check("cooldown running: quiet", Tick().Count == 0);
    Status(basel);
    a = Tick();
    Check("cooldown over: one alert for the 2-min one only (" + Ks(a) + ")", Ks(a) == "cd" && (string)a[0]["to"] == "22222" && ((string)a[0]["title"]).Contains("ready"));
    Check("told once", Tick().Count == 0);
    // reset: clears the watches, skips who did it
    scared.Invoke(null, new object[] { "hunt", "22222", "bob", "Done: hunt." });
    Status(basel + "|cd_hunt=120"); Tick();
    got.Clear();
    scared.Invoke(null, new object[] { "clear_cd", "33333", "carl", "Done: cleared." });
    Check("reset alert", got.Count == 1 && (string)got[0]["k"] == "reset" && ((object[])got[0]["skip"]).Contains("33333"));
    Status(basel);
    Check("no 'ready again' after a reset", Tick().Count == 0);
    // Spook Points while the game is closed (mod's closed-time speed)
    long now = Now();
    File.WriteAllText(Path.Combine(dir, "haunt_lastrun.txt"), (now - 1500) + "\n");
    File.WriteAllText(Path.Combine(dir, "haunt_wallets.txt"), "# w\nhost=3 " + now + " 1 -\nu44444=5 " + (now - 3000) + " 1 -\nu55555=2 " + (now - 600) + " 1 -\n");
    var cp = (Dictionary<string, int>)hb.GetMethod("ClosedPools", F).Invoke(null, new object[] { 10 });
    Check("closed: only Discord wallets", cp.Keys.All(k => k.All(char.IsDigit)));
    Check("closed: 1500 s normal + 1500 s x4 = 12 points -> capped 10 (" + (cp.ContainsKey("44444") ? cp["44444"] : -1) + ")", cp.ContainsKey("44444") && cp["44444"] == 10);
    Check("closed: 600 s x4 = 4 points -> 6 (" + (cp.ContainsKey("55555") ? cp["55555"] : -1) + ")", cp.ContainsKey("55555") && cp["55555"] == 6);
    Console.WriteLine(passes + " passed, " + fails + " failed");
    Environment.Exit(fails == 0 ? 0 : 1);
  }
}
