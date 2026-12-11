package com.haunt.companion

import android.app.Application
import android.content.Intent
import android.net.Uri
import androidx.browser.customtabs.CustomTabsIntent
import androidx.compose.runtime.*
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.*
import org.json.JSONArray
import org.json.JSONObject
import java.security.SecureRandom

// Everything the screens show. Mirrors the HauntBot window: the player board (players, info box, scare picker,
// delay, send / skip / PANIC, email, cancel waiting, answers log), plus what Discord adds (pots, votes, ritual,
// voice clip, soundboard, pot alerts, /haunt-iam, how-to pages) and the "Your PC" page for a paired phone.
class AppVm(app: Application) : AndroidViewModel(app) {
    val store = Store(app)
    var me by mutableStateOf(readMe(store.session))
    var relayUrl by mutableStateOf(store.relay)
    var loginError by mutableStateOf<String?>(null)
    val relay = Relay(viewModelScope) { onEvent(it) }

    var guild by mutableStateOf(store.guild)
    val infos = mutableStateMapOf<String, Info>()          // gate -> its player's info
    var selected by mutableStateOf<String?>(null)          // gate id, "everyone", or null
    var showMe by mutableStateOf(store.showMe)
    var statusText by mutableStateOf("")
    var showSales by mutableStateOf(store.showSales)
    var keepOn by mutableStateOf(store.keepScreenOn)
    // the board's picked scare and delay (like the window: "Pick a scare..." button + Delay list)
    var pickId by mutableStateOf<String?>(null)
    var pickLabel by mutableStateOf("")
    var delaySecs by mutableStateOf(0)
    var pickQuery = ""
    var pickTier = Int.MIN_VALUE
    var sub by mutableStateOf<String?>(null)                 // a full-page screen over the tabs (pick, pc, log, live, servers, safe)
    val updater = Updater(app)

    // the answers log (newest first), like the board's log box
    val msgs = mutableStateListOf<Msg>()
    val notes = mutableStateListOf<String>()               // short local lines ("Pick a player first.")

    var pots by mutableStateOf<List<Pot>>(emptyList())
    var rituals by mutableStateOf<List<Ritual>>(emptyList())
    var wallets by mutableStateOf<Map<String, Wallet>>(emptyMap())

    fun changeShowSales(v: Boolean) { showSales = v; store.showSales = v }
    fun changeKeepOn(v: Boolean) { keepOn = v; store.keepScreenOn = v }
    fun changeShowMe(v: Boolean) { showMe = v; store.showMe = v }

    init {
        if (store.checkUpdates) viewModelScope.launch { updater.check() }
        relay.onAuthFailed = { viewModelScope.launch { logout("Your login ran out. Log in again.") } }
        if (me != null && relayUrl.isNotEmpty()) connect()
        alertsSync()
        viewModelScope.launch { while (true) { delay(1000); tick() } }
    }

    fun connect() { val s = store.session ?: return; relay.start(relayUrl, s) }
    // 1.9.85 phone alerts: the background link follows the settings (saved at once on every change)
    fun alertsSync() = Alerts.sync(getApplication())
    var alertsOn by mutableStateOf(store.alertsOn)
    var notifyAllowed by mutableStateOf(Alerts.canPost(app))
    val alertKinds = mutableStateMapOf<String, Boolean>().apply { AlertKinds.forEach { put(it.id, store.alertOn(it.id)) } }
    fun changeAlertsOn(v: Boolean) { alertsOn = v; store.alertsOn = v; alertsSync() }
    fun changeAlert(k: String, v: Boolean) { alertKinds[k] = v; store.setAlert(k, v); alertsSync() }

    // ---------------------------------------------------------------- login (Discord, through the relay)
    fun login(ctx: android.content.Context) {
        loginError = null
        val u = relayUrl.trim().trimEnd('/')
        if (!(u.startsWith("https://") || u.startsWith("http://127.0.0.1") || u.startsWith("http://10.0.2.2"))) { loginError = "Enter the relay address first (it starts with https://)."; return }
        store.relay = u
        val b = ByteArray(24); SecureRandom().nextBytes(b)
        val state = android.util.Base64.encodeToString(b, android.util.Base64.URL_SAFE or android.util.Base64.NO_PADDING or android.util.Base64.NO_WRAP)
        store.loginState = state
        CustomTabsIntent.Builder().build().launchUrl(ctx, Uri.parse("$u/login?state=$state"))
    }
    fun onLink(i: Intent?) {
        val d = i?.data ?: return
        if (d.scheme != "hauntcompanion" || d.host != "auth") return
        val st = d.getQueryParameter("state")
        if (st == null || st != store.loginState) { loginError = "That login link wasn't started by this app. Try again."; return }
        store.loginState = null
        val err = d.getQueryParameter("error")
        val s = d.getQueryParameter("s")
        if (err != null || s == null) { loginError = "Discord login did not finish (" + (err ?: "no answer") + ")."; return }
        val m = readMe(s) ?: run { loginError = "The relay sent a broken login."; return }
        store.session = s; me = m; loginError = null
        if (guild == null || guild !in m.guilds) guild = null
        connect()
        alertsSync()
    }
    fun logout(why: String? = null) {
        relay.stop(); store.session = null; me = null; infos.clear(); msgs.clear(); selected = null; loginError = why
        alertsSync()   // no login: the background link stops
    }
    fun setRelay(u: String) { relayUrl = u.trim().trimEnd('/'); store.relay = relayUrl; getApplication<Application>().stopService(Intent(getApplication(), AlertService::class.java)); alertsSync() }

    // ---------------------------------------------------------------- servers and players
    fun guildsWithHaunt(): List<String> = relay.gates.value.flatMap { it.guilds }.distinct()
    fun guildName(g: String) = me?.guildNames?.get(g) ?: g
    fun gatesHere(): List<Gate> { val g = guild ?: return emptyList(); return relay.gates.value.filter { g in it.guilds }.sortedBy { it.name.lowercase() } }
    fun pickGuild(g: String) { guild = g; store.guild = g; infos.clear(); selected = null; pots = emptyList(); rituals = emptyList(); viewModelScope.launch { refreshInfo() } }
    fun isMine(i: Info?) = i != null && (i.me || i.owner)
    // the board's list: players whose HauntBot has the phone link (yourself only with "Show me too"), Everyone with 2+
    fun boardGates(): List<Gate> = gatesHere().filter { showMe || !isMine(infos[it.gate]) } + viaGates()
    fun boardHasEveryone() = boardGates().count { !isVia(it.gate) } > 1
    // 1.9.92 (user 2026-12-10): friends whose own HauntBot has no phone link are reached through a linked HauntBot in the
    // same #haunt-bus (your own PC first). Key "via|<gate>|<name>".
    fun isVia(key: String?) = key?.startsWith("via|") == true
    fun realGate(key: String?): String? = if (isVia(key)) key!!.split("|")[1] else key
    private fun viaName(key: String) = key.split("|", limit = 3)[2]
    fun viaGates(): List<Gate> {
        val real = gatesHere()
        val linked = real.mapNotNull { infos[it.gate]?.name?.lowercase() }.toSet() + real.map { it.name.lowercase() }
        val order = real.sortedBy { if (infos[it.gate]?.owner == true) 0 else 1 }
        val out = mutableListOf<Gate>(); val seen = mutableSetOf<String>()
        for (g in order) for (n in infos[g.gate]?.others ?: emptyList()) {
            if (n.lowercase() in linked || !seen.add(n.lowercase())) continue
            out += Gate("via|" + g.gate + "|" + n, "", n, "", g.guilds)
        }
        return out.sortedBy { it.name.lowercase() }
    }
    fun selInfo(): Info? = selected?.let { infos[it] } ?: if (selected == "everyone") boardGates().firstNotNullOfOrNull { infos[it.gate] } else null
    fun targetName(): String? = when (selected) { null -> null; "everyone" -> "everyone"; else -> infos[selected]?.name }
    fun othersWithoutLink(): List<String> {
        val linked = gatesHere().map { it.name.lowercase() }.toSet() + viaGates().map { it.name.lowercase() }
        return infos.values.flatMap { it.others }.distinct().filter { it.lowercase() !in linked }
    }

    private var tickN = 0
    var activeTab by mutableStateOf(0)
    private suspend fun tick() {
        tickN++
        if (!relay.connected.value) return
        val g = guild
        val gs = guildsWithHaunt()
        if (g == null || g !in gs) { if (gs.size == 1 || (g != null && g !in gs && gs.isNotEmpty())) pickGuild(gs.first()); return }
        if (tickN % 15 == 1 || gatesHere().any { it.gate !in infos }) refreshInfo()
        // keep the selection valid (like the board: the first player when nothing is picked)
        val bg = boardGates()
        if (selected != "everyone" && (selected == null || bg.none { it.gate == selected })) selected = store.lastPlayer?.let { lp -> bg.firstOrNull { it.name.equals(lp, true) }?.gate } ?: bg.firstOrNull()?.gate
        if (selected == "everyone" && !boardHasEveryone()) selected = bg.firstOrNull()?.gate
        if (activeTab == 0 && tickN % 2 == 0) refreshStatus()
        if (activeTab == 1 && tickN % 3 == 0) refreshPots()
    }
    suspend fun refreshInfo() {
        val g = guild ?: return
        val got = relay.ask(g, "info")
        for (a in got) if (a.data != null) infos[a.gate] = parseInfo(a.gate, a.data)
        val vias = viaGates()
        for (v in vias) relay.ask(g, "info", JSONObject().put("via", v.name), gate = realGate(v.gate), first = true).firstOrNull()?.data?.let { infos[v.gate] = parseInfo(v.gate, it) }
        val alive = gatesHere().map { it.gate }.toSet() + vias.map { it.gate }
        infos.keys.filter { it !in alive }.forEach { infos.remove(it) }
    }
    suspend fun refreshStatus() {
        val g = guild ?: return
        val s = selected
        if (s == null) {
            statusText = if (gatesHere().isEmpty()) "No player's HauntBot is linked to the phone app in this server right now. Players show up here while their HauntBot runs with \"Phone app\" ticked." +
                (if (othersWithoutLink().isNotEmpty()) "\n\nOnline without the phone link: " + othersWithoutLink().joinToString(", ") + "." else "")
                else "Only you are online right now (tick Show me too to see your own game)."
            return
        }
        if (s == "everyone") { statusText = "Scares and emails go to every player in the list at once. Each one's game answers below."; return }
        val i = infos[s]
        if (isVia(s)) {
            val a = relay.ask(g, "status", JSONObject().put("via", viaName(s)), gate = realGate(s), first = true).firstOrNull()?.data ?: return
            if (selected == s) statusText = a.optString("text") + "\n\n(Reached through " + (i?.viaName?.ifEmpty { null }?.let { it + "'s" } ?: "your") + " HauntBot. Voice clips, sounds and team scares need " + viaName(s) + "'s own HauntBot with Phone app on.)"
            return
        }
        val a = relay.ask(g, "status", JSONObject().put("self", if (i?.owner == true) "1" else "0"), gate = s, first = true).firstOrNull()?.data ?: return
        if (selected == s) statusText = (i?.let { inf -> header(inf) } ?: "") + a.optString("text")
    }
    // 1.9.91 (user 2026-12-10): "Spook Points 4/10" in the title row (Haunt tab, Pick a scare), read from the info box's own
    // "Your Spook Points (here:) N/M" line so both always agree; null when the box has none (no player, Everyone, own game)
    fun pointsText(): String? = Regex("""Your Spook Points(?: here:)? (\d+)/(\d+)""").find(statusText)?.let { "Spook Points " + it.groupValues[1] + "/" + it.groupValues[2] }
    private fun header(i: Info) = i.name + "   (mod " + i.modVer.ifEmpty { "?" } + ", HauntBot " + i.ver + ")" +
        (if (!i.running) "\nHauntBot is stopped on this PC: scares are not received." else "") + "\n\n"
    suspend fun refreshPots() {
        val g = guild ?: return
        val got = relay.ask(g, "pots")
        val p = mutableListOf<Pot>(); val r = mutableListOf<Ritual>(); val w = mutableMapOf<String, Wallet>()
        for (a in got) if (a.data != null) { val (pp, rr, ww) = parsePots(a.gate, a.name, a.data); p += pp; r += rr; if (ww != null) w[a.gate] = ww }
        pots = p.sortedBy { it.ends }; rituals = r; wallets = w
    }

    // ---------------------------------------------------------------- answers from HauntBot (Discord-style)
    private val pendingIx = mutableMapOf<String, String>()   // iid -> what was sent ("flicker to Alice")
    private fun onEvent(o: JSONObject) {
        viewModelScope.launch(Dispatchers.Main) {
            when (o.optString("op")) {
                "cb" -> onCallback(o)
                "wh" -> onWebhook(o)
                "gates" -> { val alive = relay.gates.value.map { it.gate }.toSet(); infos.keys.filter { it !in alive }.forEach { infos.remove(it) } }
            }
        }
    }
    private fun fromName(o: JSONObject) = o.optJSONObject("from")?.optString("name") ?: ""
    private fun fromGate(o: JSONObject) = o.optJSONObject("from")?.optString("gate") ?: ""
    private fun body(o: JSONObject): JSONObject? { val b = o.opt("body"); return when (b) { is JSONObject -> b; is String -> runCatching { JSONObject(b) }.getOrNull(); else -> null } }
    private fun put(m: Msg) { val i = msgs.indexOfFirst { it.key == m.key }; if (i >= 0) msgs[i] = m else msgs.add(0, m); while (msgs.size > 200) msgs.removeAt(msgs.size - 1) }
    private fun onCallback(o: JSONObject) {
        val b = body(o) ?: return
        val iid = o.optString("iid"); val msg = o.optString("msg")
        val (text, btns) = msgParts(b.optJSONObject("data"))
        when (b.optInt("type")) {
            4 -> put(Msg(iid, fromGate(o), fromName(o), text, btns, System.currentTimeMillis()))
            5 -> put(Msg(iid, fromGate(o), fromName(o), (pendingIx[iid] ?: "Sent") + "...", emptyList(), System.currentTimeMillis(), pending = true))
            7 -> { val key = if (msg.isNotEmpty() && msgs.any { it.key == msg }) msg else iid; put(Msg(key, fromGate(o), fromName(o), text, btns, System.currentTimeMillis())) }
            8 -> {}
        }
        if (activeTab == 1) viewModelScope.launch { delay(300); refreshPots() }
    }
    private fun onWebhook(o: JSONObject) {
        val b = body(o) ?: return
        val (text, btns) = msgParts(b)
        if (o.optBoolean("followup")) put(Msg(o.optString("mid"), fromGate(o), fromName(o), text, btns, System.currentTimeMillis()))
        else {
            val iid = o.optString("iid"); val msg = o.optString("msg")
            val key = if (msgs.any { it.key == iid }) iid else if (msg.isNotEmpty()) msg else iid
            put(Msg(key, fromGate(o), fromName(o), text, btns, System.currentTimeMillis()))
        }
        if (activeTab == 1) viewModelScope.launch { delay(300); refreshPots() }
    }
    fun note(t: String) { notes.add(0, java.text.SimpleDateFormat("HH:mm:ss").format(java.util.Date()) + "  " + t); while (notes.size > 50) notes.removeAt(notes.size - 1) }

    // ---------------------------------------------------------------- sending (Discord slash commands, same options)
    private fun opt(name: String, value: Any) = JSONObject().put("name", name).put("value", value)
    fun command(name: String, opts: List<JSONObject>, what: String, gate: String? = null) {
        val g = guild ?: run { note("Pick a server first."); return }
        viewModelScope.launch {
            val data = JSONObject().put("name", name).put("type", 1).put("options", JSONArray(opts))
            if (isVia(gate)) data.put("phone_via", true)
            val (iid, err) = relay.interact(g, 2, data, realGate(gate))
            if (err != null) note("Not sent: $err") else if (iid != null) { pendingIx[iid] = what; if (!msgs.any { it.key == iid }) put(Msg(iid, "", "", "$what...", emptyList(), System.currentTimeMillis(), pending = true)) }
        }
    }
    fun press(m: Msg, b: Btn) {
        val g = guild ?: return
        viewModelScope.launch {
            val (iid, err) = relay.interact(g, 3, JSONObject().put("custom_id", b.customId).put("component_type", 2), gate = m.gate.ifEmpty { null }, msg = m.key)
            if (err != null) note("Not sent: $err") else if (iid != null) pendingIx[iid] = b.label
        }
    }
    fun pressId(gate: String, customId: String, label: String) = press(Msg("btn-$customId", gate, "", "", emptyList(), 0), Btn(label, customId, 1))

    // player: option. Only when that PC has a player name; "everyone" goes to all.
    private fun playerOpt(): List<JSONObject>? {
        val s = selected ?: run { note("Pick a player first."); return null }
        if (s == "everyone") return listOf(opt("player", "everyone"))
        val i = infos[s] ?: run { note("Wait a moment: this player's HauntBot hasn't answered yet."); return null }
        store.lastPlayer = i.name
        return i.target?.let { listOf(opt("player", it)) } ?: emptyList()
    }
    private fun gateFor(): String? = selected?.takeIf { it != "everyone" }
    fun sendScare(id: String, label: String, delaySecs: Int, skip: Boolean) {
        val p = playerOpt() ?: return
        val i = selInfo()
        if (i != null && id in i.pooled) { note("That one needs friends to chip in: open a fear pot (Team)."); return }
        val o = p.toMutableList()
        val name = if (id == "random") "spook-random" else "spook"
        if (id != "random") o.add(0, opt("type", id))
        if (delaySecs > 0) o.add(opt("delay", delayArg(delaySecs)))
        if (skip && id != "random") o.add(opt("skip", true))
        command(name, o, label + (if (skip) " (skip the wait)" else "") + " to " + targetName() + (if (delaySecs > 0) " in " + delayName(delaySecs) else ""), gateFor())
    }
    fun sendEmail(subject: String, text: String, from: Int, delaySecs: Int) {
        if (subject.isBlank() || text.isBlank()) { note("Write a subject and a text first."); return }
        val p = playerOpt() ?: return
        val o = mutableListOf(opt("subject", subject.trim()), opt("text", text.trim().replace("\r\n", "\n").replace("\n", "\\n")))
        o.addAll(p)
        if (from >= 0) o.add(opt("from", from.toString()))
        if (delaySecs > 0) o.add(opt("delay", delayArg(delaySecs)))
        command("haunt-email", o, "Email to " + targetName(), gateFor())
    }
    fun cancelWaiting() {
        val s = selected
        if (isVia(s)) command("haunt-cancel", listOf(opt("player", viaName(s!!))), "Cancel waiting", s) else command("haunt-cancel", emptyList(), "Cancel waiting")
    }
    // 1.9.89: no PANIC for other players (only the player, on the You page for their own PC)
    fun openPot(id: String, gate: String) { val i = infos[gate] ?: return; command("haunt-pot", listOf(opt("type", id)) + (i.target?.let { listOf(opt("player", it)) } ?: emptyList()), "Fear pot for " + i.name, gate) }
    fun openVote(ids: List<String>, gate: String) {
        val i = infos[gate] ?: return
        if (ids.size < 2) { note("A vote needs 2 or 3 different scares."); return }
        val o = mutableListOf(opt("first", ids[0]), opt("second", ids[1]))
        if (ids.size > 2) o.add(opt("third", ids[2]))
        i.target?.let { o.add(opt("player", it)) }
        command("haunt-vote", o, "Fear vote for " + i.name, gate)
    }
    fun ritual(gate: String) { val i = infos[gate] ?: return; command("haunt-ritual", i.target?.let { listOf(opt("player", it)) } ?: emptyList(), "Ritual for " + i.name, gate) }
    fun notify(on: Boolean) = command("haunt-notify", listOf(opt("on", on)), if (on) "Pot alerts on" else "Pot alerts off")
    fun iam(gate: String) { val i = infos[gate] ?: return; command("haunt-iam", i.target?.let { listOf(opt("player", it)) } ?: emptyList(), "This is me: " + i.name, gate) }
    fun voice(clip: JSONObject, delaySecs: Int) {
        if (isVia(selected)) { note("Voice clips need " + targetName() + "'s own HauntBot with Phone app on."); return }
        val p = playerOpt() ?: return
        val o = p.toMutableList()
        if (delaySecs > 0) o.add(opt("delay", delayArg(delaySecs)))
        val g = guild ?: return
        viewModelScope.launch {
            val data = JSONObject().put("name", "voice").put("type", 1).put("options", JSONArray(o)).put("phone_clip", clip)
            val (iid, err) = relay.interact(g, 2, data, gateFor())
            if (err != null) note("Not sent: $err") else if (iid != null) { val w = "Voice clip to " + targetName(); pendingIx[iid] = w; put(Msg(iid, "", "", "$w...", emptyList(), System.currentTimeMillis(), pending = true)) }
        }
    }
    fun soundboard(sid: String, name: String) {
        val g = guild ?: return
        val s = selected ?: run { note("Pick a player first."); return }
        if (isVia(s)) { note("Sounds need " + targetName() + "'s own HauntBot with Phone app on."); return }
        val args = JSONObject().put("sid", sid).put("vol", store.soundVolume.toDouble())
        val i = if (s == "everyone") null else infos[s]
        if (s == "everyone") args.put("player", "everyone") else i?.target?.let { args.put("player", it) }
        viewModelScope.launch {
            val got = relay.ask(g, "sb", args, gate = if (s == "everyone") null else s, ms = 9000)
            if (got.isEmpty()) note("$name: no answer (is the player's HauntBot linked and running?)")
            for (a in got) note(name + ": " + (a.data?.optString("text") ?: ""))
        }
    }

    // ---------------------------------------------------------------- your PC (paired phones only)
    var host by mutableStateOf<JSONObject?>(null)
    var hostGate by mutableStateOf<String?>(null)
    fun ownedGates() = gatesHere().filter { infos[it.gate]?.owner == true }
    suspend fun refreshHost() {
        val g = guild ?: return
        val hg = hostGate?.takeIf { x -> ownedGates().any { it.gate == x } } ?: ownedGates().firstOrNull()?.gate
        hostGate = hg
        if (hg == null) { host = null; return }
        host = relay.ask(g, "host", gate = hg, first = true).firstOrNull()?.data
    }
    fun hostDo(gate: String, a: String, v: String = "", extra: JSONObject = JSONObject()) {
        val g = guild ?: return
        extra.put("a", a).put("v", v)
        viewModelScope.launch {
            val r = relay.ask(g, "hostdo", extra, gate = gate, ms = if (a == "updnow" || a == "updcheck") 120000 else 15000, first = true).firstOrNull()?.data
            if (r == null) { note("Your PC did not answer (is HauntBot running with Phone app on, and is this phone still paired?)"); return@launch }
            note(r.optString("text"))
            r.optJSONObject("host")?.let { if (gate == hostGate) host = it }
            refreshInfo()
        }
    }
    suspend fun pair(code: String): String {
        val g = guild ?: return "Pick a server first."
        val got = relay.ask(g, "pair", JSONObject().put("code", code.trim()), ms = 5000)
        val ok = got.firstOrNull { it.data?.optBoolean("ok") == true }
        refreshInfo()
        return ok?.data?.optString("text") ?: if (got.isEmpty()) "No PC shows a pairing code right now. On the PC: HauntBot > Phone app > Show a pairing code." else "Wrong code."
    }
    suspend fun logLines(gate: String, live: Boolean, since: Long): JSONObject? = guild?.let { relay.ask(it, if (live) "live" else "log", JSONObject().put("since", since.toString()), gate = gate, first = true).firstOrNull()?.data }
    suspend fun help(page: Int): JSONObject? = guild?.let { g -> relay.ask(g, "help", JSONObject().put("page", page.toString()), gate = gatesHere().firstOrNull()?.gate, first = true).firstOrNull()?.data }
    suspend fun sounds(): JSONObject? = guild?.let { g -> relay.ask(g, "sounds", gate = gatesHere().firstOrNull()?.gate, ms = 8000, first = true).firstOrNull()?.data }

    override fun onCleared() { relay.stop() }
}
