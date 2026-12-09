package com.haunt.companion

import android.Manifest
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File

// Discord's /voice (a clip plays in 3D in the player's game) and the soundboard (a sound plays where the player is)
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SoundsScreen(vm: AppVm) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val info = vm.selInfo()
    val secs = info?.voiceSeconds ?: 10
    val file = remember { File(ctx.cacheDir, "clip.m4a") }
    var rec by remember { mutableStateOf<MediaRecorder?>(null) }
    var recLeft by remember { mutableStateOf(0) }
    var clip by remember { mutableStateOf<Pair<ByteArray, String>?>(null) }   // bytes, content type
    var clipName by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var sounds by remember { mutableStateOf<JSONObject?>(null) }
    var vol by remember { mutableStateOf(vm.store.soundVolume) }

    fun stopRec() {
        val r = rec ?: return
        rec = null
        runCatching { r.stop() }.onFailure { vm.note("Recording failed (too short?).") }
        r.release()
        if (file.exists() && file.length() > 0) { clip = file.readBytes() to "audio/mp4"; clipName = "your recording" }
    }
    fun startRec() {
        runCatching {
            file.delete()
            @Suppress("DEPRECATION")
            val r = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(ctx) else MediaRecorder()
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            r.setAudioEncodingBitRate(96000); r.setAudioSamplingRate(44100)
            r.setMaxDuration(secs * 1000)
            r.setOutputFile(file.absolutePath)
            r.setOnInfoListener { _, what, _ -> if (what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED) stopRec() }
            r.prepare(); r.start()
            rec = r; recLeft = secs
            scope.launch { while (rec === r && recLeft > 0) { delay(1000); recLeft-- } }
        }.onFailure { vm.note("Could not record: " + it.message) }
    }
    val mic = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { ok -> if (ok) startRec() else vm.note("The app needs the microphone to record a clip.") }
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { u: Uri? ->
        if (u != null) scope.launch {
            val r = withContext(Dispatchers.IO) { runCatching {
                val type = ctx.contentResolver.getType(u) ?: "audio/mpeg"
                val b = ctx.contentResolver.openInputStream(u)!!.use { s -> s.readBytes() }
                b to type
            } }
            r.onSuccess { if (!it.second.startsWith("audio/")) vm.note("That is not an audio file.") else if (it.first.size > 2 * 1024 * 1024) vm.note("That clip is too big (max 2 MB).") else { clip = it; clipName = "a file" } }
                .onFailure { vm.note("Could not read that file.") }
        }
    }
    DisposableEffect(Unit) { onDispose { rec?.let { runCatching { it.stop() }; it.release() } } }
    LaunchedEffect(vm.guild) { sounds = vm.sounds() }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp)) {
        TargetPicker(vm)
        Spacer(Modifier.height(8.dp))
        Panel("Voice clip") {
            Dim("Record up to $secs s (or pick an audio file). It plays in 3D in the player's game, from somewhere near them.")
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                if (rec == null) HButton("Record", C.Eye, Modifier.weight(1f), textColor = C.Eye) {
                    if (ContextCompat.checkSelfPermission(ctx, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) startRec() else mic.launch(Manifest.permission.RECORD_AUDIO)
                } else HButton("Stop ($recLeft s)", C.Eye, Modifier.weight(1f), textColor = C.Eye) { stopRec() }
                HButton("Pick a file", C.Purple, Modifier.weight(1f), enabled = rec == null) { pick.launch("audio/*") }
            }
            clip?.let { c ->
                Spacer(Modifier.height(6.dp))
                Dim("Ready: $clipName (" + (c.first.size / 1024) + " KB)", color = C.Ecto)
                Row(Modifier.padding(top = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    HButton("Listen", C.Purple, Modifier.weight(1f)) {
                        runCatching {
                            val f = File(ctx.cacheDir, "listen.bin"); f.writeBytes(c.first)
                            MediaPlayer().apply { setDataSource(f.absolutePath); setOnCompletionListener { it.release() }; prepare(); start() }
                        }.onFailure { vm.note("Can't play that here.") }
                    }
                    HButton(if (busy) "Sending..." else "Send clip" + if (vm.delaySecs > 0) " (in " + delayName(vm.delaySecs) + ")" else "", C.Ecto, Modifier.weight(1.4f), enabled = !busy) {
                        busy = true
                        scope.launch {
                            val up = withContext(Dispatchers.IO) { runCatching { vm.relay.uploadClip(c.first, c.second) } }
                            busy = false
                            up.onSuccess { vm.voice(it, vm.delaySecs) }.onFailure { vm.note(it.message ?: "Upload failed.") }
                        }
                    }
                }
            }
            Dim("Delay: " + delayName(vm.delaySecs) + " (change it on Haunt)", Modifier.padding(top = 6.dp), size = 12)
        }
        Spacer(Modifier.height(10.dp))
        Panel("Soundboard") {
            Dim("Tap a sound: it plays in the player's game, where they are. One sound every few seconds.")
            Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
                Text("Volume", color = C.Dim, fontSize = 13.sp)
                Slider(vol, { vol = it }, Modifier.weight(1f).padding(horizontal = 8.dp), onValueChangeFinished = { vm.store.soundVolume = vol },
                    colors = SliderDefaults.colors(thumbColor = C.Purple, activeTrackColor = C.Purple, inactiveTrackColor = C.Line))
                Text((vol * 100).toInt().toString() + "%", color = C.Text, fontSize = 13.sp)
            }
            val s = sounds
            if (s == null) Dim("Loading sounds... (needs a player's HauntBot online)")
            else {
                for ((key, title) in listOf("server" to "This server's sounds", "stock" to "Discord's sounds")) {
                    val a = s.optJSONArray(key) ?: continue
                    if (a.length() == 0) continue
                    Text(title, color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 14.sp, modifier = Modifier.padding(top = 8.dp, bottom = 4.dp))
                    FlowRow {
                        for (i in 0 until a.length()) {
                            val o = a.getJSONObject(i)
                            val name = o.optString("name")
                            Chip((o.optString("emoji").let { if (it.isEmpty() || it == "null") "" else "$it " }) + name, false) { vm.soundboard(o.optString("id"), name) }
                        }
                    }
                }
                HButton("Reload sounds", C.Line, Modifier.padding(top = 6.dp)) { scope.launch { sounds = null; sounds = vm.sounds() } }
            }
        }
        Spacer(Modifier.height(10.dp))
        Feed(vm, 15)
        Spacer(Modifier.height(16.dp))
    }
}

// who gets it (the board's selection)
@Composable
fun TargetPicker(vm: AppVm) {
    val gates by vm.relay.gates.collectAsState()
    val bg = remember(gates, vm.showMe, vm.infos.toMap()) { vm.boardGates() }
    val items = bg.map { it.gate } + if (vm.boardHasEveryone()) listOf("everyone") else emptyList()
    if (items.isEmpty()) { Dim("No player to send to right now.", Modifier.padding(top = 8.dp)); return }
    Dropdown("Player", items, vm.selected, { if (it == "everyone") "Everyone" else vm.infos[it]?.name ?: bg.firstOrNull { g -> g.gate == it }?.name ?: "?" }) { vm.selected = it }
}
