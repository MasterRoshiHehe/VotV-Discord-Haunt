package com.haunt.companion

import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import okhttp3.*
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

data class Gate(val gate: String, val pid: String, val name: String, val ver: String, val guilds: List<String>)

// One answer to a question: which HauntBot (gate) said it, and its data
data class Answer(val gate: String, val name: String, val data: JSONObject?)

// The phone's one connection to the relay. Questions ("q") are answered by every HauntBot of the server, each for
// its own player; commands ("ix") are Discord-style interactions whose answers arrive as "cb" and "wh" events.
class Relay(private val scope: CoroutineScope, pingSeconds: Long = 25, private val onEvent: (JSONObject) -> Unit) {
    val http: OkHttpClient = OkHttpClient.Builder().connectTimeout(15, TimeUnit.SECONDS).readTimeout(30, TimeUnit.SECONDS)
        .pingInterval(pingSeconds, TimeUnit.SECONDS).build()
    val state = MutableStateFlow("Not connected")
    val connected = MutableStateFlow(false)
    val gates = MutableStateFlow<List<Gate>>(emptyList())
    private var ws: WebSocket? = null
    private var url = ""; private var session = ""
    private var job: Job? = null
    private val rid = AtomicInteger(1)
    private val waits = ConcurrentHashMap<Int, CompletableDeferred<JSONObject>>()
    private val answers = ConcurrentHashMap<Int, MutableList<Answer>>()
    @Volatile private var wanted = false
    var onAuthFailed: (() -> Unit)? = null

    fun start(relayUrl: String, sess: String) {
        url = relayUrl.trimEnd('/'); session = sess; wanted = true
        job?.cancel()
        job = scope.launch(Dispatchers.IO) { loop() }
    }
    fun stop() { wanted = false; job?.cancel(); ws?.close(1000, "bye"); ws = null; connected.value = false; state.value = "Not connected" }

    private suspend fun loop() {
        var wait = 2000L
        while (wanted && currentCoroutineContext().isActive) {
            val done = CompletableDeferred<String>()
            state.value = "Connecting to the relay..."
            val wsUrl = (if (url.startsWith("https://")) "wss://" + url.removePrefix("https://") else "ws://" + url.removePrefix("http://")) + "/ws/phone"
            val req = Request.Builder().url(wsUrl).header("authorization", "Bearer $session").build()
            ws = http.newWebSocket(req, object : WebSocketListener() {
                override fun onOpen(webSocket: WebSocket, response: Response) { connected.value = true; state.value = "Connected"; wait = 2000L }
                override fun onMessage(webSocket: WebSocket, text: String) { runCatching { handle(JSONObject(text)) } }
                override fun onClosed(webSocket: WebSocket, code: Int, reason: String) { done.complete("closed") }
                override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                    if (response?.code == 401) done.complete("401") else done.complete(t.message ?: "network")
                }
            })
            val why = done.await()
            connected.value = false
            waits.values.forEach { it.cancel() }
            if (why == "401") { state.value = "Your login ran out. Log in again."; wanted = false; onAuthFailed?.invoke(); return }
            state.value = "Not connected ($why). Trying again..."
            delay(wait); wait = (wait * 2).coerceAtMost(30000L)
        }
    }

    private fun handle(o: JSONObject) {
        when (o.optString("op")) {
            "hi", "gates" -> gates.value = parseGates(o.optJSONArray("gates"))
            "qs", "ixs", "err" -> waits.remove(o.optInt("rid"))?.complete(o)
            "qr" -> {
                val r = o.optInt("rid"); val f = o.optJSONObject("from")
                answers[r]?.add(Answer(f?.optString("gate") ?: "", f?.optString("name") ?: "", o.optJSONObject("data")))
            }
        }
        if (o.optString("op") != "qr") onEvent(o)
    }
    private fun parseGates(a: JSONArray?): List<Gate> = (0 until (a?.length() ?: 0)).map { i ->
        val g = a!!.getJSONObject(i); val gs = g.optJSONArray("guilds")
        Gate(g.getString("gate"), g.optString("pid"), g.optString("name"), g.optString("ver"), (0 until (gs?.length() ?: 0)).map { gs!!.getString(it) })
    }

    private fun send(o: JSONObject): Boolean = ws?.send(o.toString()) ?: false
    fun sendJson(o: JSONObject): Boolean = send(o)   // 1.9.85 alerts: "evsince"

    // Ask every HauntBot of the server (or one: gate) and collect the answers for up to ms
    suspend fun ask(guild: String, q: String, args: JSONObject = JSONObject(), gate: String? = null, ms: Long = 4000, first: Boolean = false): List<Answer> {
        val r = rid.incrementAndGet()
        val d = CompletableDeferred<JSONObject>(); waits[r] = d
        val list = java.util.Collections.synchronizedList(mutableListOf<Answer>()); answers[r] = list
        try {
            if (!send(JSONObject().put("op", "q").put("rid", r).put("guild", guild).put("q", q).put("args", args).apply { if (gate != null) put("gate", gate) })) return emptyList()
            val s = withTimeoutOrNull(5000) { d.await() } ?: return emptyList()
            val n = s.optInt("gates")
            if (n == 0) return emptyList()
            val until = System.currentTimeMillis() + ms
            while (System.currentTimeMillis() < until) {
                if (list.size >= n || (first && list.isNotEmpty())) break
                delay(50)
            }
            return list.toList()
        } finally { waits.remove(r); answers.remove(r) }
    }

    // A Discord-style interaction. Returns the interaction id (its answers arrive as events) or an error text.
    suspend fun interact(guild: String, type: Int, data: JSONObject, gate: String? = null, msg: String? = null): Pair<String?, String?> {
        val r = rid.incrementAndGet()
        val d = CompletableDeferred<JSONObject>(); waits[r] = d
        try {
            val o = JSONObject().put("op", "ix").put("rid", r).put("guild", guild).put("ix", JSONObject().put("type", type).put("data", data))
            if (gate != null) o.put("gate", gate)
            if (msg != null) o.put("msg", msg)
            if (!send(o)) return null to "Not connected to the relay."
            val s = withTimeoutOrNull(6000) { d.await() } ?: return null to "The relay did not answer."
            if (s.optString("op") == "err") return null to s.optString("text")
            if (s.optInt("gates") == 0) return null to "No HauntBot with the phone link is online in this server right now."
            return s.optString("iid") to null
        } finally { waits.remove(r) }
    }

    // Voice clip upload: the relay keeps it 20 minutes for the player's HauntBot to download
    fun uploadClip(bytes: ByteArray, contentType: String): JSONObject {
        val req = Request.Builder().url("$url/clip").header("authorization", "Bearer $session")
            .post(bytes.toRequestBody(contentType.toMediaType())).build()
        http.newCall(req).execute().use { r ->
            val body = r.body?.string() ?: ""
            if (!r.isSuccessful) throw Exception(if (r.code == 413) "That clip is too big (max 2 MB)." else if (r.code == 401) "Log in again." else "Upload failed (HTTP ${r.code}).")
            return JSONObject(body)
        }
    }
}
