package com.haunt.companion

import android.app.Application
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.provider.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

// Self-update from the GitHub releases of the Haunt repo (opt-in: "Check for app updates" on the You page).
// Release assets: HauntCompanion-<version>.apk and SHA256SUMS.txt. The APK is installed only if its SHA-256 is in
// that list; Android itself also checks it is signed with the same key as this app, and asks you before installing.
class Updater(private val app: Application) {
    data class Avail(val version: String, val apkUrl: String, val sumsUrl: String?, val apkName: String)
    var available by mutableStateOf<Avail?>(null)
    var status by mutableStateOf("")
    var busy by mutableStateOf(false)
    var dismissed by mutableStateOf(false)
    private var waitingForPermission = false
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val http = OkHttpClient.Builder().connectTimeout(15, TimeUnit.SECONDS).readTimeout(60, TimeUnit.SECONDS).build()

    fun clear() { available = null; status = "" }

    suspend fun check() {
        if (busy) return
        busy = true; status = "Checking github.com..."
        val r = withContext(Dispatchers.IO) { runCatching {
            val req = Request.Builder().url("https://api.github.com/repos/" + BuildConfig.REPO + "/releases/latest")
                .header("accept", "application/vnd.github+json").header("user-agent", "HauntCompanion").build()
            http.newCall(req).execute().use { res -> if (!res.isSuccessful) throw Exception("HTTP " + res.code); JSONObject(res.body!!.string()) }
        } }
        busy = false
        r.onFailure { status = "Could not check for updates (" + it.message + ")." }.onSuccess { o ->
            val ver = o.optString("tag_name").removePrefix("v")
            val assets = o.optJSONArray("assets")
            var apk: Pair<String, String>? = null; var sums: String? = null
            for (i in 0 until (assets?.length() ?: 0)) {
                val a = assets!!.getJSONObject(i); val n = a.optString("name")
                if (n.startsWith("HauntCompanion-") && n.endsWith(".apk")) apk = n to a.optString("browser_download_url")
                if (n == "SHA256SUMS.txt") sums = a.optString("browser_download_url")
            }
            if (newer(ver, BuildConfig.VERSION_NAME) && apk != null) { available = Avail(ver, apk.second, sums, apk.first); dismissed = false; status = "Update available: $ver" }
            else { available = null; status = "App " + BuildConfig.VERSION_NAME + " is the newest version." }
        }
    }

    fun install() {
        val a = available ?: return
        if (busy) return
        if (!app.packageManager.canRequestPackageInstalls()) {
            status = "Allow \"Install unknown apps\" for Haunt Companion, then come back."
            waitingForPermission = true
            app.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + app.packageName)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return
        }
        if (a.sumsUrl == null) { status = "Version ${a.version} has no SHA256SUMS.txt, so it can't be checked. Download it from the release page."; return }
        busy = true; status = "Downloading ${a.version}..."
        scope.launch {
            val r = withContext(Dispatchers.IO) { runCatching {
                val sums = get(a.sumsUrl).toString(Charsets.UTF_8)
                val want = sums.lines().map { it.trim().split(Regex("\\s+"), 2) }.firstOrNull { it.size == 2 && it[1].trimStart('*') == a.apkName }?.get(0)?.lowercase()
                    ?: throw Exception("the APK is not in SHA256SUMS.txt")
                val bytes = get(a.apkUrl)
                val got = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
                if (got != want) throw Exception("the download does not match SHA256SUMS.txt")
                val f = File(app.cacheDir, "update.apk"); f.writeBytes(bytes)
                val pi = app.packageManager.packageInstaller
                val sid = pi.createSession(PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL))
                pi.openSession(sid).use { s ->
                    s.openWrite("app.apk", 0, bytes.size.toLong()).use { out -> out.write(bytes); s.fsync(out) }
                    val intent = Intent(app, InstallReceiver::class.java)
                    val p = PendingIntent.getBroadcast(app, sid, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE)
                    s.commit(p.intentSender)
                }
                f.delete()
            } }
            busy = false
            r.onSuccess { status = "Installing ${a.version}: confirm on the Android prompt." }.onFailure { status = "Update failed: " + it.message }
        }
    }
    fun onResume() { if (waitingForPermission && app.packageManager.canRequestPackageInstalls()) { waitingForPermission = false; install() } }

    private fun get(url: String): ByteArray {
        val req = Request.Builder().url(url).header("user-agent", "HauntCompanion").build()
        http.newCall(req).execute().use { res -> if (!res.isSuccessful) throw Exception("HTTP " + res.code); return res.body!!.bytes() }
    }

    companion object {
        fun newer(a: String, b: String): Boolean {
            val x = a.split(".").map { it.toIntOrNull() ?: 0 }; val y = b.split(".").map { it.toIntOrNull() ?: 0 }
            for (i in 0 until maxOf(x.size, y.size)) { val p = x.getOrElse(i) { 0 }; val q = y.getOrElse(i) { 0 }; if (p != q) return p > q }
            return false
        }
    }
}

// Android's answer to the install: if it needs you to confirm, open its prompt
class InstallReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, i: Intent) {
        if (i.getIntExtra(PackageInstaller.EXTRA_STATUS, -999) == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val confirm = i.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
            ctx.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }
}
