package com.haunt.companion

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

// Settings on this phone. The login key is encrypted with a key kept in Android's Keystore (it never leaves the
// phone's secure hardware where there is one); no cloud backup (see res/xml/no_backup.xml).
class Store(ctx: Context) {
    private val p = ctx.getSharedPreferences("haunt", Context.MODE_PRIVATE)

    var relay: String
        get() = p.getString("relay", null) ?: BuildConfig.DEFAULT_RELAY
        set(v) = p.edit().putString("relay", v.trim().trimEnd('/')).apply()
    var session: String?
        get() = p.getString("session", null)?.let { runCatching { decrypt(it) }.getOrNull() }
        set(v) { if (v == null) p.edit().remove("session").apply() else p.edit().putString("session", encrypt(v)).apply() }
    var loginState: String?
        get() = p.getString("login_state", null)
        set(v) = p.edit().putString("login_state", v).apply()
    var guild: String?
        get() = p.getString("guild", null)
        set(v) = p.edit().putString("guild", v).apply()
    var showMe: Boolean
        get() = p.getBoolean("show_me", false)
        set(v) = p.edit().putBoolean("show_me", v).apply()
    var showSales: Boolean
        get() = p.getBoolean("show_sales", true)
        set(v) = p.edit().putBoolean("show_sales", v).apply()
    var checkUpdates: Boolean
        get() = p.getBoolean("check_updates", false)
        set(v) = p.edit().putBoolean("check_updates", v).apply()
    var keepScreenOn: Boolean
        get() = p.getBoolean("keep_on", false)
        set(v) = p.edit().putBoolean("keep_on", v).apply()
    var soundVolume: Float
        get() = p.getFloat("sb_vol", 1f)
        set(v) = p.edit().putFloat("sb_vol", v).apply()
    var lastPlayer: String?
        get() = p.getString("last_player", null)
        set(v) = p.edit().putString("last_player", v).apply()

    private fun key(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry("haunt_session", null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        g.init(KeyGenParameterSpec.Builder("haunt_session", KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        return g.generateKey()
    }
    private fun encrypt(s: String): String {
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }
        val out = c.doFinal(s.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(c.iv, Base64.NO_WRAP) + ":" + Base64.encodeToString(out, Base64.NO_WRAP)
    }
    private fun decrypt(s: String): String {
        val (iv, data) = s.split(":", limit = 2)
        val c = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP))) }
        return String(c.doFinal(Base64.decode(data, Base64.NO_WRAP)), Charsets.UTF_8)
    }
}

// What the session key says about you (the relay signs it; the app only reads its middle part)
data class Me(val id: String, val name: String, val username: String, val guilds: List<String>, val guildNames: Map<String, String>, val exp: Long)

fun readMe(session: String?): Me? = runCatching {
    val body = session!!.substringBefore('.')
    val o = org.json.JSONObject(String(Base64.decode(body, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP), Charsets.UTF_8))
    val g = o.getJSONArray("g")
    val gn = o.optJSONObject("gn")
    Me(o.getString("u"), o.optString("n"), o.optString("un"), (0 until g.length()).map { g.getString(it) },
        gn?.keys()?.asSequence()?.associateWith { gn.getString(it) } ?: emptyMap(), o.getLong("exp"))
}.getOrNull()
