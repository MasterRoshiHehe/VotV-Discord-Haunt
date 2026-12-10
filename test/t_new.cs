// NEW tag (1.9.84, docs/NEW-SPOOKS.md). Build /tmp/hb.exe as in docs/SEARCH.md (+ bot/PhoneGate.cs), then: mcs t_new.cs -r:/tmp/hb.exe; mono t_new.exe
using System; using System.Reflection; using System.Collections.Generic; using System.Linq;
class T {
  static int fails = 0, passes = 0;
  static void Check(string n, bool c) { if (c) passes++; else { fails++; Console.WriteLine("FAIL " + n); } }
  static void Main() {
    var hb = Assembly.LoadFrom("/tmp/hb.exe").GetType("HauntBot");
    BindingFlags F = BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public;
    var news = (Dictionary<string, string>)hb.GetField("NewSpooks", F).GetValue(null);
    var scares = (string[][])hb.GetField("Scares", F).GetValue(null);
    var cur = new Version((string)hb.GetField("Version", F).GetValue(null));
    Check("list not empty", news.Count > 0);
    foreach (var kv in news) {
      Check(kv.Key + " is a scare", scares.Any(s => s[0] == kv.Key));
      Version v; Check(kv.Key + " version parses", Version.TryParse(kv.Value, out v));
      Check(kv.Key + " version <= build", v != null && v <= cur);
    }
    Func<string, object[], object> Call = (m, a) => hb.GetMethod(m, F).Invoke(null, a);
    string id = news.Keys.First();
    Check("IsNew", (bool)Call("IsNew", new object[] { id }));
    Check("not new", !(bool)Call("IsNew", new object[] { "door" }) || news.ContainsKey("door"));
    Check("IsNew null", !(bool)Call("IsNew", new object[] { null }));
    Check("DName new", (string)Call("DName", new object[] { id, "X" }) == "\U0001F7E8 *NEW* X");
    Check("DName old", (string)Call("DName", new object[] { "door", "X" }) == "X");
    Check("Md escaped", (string)hb.GetField("NewMarkMd", F).GetValue(null) == "\U0001F7E8 **\\*NEW\\*** ");
    Console.WriteLine(passes + " passed, " + fails + " failed");
    Environment.Exit(fails == 0 ? 0 : 1);
  }
}
