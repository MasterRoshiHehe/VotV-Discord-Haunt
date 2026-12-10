package com.haunt.companion

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONObject

// You: account, "This is me", pot alerts, pairing with your own PC, app settings, updates, safety, credits, log out
@Composable
fun YouScreen(vm: AppVm) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val gates by vm.relay.gates.collectAsState()
    var logoutAsk by remember { mutableStateOf(false) }
    var code by remember { mutableStateOf("") }
    var pairMsg by remember { mutableStateOf("") }
    var relay by remember { mutableStateOf(vm.relayUrl) }
    val me = vm.me ?: return
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp)) {
        Panel("Your account") {
            Text(me.name.ifEmpty { me.username }, color = C.Text, fontWeight = FontWeight.Bold, fontSize = 16.sp)
            Dim("Discord: @" + me.username + "   Login valid until " + java.text.SimpleDateFormat("d MMM").format(java.util.Date(me.exp * 1000)))
            vm.guild?.let { Dim("Server: " + vm.guildName(it)) }
        }
        Spacer(Modifier.height(10.dp))

        // your own PC (paired) and "This is me"
        Panel("Your PC") {
            val owned = vm.ownedGates()
            if (owned.isNotEmpty()) {
                Dim("Paired with " + owned.joinToString(", ") { it.name } + ". Everything the HauntBot window does, from here.", color = C.Ecto)
                HButton("Open Your PC", C.Ecto, Modifier.fillMaxWidth().padding(top = 6.dp)) { vm.sub = "pc" }
            } else {
                Dim("Pair this phone with the PC where you play (and run HauntBot) to control HauntBot from here. On the PC: HauntBot > Phone app > Show a pairing code. Then type it here:")
                Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.Bottom) {
                    HField(code, { code = it.filter { c -> c.isDigit() }.take(6) }, null, "6-digit code", Modifier.weight(1f), keyboard = KeyboardOptions(keyboardType = KeyboardType.Number))
                    Spacer(Modifier.width(6.dp))
                    HButton("Pair", C.Ecto, enabled = code.length == 6) { scope.launch { pairMsg = "Checking..."; pairMsg = vm.pair(code); code = "" } }
                }
                if (pairMsg.isNotEmpty()) Dim(pairMsg, Modifier.padding(top = 4.dp), color = C.Cyan)
            }
            Spacer(Modifier.height(8.dp))
            val mine = gates.filter { vm.infos[it.gate]?.me == true }
            Dim("This is me: tell a HauntBot that its game is yours, so friends' pot alerts and votes skip you and you are not scared by your own team.")
            val notMine = vm.gatesHere().filter { vm.infos[it.gate]?.me != true }
            if (mine.isNotEmpty()) Dim("You are: " + mine.joinToString(", ") { vm.infos[it.gate]?.name ?: it.name }, Modifier.padding(top = 4.dp), color = C.Ecto)
            if (notMine.isNotEmpty()) Dropdown(null, notMine.map { it.gate }, null, { vm.infos[it]?.name ?: "?" }, Modifier.padding(top = 6.dp)) { vm.iam(it) }
        }
        Spacer(Modifier.height(10.dp))
        Panel("Alerts") {
            val on = vm.infos.values.any { it.notify }
            HCheck("Pot alerts: Discord DMs me when friends open a fear pot or vote", on) { vm.notify(it); scope.launch { delay(1500); vm.refreshInfo() } }
        }
        Spacer(Modifier.height(10.dp))
        PhoneAlertsPanel(vm)
        Spacer(Modifier.height(10.dp))
        Panel("This app") {
            HCheck("Keep the screen on while the app is open", vm.keepOn) { vm.changeKeepOn(it) }
            HCheck("Show discounts (off = base prices)", vm.showSales, C.Gold) { vm.changeShowSales(it) }
            var upd by remember { mutableStateOf(vm.store.checkUpdates) }
            HCheck("Check for app updates (github.com)", upd) { upd = it; vm.store.checkUpdates = it; if (it) scope.launch { vm.updater.check() } else vm.updater.clear() }
            val u = vm.updater
            if (upd) {
                Dim(u.status.ifEmpty { "App " + BuildConfig.VERSION_NAME }, color = if (u.available != null) C.Green else C.Dim)
                Row(Modifier.padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    HButton("Check now", C.Purple, Modifier.weight(1f), enabled = !u.busy) { scope.launch { u.check() } }
                    if (u.available != null) HButton("Update now", C.Green, Modifier.weight(1f), enabled = !u.busy) { u.install() }
                }
            } else Dim("App " + BuildConfig.VERSION_NAME + ". Updates are off: the app only talks to the relay.")
            Spacer(Modifier.height(8.dp))
            HField(relay, { relay = it }, "Relay address")
            HButton("Save address and reconnect", C.Purple, Modifier.fillMaxWidth().padding(top = 6.dp), enabled = relay.trim().trimEnd('/') != vm.relayUrl) {
                vm.setRelay(relay); vm.relay.stop(); vm.connect()
            }
        }
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            HButton("Is this safe?", C.Ecto, Modifier.weight(1f)) { vm.sub = "safe" }
            HButton("Releases", C.Purple, Modifier.weight(1f)) { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/" + BuildConfig.REPO + "/releases"))) }
        }
        Spacer(Modifier.height(6.dp))
        HButton("Log out", C.Eye, Modifier.fillMaxWidth(), textColor = C.Eye) { logoutAsk = true }
        Spacer(Modifier.height(10.dp))
        Dim("Haunter logo: fan art by u/shadknight20. Font: Creepster (SIL Open Font License). Made with AI help (Claude).", size = 11, color = C.Footer)
        Spacer(Modifier.height(16.dp))
    }
    if (logoutAsk) Confirm("Log out", "Log out of Discord on this phone?", "Log out", onYes = { logoutAsk = false; vm.logout() }, onNo = { logoutAsk = false })
}

// ---------------------------------------------------------------------------------------- Your PC
// Every part of the HauntBot window: 1 Discord bot, 2 Connect, 3 Your game, waiting scares, servers and blocks,
// phone app, start with the game, updates, mod folder, player board, how to, bug report, log, live debug log.
@Composable
fun PcScreen(vm: AppVm) {
    val ctx = LocalContext.current
    var panicAsk by remember { mutableStateOf(false) }
    LaunchedEffect(vm.hostGate) { while (true) { vm.refreshHost(); delay(3000) } }
    val h = vm.host
    val g = vm.hostGate
    Column(Modifier.fillMaxSize()) {
        PageTop(vm, "Your PC")
        if (h == null || g == null) { Dim(if (vm.ownedGates().isEmpty()) "This phone is not paired with a PC that is online." else "Asking your PC...", Modifier.padding(12.dp)); return@Column }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp)) {
            if (vm.ownedGates().size > 1) Dropdown("PC", vm.ownedGates().map { it.gate }, g, { x -> vm.ownedGates().first { it.gate == x }.name }) { vm.hostGate = it; vm.host = null }
            Panel("1   Your Discord bot") {
                if (h.optBoolean("has_token")) Dim("Bot token saved on the PC" + h.optString("bot").let { if (it.isEmpty()) "." else " (" + it + ")." } + " It never leaves the PC.", color = C.Ecto)
                else Dim("No bot token on the PC yet. Paste it in the HauntBot window on the PC: it never leaves the PC, so the app can't set it.", color = C.Eye)
            }
            Spacer(Modifier.height(8.dp))
            Panel("2   Connect to Discord") {
                Text(h.optString("state"), color = if (h.optBoolean("running")) C.Ecto else C.Dim, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    HButton("Start", C.Ecto, Modifier.weight(1f)) { vm.hostDo(g, "start") }
                    HButton("Stop", C.Line, Modifier.weight(1f)) { vm.hostDo(g, "stop") }
                }
                val inv = h.optString("invite")
                if (inv.isNotEmpty()) HButton("Add the bot to my server", C.Purple, Modifier.fillMaxWidth().padding(top = 6.dp)) { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(inv))) }
                Dim("Then in Discord: Server Settings > Roles > Create Role named '" + (vm.infos[g]?.role ?: "Haunter") + "', give it to your friends.", Modifier.padding(top = 4.dp), size = 12)
                var name by remember(g) { mutableStateOf(h.optString("player")) }
                Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.Bottom) {
                    HField(name, { name = it.replace(",", "").replace(":", "").take(32) }, "Your name", "", Modifier.weight(1f))
                    Spacer(Modifier.width(6.dp))
                    HButton("Save", C.Ecto) { vm.hostDo(g, "rename", name) }
                }
                Dim("Only if friends share one bot; else leave empty.", size = 12)
            }
            Spacer(Modifier.height(8.dp))
            Panel("3   Your game") {
                val gameLine = if (!h.optBoolean("game")) "Game not running (or the Haunt mod is not loaded)."
                    else "Haunt " + h.optString("modver") + (if (h.optBoolean("enabled")) " on" else " OFF") + ", points " + h.optString("budget") + "/" + h.optString("budget_max")
                Text(gameLine, color = if (h.optBoolean("game")) C.Text else C.Dim, fontSize = 14.sp)
                HCheck("Mute Discord on the PC while a friend's soundboard sound plays in the game", h.optBoolean("mute")) { vm.hostDo(g, "mute", if (it) "1" else "0") }
                HCheck("No spoilers: hide friends' scares from the log", h.optBoolean("hide")) { vm.hostDo(g, "hide", if (it) "1" else "0") }
                HButton("PANIC", C.Eye, Modifier.fillMaxWidth(), textColor = C.Eye) { panicAsk = true }
            }
            Spacer(Modifier.height(8.dp))
            Panel("Waiting scares") { Dim(h.optString("waiting").ifEmpty { "Nothing waiting." }) }
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                HButton("Servers and blocks", C.Purple, Modifier.weight(1f)) { vm.sub = "servers" }
                HButton("Player board", C.Purple, Modifier.weight(1f)) { vm.changeShowMe(true); vm.selected = g; vm.activeTab = 0; vm.sub = null }
            }
            Spacer(Modifier.height(8.dp))
            Panel("Settings") {
                HCheck("Start with the game", h.optBoolean("start_with_game")) { vm.hostDo(g, "start_with_game", if (it) "1" else "0") }
                HCheck("Check for updates (github.com)", h.optBoolean("check_updates")) { vm.hostDo(g, "check_updates", if (it) "1" else "0") }
                HCheck("Show discounts on the PC's board (off = base prices)", h.optBoolean("show_sales"), C.Gold) { vm.hostDo(g, "show_sales", if (it) "1" else "0") }
                val u = h.optJSONObject("upd")
                if (u != null) {
                    Text("Update available: " + u.optString("version"), color = C.Green, fontWeight = FontWeight.Bold, fontSize = 15.sp, modifier = Modifier.padding(top = 4.dp))
                    if (u.optString("notes").isNotEmpty()) Dim(u.optString("notes").take(600))
                } else if (h.optString("upd_err").isNotEmpty()) Dim("Update check failed: " + h.optString("upd_err"), color = C.Eye)
                Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    HButton("Check", C.Purple, Modifier.weight(1f), enabled = h.optBoolean("check_updates")) { vm.hostDo(g, "updcheck") }
                    if (u != null && u.optBoolean("can")) HButton("Update now", C.Green, Modifier.weight(1f)) { vm.hostDo(g, "updnow") }
                }
                Dim("HauntBot " + h.optString("ver") + ". Mod folder: " + h.optString("mod_dir").ifEmpty { "not found" } +
                    h.optString("mod_dir_ver").let { if (it.isEmpty()) "" else " (version $it)" }, Modifier.padding(top = 6.dp), size = 12)
                HButton("Find the mod folder", C.Purple, Modifier.fillMaxWidth().padding(top = 4.dp)) { vm.hostDo(g, "moddir") }
            }
            Spacer(Modifier.height(8.dp))
            Panel("Paired phones") {
                val ow = h.optJSONArray("owners")
                for (i in 0 until (ow?.length() ?: 0)) {
                    val o = ow!!.getJSONObject(i)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(o.optString("name") + if (o.optString("id") == vm.me?.id) " (this phone)" else "", color = C.Text, fontSize = 14.sp, modifier = Modifier.weight(1f))
                        HButton("Remove", C.Line) { vm.hostDo(g, "unpair", o.optString("id")) }
                    }
                }
            }
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                HButton("Log", C.Purple, Modifier.weight(1f)) { vm.sub = "log" }
                HButton("Live debug log", C.Purple, Modifier.weight(1f)) { vm.sub = "live" }
            }
            Spacer(Modifier.height(6.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                HButton("How to haunt", C.Ecto, Modifier.weight(1f)) { vm.activeTab = 3; vm.sub = null }
                HButton("Bug report", C.Purple, Modifier.weight(1f)) { vm.hostDo(g, "bug") }
            }
            Spacer(Modifier.height(8.dp))
            for (n in vm.notes.take(4)) Text(n, color = C.Ecto, fontFamily = Mono, fontSize = 12.5.sp)
            Dim("Files on the PC: " + h.optString("files"), Modifier.padding(vertical = 8.dp), size = 11, color = C.Footer)
        }
    }
    if (panicAsk) Confirm("PANIC", "Stop every running and waiting scare on your PC? Haunt stays on.", "PANIC", onYes = { panicAsk = false; vm.hostDo(g ?: "", "panic") }, onNo = { panicAsk = false })
}

// ---------------------------------------------------------------------------------------- Servers and blocks
@Composable
fun ServersScreen(vm: AppVm) {
    LaunchedEffect(Unit) { while (true) { vm.refreshHost(); delay(4000) } }
    val h = vm.host
    val g = vm.hostGate
    var ask by remember { mutableStateOf<Triple<String, String, () -> Unit>?>(null) }
    Column(Modifier.fillMaxSize()) {
        PageTop(vm, "Servers and blocks")
        if (h == null || g == null) { Dim("Asking your PC...", Modifier.padding(12.dp)); return@Column }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp)) {
            Panel("Servers the bot is in (your settings, this PC only)") {
                val sv = h.optJSONArray("servers")
                for (i in 0 until (sv?.length() ?: 0)) {
                    val s = sv!!.getJSONObject(i)
                    val id = s.optString("id"); val nm = s.optString("name")
                    Column(Modifier.fillMaxWidth().padding(vertical = 6.dp).border(1.dp, C.Line).padding(8.dp)) {
                        Text(nm + if (!s.optBoolean("role")) "  (no '" + (vm.infos[g]?.role ?: "Haunter") + "' role yet)" else "", color = C.Text, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                        Dropdown("Who can scare you", listOf("friends", "open", "off"), s.optString("mode"),
                            { when (it) { "open" -> "Open: anyone"; "off" -> "Off: nobody"; else -> "Friends: " + (vm.infos[g]?.role ?: "Haunter") + " role" } }) { m ->
                            if (m == "open") ask = Triple("Open", "Let EVERYONE in '$nm' scare you, without the role?") { vm.hostDo(g, "mode", m, JSONObject().put("gid", id)) }
                            else vm.hostDo(g, "mode", m, JSONObject().put("gid", id))
                        }
                        HCheck("Home server", s.optBoolean("home")) { vm.hostDo(g, "home", if (it) "1" else "0", JSONObject().put("gid", id)) }
                        HButton("Block server", C.Eye, textColor = C.Eye) { ask = Triple("Block", "Block the whole server '$nm'? Nobody there can scare your game.") { vm.hostDo(g, "block", "", JSONObject().put("key", "g$id").put("name", nm)) } }
                    }
                }
                Dim("Home = its admins can scare without the role, post the panel and block.", size = 12)
            }
            Spacer(Modifier.height(8.dp))
            Panel("Tried to scare you lately (only on this PC, since HauntBot started)") {
                val r = h.optJSONArray("recent")
                if ((r?.length() ?: 0) == 0) Dim("Nobody yet.")
                for (i in 0 until (r?.length() ?: 0)) {
                    val x = r!!.getJSONObject(i)
                    Row(Modifier.padding(vertical = 3.dp), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(x.optString("name"), color = C.Text, fontSize = 14.sp)
                            Dim(x.optString("server") + "  " + java.text.SimpleDateFormat("HH:mm:ss").format(java.util.Date(x.optLong("at") * 1000)), size = 12)
                        }
                        if (x.optBoolean("blocked")) Dim("blocked", color = C.Eye)
                        else HButton("Block", C.Eye, textColor = C.Eye) {
                            val nm = x.optString("name")
                            ask = Triple("Block", "Block $nm? They can't scare your game from any server.") { vm.hostDo(g, "block", "", JSONObject().put("key", "u" + x.optString("uid")).put("name", nm)) }
                        }
                    }
                }
            }
            Spacer(Modifier.height(8.dp))
            Panel("Blocked (friends: in every server; servers: everyone in it)") {
                val b = h.optJSONArray("blocks")
                if ((b?.length() ?: 0) == 0) Dim("Nobody is blocked.")
                for (i in 0 until (b?.length() ?: 0)) {
                    val x = b!!.getJSONObject(i)
                    Row(Modifier.padding(vertical = 3.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(x.optString("name") + "  (" + x.optString("kind") + ")", color = C.Text, fontSize = 14.sp, modifier = Modifier.weight(1f))
                        HButton("Unblock", C.Line) { vm.hostDo(g, "unblock", "", JSONObject().put("key", x.optString("key"))) }
                    }
                }
            }
            for (n in vm.notes.take(3)) Text(n, color = C.Ecto, fontFamily = Mono, fontSize = 12.5.sp, modifier = Modifier.padding(top = 4.dp))
            Dim("In Discord: /haunt-block user:@name (or server:True), /haunt-unblock.", Modifier.padding(vertical = 10.dp), size = 12)
        }
    }
    ask?.let { a -> Confirm(a.first, a.second, a.first, onYes = { ask = null; a.third() }, onNo = { ask = null }) }
}

// ---------------------------------------------------------------------------------------- logs
// "What is happening" (the window's log) and the live debug log (game log + HauntBot + status changes)
@Composable
fun LogScreen(vm: AppVm, live: Boolean) {
    val lines = remember { mutableStateListOf<Triple<Long, String, String>>() }
    var hide by remember { mutableStateOf(false) }
    var follow by remember { mutableStateOf(true) }
    val list = rememberLazyListState()
    val g = vm.hostGate ?: vm.ownedGates().firstOrNull()?.gate
    LaunchedEffect(g, live) {
        if (g == null) return@LaunchedEffect
        var since = 0L
        while (true) {
            val r = vm.logLines(g, live, since)
            if (r != null) {
                hide = r.optBoolean("hide")
                val a = r.optJSONArray("lines")
                for (i in 0 until (a?.length() ?: 0)) { val x = a!!.getJSONArray(i); lines.add(Triple(x.getLong(0), x.optString(1), x.optString(2))) }
                while (lines.size > 1500) lines.removeAt(0)
                since = r.optLong("last", since)
                if (follow && lines.isNotEmpty()) list.scrollToItem(lines.size - 1)
            }
            delay(if (live) 1000 else 2000)
        }
    }
    Column(Modifier.fillMaxSize()) {
        PageTop(vm, if (live) "Live debug log" else "Log")
        Row(Modifier.padding(horizontal = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { HCheck("Follow new lines", follow) { follow = it } }
            HButton("Clear", C.Line) { lines.clear() }
        }
        if (hide) Dim(if (live) "No spoilers is on: friends' scares are left out." else "No spoilers is on: friends' scares are not shown here.", Modifier.padding(horizontal = 12.dp), size = 12)
        if (g == null) { Dim("This phone is not paired with a PC that is online.", Modifier.padding(12.dp)); return@Column }
        LazyColumn(Modifier.fillMaxSize().padding(8.dp).background(C.Log).border(1.dp, C.Line).padding(6.dp), state = list) {
            items(lines, key = { it.first }) { l ->
                val col = when (l.second) { "game" -> C.Cyan; "status" -> C.Gold; "bridge" -> C.Purple; else -> C.Ecto }
                Text((if (live && l.second.isNotEmpty()) "[" + l.second + "] " else "") + l.third, color = col, fontFamily = Mono, fontSize = 11.5.sp, lineHeight = 15.sp)
            }
        }
    }
}

// ---------------------------------------------------------------------------------------- Is this safe?
@Composable
fun SafeScreen(vm: AppVm) {
    Column(Modifier.fillMaxSize()) {
        PageTop(vm, "Is this safe?")
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 14.dp)) {
            for ((t, b) in listOf(
                "What the app talks to" to "Only three places: the Haunt relay (the address on the You page), discord.com (just the login page, in your browser) and github.com (to check for app updates; untick \"Check for app updates\" on the You page to stop). Nothing else, no ads, no tracking.",
                "Your Discord login" to "You log in on Discord's own page. The app asks only for \"identify\" and \"guilds\": your name, and which servers you are in, so it can show the players in them. It never sees your password, messages or friends. The relay keeps no Discord token: it gives the app a signed login key, valid for 30 days, kept encrypted on this phone (Android Keystore).",
                "The relay" to "A small open-source program (in the Haunt repository, folder relay) on Cloudflare. It passes messages between this app and the players' HauntBots, like Discord does for slash commands. It stores nothing except the last 20 minutes of open commands and voice clips you send (deleted after 20 minutes).",
                "The players' PCs" to "A player's HauntBot only joins the relay if they tick \"Phone app\" in HauntBot. Their Discord bot token never leaves their PC. Your scares get exactly the same checks as Discord's /spook: their role, their blocks, prices, cooldowns and PANIC.",
                "Your own PC" to "The Your PC page only works for phones you paired with a 6-digit code shown in your HauntBot window (10 minutes, 5 wrong tries cancel it). Remove a pairing any time (Your PC > Paired phones, or on the PC: Phone app > Remove pairings).",
                "Permissions" to "Internet: to talk to the relay. Microphone: only while you record a voice clip. Install apps: for self-updates; Android still asks you before installing, and the app checks each download against the release's SHA256SUMS.txt first.",
                "Who made it" to "Part of the Haunt mod for Voices of the Void, made with AI help (Claude). Source code: github.com/" + BuildConfig.REPO + ". Haunter logo: fan art by u/shadknight20. Font: Creepster by Sideshow (SIL Open Font License 1.1).",
            )) {
                Text(t, color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 16.sp, modifier = Modifier.padding(top = 12.dp, bottom = 4.dp))
                Text(b, color = C.Text, fontSize = 14.sp, lineHeight = 20.sp)
            }
            Spacer(Modifier.height(20.dp))
        }
    }
}

// 1.9.85 phone notifications: one switch for all, one per kind (each also has its own Android channel, so its sound
// can be changed in Android's settings), saved at once
@Composable
fun PhoneAlertsPanel(vm: AppVm) {
    val ctx = LocalContext.current
    val link by Alerts.state.collectAsState()
    val ask = androidx.activity.compose.rememberLauncherForActivityResult(androidx.activity.result.contract.ActivityResultContracts.RequestPermission()) {
        vm.notifyAllowed = Alerts.canPost(ctx); vm.alertsSync() }
    LaunchedEffect(Unit) { vm.notifyAllowed = Alerts.canPost(ctx) }
    Panel("Phone notifications") {
        HCheck("Notifications on this phone, also while the app is closed", vm.alertsOn) { vm.changeAlertsOn(it) }
        if (vm.alertsOn) {
            for (k in AlertKinds) HCheck(k.label, vm.alertKinds[k.id] ?: k.def) { vm.changeAlert(k.id, it) }
            Dim("While these are on, Android shows a silent \"Haunt alerts are on\" notice: that keeps the link to the relay open. " +
                "Alerts come from the HauntBots that have Phone app ticked. Background link: " + link, Modifier.padding(top = 4.dp))
            if (!vm.notifyAllowed) HButton("Allow notifications", C.Gold, Modifier.fillMaxWidth().padding(top = 6.dp)) {
                if (android.os.Build.VERSION.SDK_INT >= 33 && !vm.store.askedNotify) { vm.store.askedNotify = true; ask.launch(android.Manifest.permission.POST_NOTIFICATIONS) }
                else ctx.startActivity(Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, ctx.packageName))
            }
            Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                HButton("Send a test", C.Purple, Modifier.weight(1f)) { Alerts.test(ctx) }
                HButton("Battery: don't cut it", C.Ecto, Modifier.weight(1f)) {
                    val pm = ctx.getSystemService(android.os.PowerManager::class.java)
                    val i = if (pm.isIgnoringBatteryOptimizations(ctx.packageName)) Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            else Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + ctx.packageName))
                    runCatching { ctx.startActivity(i) }
                }
            }
        }
    }
}
