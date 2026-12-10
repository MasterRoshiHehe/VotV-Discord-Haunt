package com.haunt.companion

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

class MainActivity : ComponentActivity() {
    private val vm: AppVm by viewModels()
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        vm.onLink(intent)
        setContent { HauntTheme { App(vm) } }
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        vm.onLink(intent)
    }
    override fun onResume() { super.onResume(); vm.updater.onResume() }
}

// 1.9.85: Android 13+ asks before an app may show notifications. Asked once after login while alerts are on;
// later the You page has a button for it.
@Composable
fun AskNotify(vm: AppVm) {
    val ctx = LocalContext.current
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { vm.notifyAllowed = Alerts.canPost(ctx); vm.alertsSync() }
    LaunchedEffect(vm.alertsOn) {
        if (vm.alertsOn && android.os.Build.VERSION.SDK_INT >= 33 && !Alerts.canPost(ctx) && !vm.store.askedNotify) {
            vm.store.askedNotify = true
            ask.launch(android.Manifest.permission.POST_NOTIFICATIONS)
        }
    }
}

val Tabs = listOf("Haunt", "Team", "Sounds", "How to", "You")

@Composable
fun App(vm: AppVm) {
    val ctx = LocalContext.current
    LaunchedEffect(vm.keepOn) {
        val w = (ctx as Activity).window
        if (vm.keepOn) w.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else w.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }
    Surface(Modifier.fillMaxSize(), color = C.Bg) {
        Column(Modifier.fillMaxSize().systemBarsPadding().imePadding()) {
            UpdateBanner(vm)
            if (vm.me == null) { LoginScreen(vm); return@Column }
            AskNotify(vm)
            val sub = vm.sub
            if (sub != null) {
                BackHandler { vm.sub = null }
                Box(Modifier.weight(1f)) {
                    when (sub) {
                        "pick" -> PickScreen(vm)
                        "pc" -> PcScreen(vm)
                        "servers" -> ServersScreen(vm)
                        "log" -> LogScreen(vm, live = false)
                        "live" -> LogScreen(vm, live = true)
                        "safe" -> SafeScreen(vm)
                        else -> vm.sub = null
                    }
                }
                return@Column
            }
            TopBar(vm)
            Box(Modifier.weight(1f)) {
                when (vm.activeTab) {
                    0 -> BoardScreen(vm)
                    1 -> TeamScreen(vm)
                    2 -> SoundsScreen(vm)
                    3 -> HowToScreen(vm)
                    else -> YouScreen(vm)
                }
            }
            NavigationBar(containerColor = C.Card, tonalElevation = 0.dp, modifier = Modifier.height(58.dp)) {
                Tabs.forEachIndexed { i, t ->
                    NavigationBarItem(selected = vm.activeTab == i, onClick = { vm.activeTab = i },
                        icon = {}, label = { Text(t, fontSize = 13.sp, fontWeight = FontWeight.Bold) },
                        colors = NavigationBarItemDefaults.colors(selectedTextColor = C.Eye, unselectedTextColor = C.Dim, indicatorColor = C.Card))
                }
            }
        }
    }
}

// Title, connection state and the server list
@Composable
fun TopBar(vm: AppVm) {
    val state by vm.relay.state.collectAsState()
    val connected by vm.relay.connected.collectAsState()
    val gates by vm.relay.gates.collectAsState()
    Column(Modifier.fillMaxWidth().background(C.Bg).padding(horizontal = 12.dp, vertical = 6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Image(painterResource(R.drawable.haunter), null, Modifier.size(34.dp))
            Spacer(Modifier.width(8.dp))
            FlickerTitle("Haunt", 28)
            Spacer(Modifier.weight(1f))
            if (vm.activeTab == 0) vm.pointsText()?.let { Text(it, color = C.Gold, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1); Spacer(Modifier.weight(1f)) }
            Text(if (connected) "Connected" else state, color = if (connected) C.Ecto else C.Dim, fontSize = 12.sp, maxLines = 2, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.widthIn(max = 190.dp))
        }
        val gs = remember(gates) { vm.guildsWithHaunt() }
        if (gs.size > 1) Dropdown("Server", gs, vm.guild, { vm.guildName(it) }, Modifier.padding(top = 4.dp)) { vm.pickGuild(it) }
        else if (connected && gs.isEmpty()) Dim("No HauntBot with the phone link is online in your servers right now.", Modifier.padding(top = 4.dp))
    }
}

@Composable
fun LoginScreen(vm: AppVm) {
    val ctx = LocalContext.current
    var relay by remember { mutableStateOf(vm.relayUrl) }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Image(painterResource(R.drawable.haunter), null, Modifier.size(150.dp))
        FlickerTitle("Haunt Companion", 38)
        Spacer(Modifier.height(8.dp))
        Dim("Scare your friends who are playing Voices of the Void with the Haunt mod, from your phone. Everything the HauntBot window and the Discord bot can do.",
            size = 14, color = C.Text)
        Spacer(Modifier.height(16.dp))
        Panel("Log in") {
            Dim("You log in with Discord. The app only learns your name and which servers you are in (Discord's \"identify\" and \"guilds\"). It never sees your password or messages.")
            Spacer(Modifier.height(10.dp))
            if (BuildConfig.DEFAULT_RELAY.isEmpty() || relay != BuildConfig.DEFAULT_RELAY) {
                HField(relay, { relay = it }, "Relay address", "https://...workers.dev")
                Spacer(Modifier.height(8.dp))
            }
            HButton("Log in with Discord", C.Ecto, Modifier.fillMaxWidth()) { vm.setRelay(relay); vm.login(ctx) }
            vm.loginError?.let { Spacer(Modifier.height(8.dp)); Text(it, color = C.Eye, fontSize = 14.sp) }
        }
        Spacer(Modifier.height(12.dp))
        Text("Is this safe?", color = C.Cyan, fontSize = 14.sp, modifier = Modifier.clickable { vm.sub = "safe" }.padding(8.dp))
        Text("App " + BuildConfig.VERSION_NAME, color = C.Footer, fontSize = 12.sp)
    }
    if (vm.sub == "safe") { BackHandler { vm.sub = null }; Box(Modifier.fillMaxSize().background(C.Bg)) { SafeScreen(vm) } }
}

// A red bar at the top when a newer app is out (like the window's out-of-date banner). Tap = update.
@Composable
fun UpdateBanner(vm: AppVm) {
    val u = vm.updater
    val av = u.available ?: return
    if (u.dismissed) return
    Row(Modifier.fillMaxWidth().background(C.Red).clickable { u.install() }.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(if (u.busy) u.status else "Haunt Companion ${av.version} is out. Tap to update.", color = androidx.compose.ui.graphics.Color.White,
            fontWeight = FontWeight.Bold, fontSize = 14.sp, modifier = Modifier.weight(1f))
        if (!u.busy) Text("✕", color = androidx.compose.ui.graphics.Color.White, modifier = Modifier.clickable { u.dismissed = true }.padding(start = 12.dp))
    }
}

// The header of a full page (title + Back), like the window's "Back" pages
@Composable
fun PageTop(vm: AppVm, title: String, extra: @Composable RowScope.() -> Unit = {}) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(title, color = C.Eye, fontSize = 22.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
        extra()
        HButton("Back", C.Purple) { vm.sub = null }
    }
}

@Composable
fun Chip(text: String, on: Boolean, enabled: Boolean = true, sale: Boolean = false, fresh: Boolean = false, onClick: () -> Unit) {
    // NEW tag: yellow *NEW* first (fresh, or a Discord button label that starts with HauntBot's NewMark)
    val mark = "\uD83D\uDFE8 *NEW* "
    val isNew = fresh || text.startsWith(mark)
    val body = if (text.startsWith(mark)) text.substring(mark.length) else text
    Box(Modifier.padding(end = 6.dp, bottom = 6.dp).background(if (sale) C.SaleBg else C.Card)
        .border(1.dp, if (on) C.Eye else if (sale) C.SaleLine else C.Line).clickable(enabled = enabled, onClick = onClick).padding(horizontal = 12.dp, vertical = 9.dp)) {
        Text(androidx.compose.ui.text.buildAnnotatedString {
            if (isNew) { pushStyle(androidx.compose.ui.text.SpanStyle(color = C.NewYellow)); append("*NEW* "); pop() }
            append(body)
        }, color = if (!enabled) C.Footer else if (on) C.Eye else C.Text, fontWeight = FontWeight.Bold, fontSize = 14.sp)
    }
}
