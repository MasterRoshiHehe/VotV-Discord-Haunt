// HauntBot 1.9.66-1.9.68 server name, blocks and server modes. Run: build with mono mcs (see docs/SERVER-NAME-LOG.md), then mcs t_bot.cs; mono t_bot.exe (needs /tmp/hb.exe)
using System; using System.Reflection; using System.Collections.Generic; using System.IO;
class T {
  static int fails = 0, passes = 0;
  static void Check(string n, bool c) { if (c) passes++; else { fails++; Console.WriteLine("FAIL " + n); } }
  static void Main() {
    var a = Assembly.LoadFrom("/tmp/hb.exe");
    var hb = a.GetType("HauntBot");
    BindingFlags F = BindingFlags.Static | BindingFlags.NonPublic | BindingFlags.Public;
    Func<string, object[], object> Call = (m, args) => hb.GetMethod(m, F).Invoke(null, args);
    string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "VotV");
    Directory.CreateDirectory(dir);
    foreach (var f in new[] { "haunt_blocked.txt", "haunt_servers.txt", "haunt_inbox.txt" }) File.Delete(Path.Combine(dir, f));
    var names = (Dictionary<string, string>)hb.GetField("guildNames", F).GetValue(null);
    names["999"] = "Big Server"; names["555"] = "Small";
    // server name helpers
    Check("GName", (string)Call("GName", new object[] { "999" }) == "Big Server");
    Check("GName unknown", (string)Call("GName", new object[] { "1" }) == "a server");
    Check("Srv", (string)Call("Srv", new object[] { "999" }) == " srv=999:Big_Server");
    Check("Srv null", (string)Call("Srv", new object[] { null }) == "");
    // blocks
    Check("not blocked", !(bool)Call("IsBlocked", new object[] { "111", "999" }));
    Call("Block", new object[] { "u111", "Bob" });
    Check("user blocked any server", (bool)Call("IsBlocked", new object[] { "111", "555" }));
    Check("other user ok", !(bool)Call("IsBlocked", new object[] { "222", "999" }));
    Check("drop sent", File.ReadAllText(Path.Combine(dir, "haunt_inbox.txt")).Contains("drop u111"));
    Call("Block", new object[] { "g999", "Big Server" });
    Check("server blocked", (bool)Call("IsBlocked", new object[] { "222", "999" }));
    Check("refusal text", (string)Call("Refusal", new object[] { "222", "999" }) == "You can't haunt this player.");
    Call("Unblock", new object[] { "g999" });
    Check("server unblocked", !(bool)Call("IsBlocked", new object[] { "222", "999" }));
    Check("block list", ((System.Collections.IList)Call("BlockList", new object[0])).Count == 1);
    // modes
    var member = new Dictionary<string, object> { { "roles", new object[0] }, { "permissions", "8" } };
    Check("default friends", (string)Call("ServerMode", new object[] { "999" }) == "friends");
    Check("friends needs role", !(bool)Call("MayRole", new object[] { member, "999" }));
    Call("SetServerMode", new object[] { "999", "open" });
    Check("open no role", (bool)Call("MayRole", new object[] { member, "999" }));
    Call("SetServerMode", new object[] { "999", "off" });
    Check("off refused", (string)Call("Refusal", new object[] { "222", "999" }) != null);
    Check("off drop sent", File.ReadAllText(Path.Combine(dir, "haunt_inbox.txt")).Contains("drop g999"));
    Check("off no role", !(bool)Call("MayRole", new object[] { member, "999" }));
    Check("not home", !(bool)Call("IsHome", new object[] { "999" }));
    Call("SetHome", new object[] { "999", true });
    Check("home", (bool)Call("IsHome", new object[] { "999" }) && (string)Call("ServerMode", new object[] { "999" }) == "off");
    Check("server list", ((System.Collections.IList)Call("ServerList", new object[0])).Count == 2);
    Console.WriteLine("RESULT: " + passes + " passed, " + fails + " failed");
  }
}
