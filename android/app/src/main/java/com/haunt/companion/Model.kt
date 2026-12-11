package com.haunt.companion

import org.json.JSONArray
import org.json.JSONObject

data class Scare(val id: String, val label: String, val price: Int, val fresh: Boolean = false)   // fresh = NEW tag (HauntBot NewSpooks)
data class Tier(val price: Int, val items: List<Scare>)

// What one HauntBot says about its player (q "info")
data class Info(
    val gate: String, val pid: String, val name: String, val player: String, val multi: Boolean, val ver: String, val running: Boolean, val state: String,
    val game: Boolean, val enabled: Boolean, val allowDiscord: Boolean, val modVer: String,
    val me: Boolean, val owner: Boolean, val notify: Boolean, val role: String, val maxDelay: Int, val perFriend: Int, val cooldown: Int,
    val skipMax: String, val voiceSeconds: Int, val clipMb: Int, val emailFrom: List<String>, val help: List<String>,
    val pooled: Set<String>, val noPot: Set<String>, val tiers: List<Tier>, val baseTiers: List<Tier>, val base: Map<String, Int>,
    val others: List<String>, val bot: String, val via: Boolean = false, val viaName: String = "",
) {
    // player: option value for commands ("" = this PC has no player name: the command goes without player:)
    val target: String? get() = player.ifEmpty { null }
    fun price(id: String): Int = tiers.firstOrNull { t -> t.items.any { it.id == id } }?.price ?: -1
    fun label(id: String): String = tiers.flatMap { it.items }.firstOrNull { it.id == id }?.label ?: if (id == "random") "Random scare (varies)" else id
}

fun strList(a: JSONArray?) = (0 until (a?.length() ?: 0)).map { a!!.optString(it) }

private fun tiers(o: JSONObject?, fresh: Set<String> = emptySet()): List<Tier> {
    val t = o?.optJSONArray("t") ?: return emptyList()
    return (0 until t.length()).map { i ->
        val x = t.getJSONObject(i); val p = x.optInt("price", -1); val it = x.optJSONArray("items") ?: JSONArray()
        Tier(p, (0 until it.length()).map { j -> val a = it.getJSONArray(j); Scare(a.getString(0), a.getString(1), p, a.getString(0) in fresh) })
    }
}

fun parseInfo(gate: String, o: JSONObject): Info {
    val b = o.optJSONObject("base")
    val fresh = strList(o.optJSONArray("new")).toSet()   // NEW tag: spooks new in the player's HauntBot build
    return Info(gate, o.optString("pid"), o.optString("name"), o.optString("player"), o.optBoolean("multi"), o.optString("ver"), o.optBoolean("running"),
        o.optString("state"), o.optBoolean("game"), o.optBoolean("enabled"), o.optBoolean("allow_discord", true), o.optString("modver"),
        o.optBoolean("me"), o.optBoolean("owner"), o.optBoolean("notify"), o.optString("role", "Haunter"), o.optInt("max_delay", 600),
        o.optInt("per_friend", 3), o.optInt("cooldown", 10), o.optString("skip_max", "5"), o.optInt("voice_seconds", 10), o.optInt("clip_mb", 8),
        strList(o.optJSONArray("email_from")), strList(o.optJSONArray("help")), strList(o.optJSONArray("pooled")).toSet(), strList(o.optJSONArray("no_pot")).toSet(),
        tiers(o.optJSONObject("tiers"), fresh), tiers(o.optJSONObject("base_tiers"), fresh), b?.keys()?.asSequence()?.associateWith { b.optInt(it) } ?: emptyMap(),
        strList(o.optJSONArray("others")), o.optString("bot"), o.optBoolean("via"), o.optString("via_name"))
}

data class PotOpt(val id: String, val label: String, val sum: Int, val price: Int, val mine: Int, val who: String)
data class Pot(val gate: String, val id: String, val vote: Boolean, val ends: Long, val starter: Boolean, val player: String, val pool: Boolean, val ready: Boolean,
               val confirmed: Boolean, val opts: List<PotOpt>, val playerName: String)
data class Ritual(val gate: String, val id: String, val player: String, val names: List<String>, val need: Int, val joined: Boolean, val playerName: String)
data class Wallet(val have: Int, val max: Int, val pledged: Int)

fun parsePots(gate: String, name: String, o: JSONObject): Triple<List<Pot>, List<Ritual>, Wallet?> {
    val p = o.optJSONArray("pots") ?: JSONArray(); val r = o.optJSONArray("rituals") ?: JSONArray()
    val pots = (0 until p.length()).map { i ->
        val x = p.getJSONObject(i); val op = x.optJSONArray("opts") ?: JSONArray()
        Pot(gate, x.getString("id"), x.optBoolean("vote"), x.optLong("ends"), x.optBoolean("starter"), x.optString("player"), x.optBoolean("pool"), x.optBoolean("ready"),
            x.optBoolean("confirmed"), (0 until op.length()).map { j -> val y = op.getJSONObject(j)
                PotOpt(y.getString("id"), y.optString("label"), y.optInt("sum"), y.optInt("price"), y.optInt("mine"), y.optString("who")) }, name)
    }
    val rits = (0 until r.length()).map { i -> val x = r.getJSONObject(i)
        Ritual(gate, x.getString("id"), x.optString("player"), strList(x.optJSONArray("names")), x.optInt("need", 2), x.optBoolean("joined"), name) }
    val w = if (o.has("have")) Wallet(o.optInt("have"), o.optInt("budget_max"), o.optInt("pledged")) else null
    return Triple(pots, rits, w)
}

// One answer bubble (Discord message): text, buttons, who sent it
data class Btn(val label: String, val customId: String, val style: Int)
data class Msg(val key: String, val gate: String, val from: String, val text: String, val buttons: List<Btn>, val at: Long, val pending: Boolean = false)

fun msgParts(data: JSONObject?): Pair<String, List<Btn>> {
    if (data == null) return "" to emptyList()
    val btns = mutableListOf<Btn>()
    val rows = data.optJSONArray("components") ?: JSONArray()
    for (i in 0 until rows.length()) {
        val cs = rows.optJSONObject(i)?.optJSONArray("components") ?: continue
        for (j in 0 until cs.length()) { val c = cs.getJSONObject(j); if (c.optInt("type") == 2 && c.has("custom_id")) btns += Btn(c.optString("label"), c.getString("custom_id"), c.optInt("style", 2)) }
    }
    var text = data.optString("content", "")
    val embeds = data.optJSONArray("embeds")
    if (embeds != null) for (i in 0 until embeds.length()) {
        val e = embeds.getJSONObject(i)
        text += (if (text.isEmpty()) "" else "\n") + listOf(e.optString("title"), e.optString("description")).filter { it.isNotEmpty() }.joinToString("\n")
    }
    return text to btns
}

// Delay choices: the window's list (now, 30 s ... 10 min), as Discord's delay: text, up to the player's longest delay
val Delays = listOf(0, 30, 60, 90, 120, 180, 300, 600)
fun delayName(d: Int) = if (d == 0) "now" else if (d < 60) "$d s" else (d / 60).toString() + " min" + if (d % 60 > 0) " " + (d % 60) + " s" else ""
fun delayArg(d: Int) = if (d < 60) "${d}s" else (d / 60).toString() + "m" + if (d % 60 > 0) "${d % 60}s" else ""
fun tierName(k: Int) = when { k == Int.MIN_VALUE -> "All prices"; k == Int.MAX_VALUE -> "Random scare"; k < 0 -> "Teases / other"; k == 1 -> "1 point"; else -> "$k points" }
fun pts(c: Int) = if (c < 0) "?" else c.toString() + if (c == 1) " pt" else " pts"
