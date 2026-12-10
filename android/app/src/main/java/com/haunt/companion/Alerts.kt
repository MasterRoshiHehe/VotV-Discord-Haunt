package com.haunt.companion

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import org.json.JSONObject

// Phone notifications (1.9.85). HauntBot notices things it already knows (a player's game started, a fear pot opened,
// your Spook Points are full...) and sends a short alert through the relay. To get them while the app is closed, a
// small background service keeps the app's one relay link open (Android shows it as a silent "Haunt alerts" notice;
// that is the rule for background links). No Google/Firebase push: it would need a Firebase project and keys.
// After a dropped link the relay sends what was missed (up to 2 h), so a phone that slept still gets them.

data class AlertKind(val id: String, val label: String, val channel: String, val def: Boolean)

val AlertKinds = listOf(
    AlertKind("online", "A player starts their game (Haunt on)", "Player online", true),
    AlertKind("sale", "Discounts begin on a player", "Discounts", false),           // the heat meter can switch them often
    AlertKind("team", "Team events: fear pots, votes, rituals", "Team events", true),
    AlertKind("reset", "Someone uses Clear all cooldowns", "Cooldowns reset", true),
    AlertKind("full", "Your Spook Points are full (10/10)", "Spook Points full", true),
    AlertKind("night", "Night falls in a player's game, or a nightfall spook starts", "Night", true),
    AlertKind("cd", "A scare you sent is ready again (cooldown over)", "Cooldown over", true),
    AlertKind("mission", "A mission is posted", "Missions", true),
)

object Alerts {
    const val ONGOING_ID = 7001
    private const val CH_LINK = "link"
    val state = MutableStateFlow("Off")

    fun channels(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CH_LINK, "Background link (silent)", NotificationManager.IMPORTANCE_MIN).apply {
            description = "Keeps the link to the relay open so alerts arrive while the app is closed." })
        for (k in AlertKinds) nm.createNotificationChannel(NotificationChannel("al_" + k.id, k.channel, NotificationManager.IMPORTANCE_DEFAULT).apply { description = k.label })
    }
    fun canPost(ctx: Context) = Build.VERSION.SDK_INT < 33 || ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    fun wanted(st: Store) = st.alertsOn && AlertKinds.any { st.alertOn(it.id) } && st.session != null && st.relay.isNotEmpty()

    // start or stop the background link to match the settings (app start, login, logout, a toggle, boot)
    fun sync(ctx: Context) {
        val st = Store(ctx)
        val i = Intent(ctx, AlertService::class.java)
        try {
            if (wanted(st)) { if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i) }
            else ctx.stopService(i)
        } catch (e: Exception) { state.value = "Could not start (" + (e.message ?: "Android said no") + ")" }
    }

    private fun open(ctx: Context): PendingIntent = PendingIntent.getActivity(ctx, 0,
        Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    fun ongoing(ctx: Context): Notification = NotificationCompat.Builder(ctx, CH_LINK).setSmallIcon(R.drawable.ic_notify)
        .setContentTitle("Haunt alerts are on").setContentText("Change them on the You page.").setOngoing(true)
        .setPriority(NotificationCompat.PRIORITY_MIN).setContentIntent(open(ctx)).build()

    @SuppressLint("MissingPermission")
    private fun post(ctx: Context, id: Int, ch: String, title: String, text: String) {
        if (!canPost(ctx)) return
        val n = NotificationCompat.Builder(ctx, ch).setSmallIcon(R.drawable.ic_notify).setContentTitle(title).setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text)).setAutoCancel(true).setContentIntent(open(ctx)).build()
        try { ctx.getSystemService(NotificationManager::class.java).notify(id, n) } catch (_: SecurityException) { }
    }

    // one alert from the relay: switched on? seen already (catch-up repeats, several PCs telling the same)? then show it
    fun show(ctx: Context, o: JSONObject) {
        val st = Store(ctx)
        val k = o.optString("k")
        val kind = AlertKinds.firstOrNull { it.id == k } ?: return
        val at = o.optLong("at")
        if (at > st.alertSince) st.alertSince = at
        if (!st.alertsOn || !st.alertOn(k)) return
        // every HauntBot that knows your wallet sees it fill up: one "full" per 30 min is enough
        if (!st.alertFresh(o.optString("key"), if (k == "full") "full" else null, 30 * 60 * 1000L)) return
        val title = o.optString("title").ifEmpty { kind.channel }
        post(ctx, (k + o.optString("key")).hashCode(), "al_$k", title, o.optString("text"))
    }
    fun test(ctx: Context) { channels(ctx); post(ctx, 7002, "al_team", "Haunt test alert", "If you can read this, phone alerts work.") }
    fun loginGone(ctx: Context) { post(ctx, 7003, "al_team", "Haunt alerts stopped", "Your Discord login ran out. Open the app and log in again.") }
}

class AlertService : Service() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var relay: Relay? = null
    override fun onBind(intent: Intent?): IBinder? = null
    override fun onCreate() { super.onCreate(); Alerts.channels(this) }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val n = Alerts.ongoing(this)
        // startForeground first: Android stops an app that asked for a foreground service and doesn't show one
        if (Build.VERSION.SDK_INT >= 34) startForeground(Alerts.ONGOING_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        else startForeground(Alerts.ONGOING_ID, n)
        val st = Store(this)
        val s = st.session
        if (!Alerts.wanted(st) || s == null) { stopSelf(); return START_NOT_STICKY }
        if (relay == null) {
            val r = Relay(scope, pingSeconds = 120) { o -> onEvent(o) }   // a ping every 2 min (not 25 s) saves battery
            r.onAuthFailed = { Alerts.loginGone(this); stopSelf() }
            relay = r
            r.start(st.relay, s)
            scope.launch { r.state.collect { Alerts.state.value = it } }
        }
        return START_STICKY
    }
    private fun onEvent(o: JSONObject) {
        when (o.optString("op")) {
            "hi" -> relay?.sendJson(JSONObject().put("op", "evsince").put("t", Store(this).alertSince))   // what was missed
            "ev" -> Alerts.show(this, o)
            "evs" -> o.optJSONArray("list")?.let { a -> for (i in 0 until a.length()) Alerts.show(this, a.getJSONObject(i)) }
        }
    }
    override fun onDestroy() { relay?.stop(); relay = null; scope.cancel(); Alerts.state.value = "Off"; super.onDestroy() }
}

// after a restart of the phone or an app update: start the background link again if it is switched on
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, i: Intent) {
        if (i.action == Intent.ACTION_BOOT_COMPLETED || i.action == Intent.ACTION_MY_PACKAGE_REPLACED) Alerts.sync(ctx)
    }
}
