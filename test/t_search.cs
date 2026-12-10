// HauntBot 1.9.78 /haunt-search and /discounts. Run: compile HauntBot.cs with mono mcs (+ WPF stub, see docs/SEARCH.md) to /tmp/hb.exe, then mcs t_search.cs -r:System.Web.Extensions.dll; mono t_search.exe
using System; using System.Reflection; using System.Collections.Generic; using System.IO; using System.Linq; using System.Web.Script.Serialization;
class T {
  static int fails = 0, passes = 0;
  static void Check(string n, bool c) { if (c) passes++; else { fails++; Console.WriteLine("FAIL " + n); } }
  static object RS(Type hb) { var args = new object[] { 0L }; return hb.GetMethod("ReadStatus", BindingFlags.Static | BindingFlags.NonPublic).Invoke(null, args); }
  static void Main() {
    var a = Assembly.LoadFrom("/tmp/hb.exe");
    var hb = a.GetType("HauntBot");
    BindingFlags F = BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public;
    Func<string, object[], object> Call = (m, args) => hb.GetMethod(m, F).Invoke(null, args);
    string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
    Directory.CreateDirectory(dir);
    string st = Path.Combine(dir, "haunt_status.txt");
    long now = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds;
    // themes
    Check("theme lights", (bool)Call("InTheme", new object[] { "lights", "flicker", "Lights flicker" }));
    Check("theme sikke creature", (bool)Call("InTheme", new object[] { "creatures", "sk_peek", "Something" }));
    Check("theme miss", !(bool)Call("InTheme", new object[] { "lights", "knock", "Knock on a door" }));
    Check("theme none = all", (bool)Call("InTheme", new object[] { null, "knock", "Knock" }));
    // game not running: normal prices, no discounts
    File.Delete(st);
    var card = (Dictionary<string, object>)Call("SearchCard", new object[] { "door", null, 0, false, null, null });
    string c = (string)card["content"];
    Check("offline note", c.Contains("not running"));
    Check("door found", c.Contains("**") && c.ToLower().Contains("door"));
    var comps = (object[])card["components"];
    Check("4 rows", comps.Length == 4);
    var prc = (Dictionary<string, object>)((object[])((Dictionary<string, object>)comps[1])["components"])[0];
    Check("price list 2nd row", (string)prc["custom_id"] == "pot:hm:prc:" && (string)prc["placeholder"] == "Browse by price");
    var sel = (Dictionary<string, object>)((object[])((Dictionary<string, object>)comps[0])["components"])[0];
    Check("pick list cid", (string)sel["custom_id"] == "fxs:");
    var opts = (object[])sel["options"];
    Check("<=25 options", opts.Length > 0 && opts.Length <= 25);
    Check("labels <=100", opts.All(o => ((string)((Dictionary<string, object>)o)["label"]).Length <= 100 && ((string)((Dictionary<string, object>)o)["description"]).Length <= 100));
    Check("no pool-only", !opts.Any(o => (string)((Dictionary<string, object>)o)["value"] == "lockdown"));
    var dc = (Dictionary<string, object>)Call("DiscountCard", new object[] { null, "1" });
    Check("discounts offline", ((string)dc["content"]).Contains("not running"));
    // game running: knock base 1 -> 1, mannequin base 7 -> 3 (half + calm), night shift, cooldown on flicker
    File.WriteAllText(st, "time=" + now + "\nenabled=1\nprice_rule=4 50 75\nheat_price=75\nheat_band=calm\nheat=5\ncost_knock=1\nbase_knock=1\ncost_mannequin=3\nbase_mannequin=7\ncost_flicker=2\nbase_flicker=2\ncd_flicker=125\nnightshift=" + (now + 120) + "|1\n");
    var hits = (System.Collections.IList)Call("SearchHits", new object[] { null, null, 0, true, Call("Prices", new object[0]), Call("BoardBasePrices", new object[] { null }), RS(hb), 0L });
    Check("sale only has mannequin", hits.Count >= 1 && hits.Cast<object>().Any(h => (string)h.GetType().GetField("Id").GetValue(h) == "mannequin"));
    Check("sale only no knock", !hits.Cast<object>().Any(h => (string)h.GetType().GetField("Id").GetValue(h) == "knock"));
    card = (Dictionary<string, object>)Call("SearchCard", new object[] { "mannequin", null, 0, false, null, null });
    c = (string)card["content"];
    Check("price + discount shown", c.Contains("3 pts (was 7, 57% cheaper!)"));
    card = (Dictionary<string, object>)Call("SearchCard", new object[] { null, "lights", 2, false, null, null });
    c = (string)card["content"];
    Check("cooldown shown", c.Contains("cooldown 2 min"));
    Check("max price filters", !c.Contains("(was 7"));
    dc = (Dictionary<string, object>)Call("DiscountCard", new object[] { null, "1" });
    c = (string)dc["content"];
    Check("rule line", c.Contains("above 4 pts costs 50% less"));
    Check("calm line", c.Contains("75% of its price (25% off)"));
    Check("night shift line", c.Contains("Night shift: every scare costs 1 less"));
    Check("list mannequin", c.Contains("3 pts (was 7"));
    Check("under 2000", c.Length < 2000);
    var btns = (object[])((Dictionary<string, object>)((object[])dc["components"]).Last())["components"];
    Check("discount card back button", (string)((Dictionary<string, object>)btns[1])["custom_id"] == "hsa:");
    // modal answers, both shapes
    var js = new JavaScriptSerializer();
    var v1 = (Dictionary<string, string>)Call("ModalValues", new object[] { js.DeserializeObject("[{\"type\":18,\"component\":{\"type\":4,\"custom_id\":\"q\",\"value\":\"door\"}},{\"type\":18,\"component\":{\"type\":4,\"custom_id\":\"max\",\"value\":\"3\"}}]"), null });
    Check("modal label shape", v1["q"] == "door" && v1["max"] == "3");
    var v2 = (Dictionary<string, string>)Call("ModalValues", new object[] { js.DeserializeObject("[{\"type\":1,\"components\":[{\"type\":4,\"custom_id\":\"q\",\"value\":\"light\"}]}]"), null });
    Check("modal row shape", v2["q"] == "light");
    var modal = (Dictionary<string, object>)Call("SearchModal", new object[] { "Bob" });
    Check("modal cid", (string)modal["custom_id"] == "hsm:Bob");
    Check("json ok", js.Serialize(modal).Length > 0 && js.Serialize(dc).Length > 0);
    // 1.9.88 price list: All prices first, then cheapest up, Random scare last; picking a price shows only that price
    card = (Dictionary<string, object>)Call("SearchCardAt", new object[] { null, null, 0, false, null, null, 3 });
    c = (string)card["content"];
    var crow = (object[])card["components"];
    var po = ((object[])((Dictionary<string, object>)((object[])((Dictionary<string, object>)crow[1])["components"])[0])["options"]).Cast<Dictionary<string, object>>().ToList();
    Check("tier first All", ((string)po[0]["label"]).StartsWith("All prices  (") && (string)po[0]["value"] == "all");
    Check("tier last Random", (string)po.Last()["label"] == "Random scare" && (string)po.Last()["value"] == "random");
    var nums = po.Skip(1).Take(po.Count - 2).Select(o => int.Parse((string)o["value"])).ToList();
    Check("tiers ascending", nums.SequenceEqual(nums.OrderBy(x => x)) && nums.Count >= 5);
    Check("tier 3 selected", po.Any(o => (string)o["value"] == "3" && (bool)o["default"]) && po.Count(o => (bool)o["default"]) == 1);
    Check("tier counts sum", int.Parse(((string)po[0]["label"]).Split('(')[1].TrimEnd(')')) == po.Skip(1).Take(po.Count - 2).Sum(o => int.Parse(((string)o["label"]).Split('(')[1].TrimEnd(')'))));
    Check("tier 3 header", c.Contains("for 3 points"));
    Check("tier 3 has mannequin", c.Contains("3 pts (was 7, 57% cheaper!)"));
    Check("tier 3 no 1pt", !c.Contains(": 1 pt\n") && !c.Contains(": 2 pts"));
    var tp = (object[])((Dictionary<string, object>)((object[])((Dictionary<string, object>)crow[0])["components"])[0])["options"];
    Check("tier 3 picks all 3 pts", tp.Length > 0 && tp.All(o => ((string)((Dictionary<string, object>)o)["description"]).StartsWith("3 pts")));
    card = (Dictionary<string, object>)Call("SearchCardAt", new object[] { null, null, 0, false, null, null, int.MaxValue });
    tp = (object[])((Dictionary<string, object>)((object[])((Dictionary<string, object>)((object[])card["components"])[0])["components"])[0])["options"];
    Check("random tier", tp.Length == 1 && (string)((Dictionary<string, object>)tp[0])["value"] == "random");
    Check("tier names", (string)Call("PriceTierName", new object[] { 1 }) == "1 point" && (string)Call("PriceTierName", new object[] { -1 }) == "Teases / other");
    Check("json tier", js.Serialize(card).Length > 0);
    File.Delete(st);
    Console.WriteLine("RESULT: " + passes + " passed, " + fails + " failed");
  }
}
