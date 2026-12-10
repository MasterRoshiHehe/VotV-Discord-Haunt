package com.haunt.companion

import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlin.math.roundToInt

// The Player board (HauntBot window > Player board), stacked for a phone:
// players, info box, find/pick a scare, delay, Send / Skip wait / PANIC, email, Cancel waiting, answers.
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun BoardScreen(vm: AppVm) {
    val gates by vm.relay.gates.collectAsState()
    var panicAsk by remember { mutableStateOf(false) }
    var find by remember { mutableStateOf("") }
    var mailOpen by remember { mutableStateOf(false) }
    var subj by remember { mutableStateOf("") }
    var body by remember { mutableStateOf("") }
    var from by remember { mutableStateOf(-1) }
    val info = vm.selInfo()
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp)) {
        // players
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Players", color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 15.sp, modifier = Modifier.weight(1f))
            Box(Modifier.width(170.dp)) { HCheck("Show me too", vm.showMe) { vm.changeShowMe(it) } }
        }
        val bg = remember(gates, vm.showMe, vm.infos.toMap(), vm.guild) { vm.boardGates() }
        FlowRow {
            for (g in bg) {
                val i = vm.infos[g.gate]
                val label = (i?.name ?: g.name) + (if (vm.isMine(i)) " (you)" else "") + (if (i != null && !i.running) " (stopped)" else if (i != null && !i.game) " (not in game)" else "")
                Chip(label, vm.selected == g.gate) { vm.selected = g.gate; vm.store.lastPlayer = i?.name ?: g.name; vm.statusText = "" }
            }
            if (vm.boardHasEveryone()) Chip("Everyone", vm.selected == "everyone") { vm.selected = "everyone" }
            for (o in vm.othersWithoutLink()) Chip("$o (no phone link)", false, enabled = false) {}
        }
        // info box (the board's right-hand box)
        Box(Modifier.fillMaxWidth().heightIn(min = 120.dp, max = 330.dp).background(C.Log).border(1.dp, C.Line)) {
            Text(rich(vm.statusText.ifEmpty { if (bg.isEmpty()) "Looking for players..." else "Loading..." }), color = C.Text,
                fontFamily = Mono, fontSize = 12.5.sp, lineHeight = 17.sp, modifier = Modifier.verticalScroll(rememberScrollState()).padding(8.dp))
        }
        Spacer(Modifier.height(10.dp))

        // find / pick
        HField(find, { find = it }, "Find a scare", "type a word: light, door, steps... (all prices)",
            keyboard = KeyboardOptions(imeAction = ImeAction.Search))
        LaunchedEffect(find) { if (find.isNotBlank()) { delay(700); if (find.isNotBlank()) { vm.pickQuery = find.trim(); find = ""; vm.sub = "pick" } } }
        Spacer(Modifier.height(6.dp))
        val pickText = vm.pickId?.let { id -> vm.pickLabel } ?: "Pick a scare...  (all prices, tap here)"
        HButton(pickText, if (vm.pickId != null) C.Eye else C.Purple, Modifier.fillMaxWidth()) { vm.pickQuery = ""; vm.sub = "pick" }
        Spacer(Modifier.height(6.dp))
        val maxD = info?.maxDelay ?: 600
        Dropdown("Delay", Delays.filter { it <= maxD }, vm.delaySecs, { delayName(it) }) { vm.delaySecs = it }
        Spacer(Modifier.height(8.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            HButton("Send scare", C.Ecto, Modifier.weight(1.2f)) { vm.pickId?.let { vm.sendScare(it, vm.pickLabel, vm.delaySecs, false) } ?: vm.note("Pick a scare first.") }
            HButton("Skip wait", C.Ecto, Modifier.weight(1f)) { vm.pickId?.let { vm.sendScare(it, vm.pickLabel, vm.delaySecs, true) } ?: vm.note("Pick a scare first.") }
            HButton("PANIC", C.Eye, Modifier.weight(1f), textColor = C.Eye) { if (vm.selected == null) vm.note("Pick a player first.") else panicAsk = true }
        }
        Dim("Skip wait: send it even while on cooldown, +1 point per minute left (max " + (info?.skipMax ?: "5") + ").", Modifier.padding(top = 4.dp), size = 12)
        Spacer(Modifier.height(10.dp))

        // email
        Panel(null) {
            Row(Modifier.fillMaxWidth().clickable { mailOpen = !mailOpen }, verticalAlignment = Alignment.CenterVertically) {
                Text("Send an in-game email", color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 15.sp, modifier = Modifier.weight(1f))
                Text(if (mailOpen) "▴" else "▾", color = C.Dim)
            }
            if (mailOpen) {
                Spacer(Modifier.height(6.dp))
                HField(subj, { subj = it }, "Email subject", maxLen = 80)
                Spacer(Modifier.height(6.dp))
                val froms = listOf(-1) + (info?.emailFrom?.indices?.toList() ?: emptyList())
                Dropdown("From", froms, from, { if (it < 0) "(the player's menu setting)" else info?.emailFrom?.getOrNull(it) ?: "?" }) { from = it }
                Spacer(Modifier.height(6.dp))
                HField(body, { body = it }, "Email text", singleLine = false, minLines = 3, maxLen = 600)
                Spacer(Modifier.height(6.dp))
                HButton("Send email" + if (vm.delaySecs > 0) " (in " + delayName(vm.delaySecs) + ")" else "", C.Purple, Modifier.fillMaxWidth()) {
                    if (subj.isNotBlank() && body.isNotBlank()) { vm.sendEmail(subj, body, from, vm.delaySecs); subj = ""; body = "" } else vm.note("Write a subject and a text first.")
                }
            }
        }
        Spacer(Modifier.height(8.dp))
        HButton("Cancel waiting", C.Line, Modifier.fillMaxWidth()) { vm.cancelWaiting() }
        Spacer(Modifier.height(10.dp))
        Feed(vm)
        Spacer(Modifier.height(16.dp))
    }
    if (panicAsk) Confirm("PANIC", "Stop everything and turn the Haunt mod off for " + (vm.targetName() ?: "?") + "?", "PANIC",
        onYes = { panicAsk = false; vm.panic() }, onNo = { panicAsk = false })
}

// The answers log: HauntBot's replies (with their buttons) and short local notes, newest first
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun Feed(vm: AppVm, max: Int = 40) {
    var now by remember { mutableStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) { while (true) { delay(1000); now = System.currentTimeMillis() } }
    Text("What is happening", color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 15.sp, modifier = Modifier.padding(bottom = 4.dp))
    if (vm.notes.isEmpty() && vm.msgs.isEmpty()) Dim("Answers from the players' games show here.")
    for (n in vm.notes.take(5)) Text(n, color = C.Ecto, fontFamily = Mono, fontSize = 12.5.sp, modifier = Modifier.padding(bottom = 2.dp))
    for (m in vm.msgs.take(max)) {
        Column(Modifier.fillMaxWidth().padding(top = 6.dp).background(C.Log).border(1.dp, if (m.pending) C.Line else C.Purple).padding(8.dp)) {
            Row {
                if (m.from.isNotEmpty()) Text(m.from, color = C.Cyan, fontSize = 12.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f)) else Spacer(Modifier.weight(1f))
                Text(java.text.SimpleDateFormat("HH:mm:ss").format(java.util.Date(m.at)), color = C.Footer, fontSize = 11.sp)
            }
            Text(rich(m.text, now), color = if (m.pending) C.Dim else C.Ecto, fontSize = 14.sp)
            if (m.buttons.isNotEmpty()) FlowRow(Modifier.padding(top = 6.dp)) {
                for (b in m.buttons) Chip(b.label, false, sale = b.style == 3) { vm.press(m, b) }
            }
        }
    }
}

// "Pick a scare": search, price list, scare buttons with "(X% cheaper!)" like the window's pick page
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun PickScreen(vm: AppVm) {
    val info = vm.selInfo()
    var q by remember { mutableStateOf(vm.pickQuery) }
    var tier by remember { mutableStateOf(vm.pickTier) }
    Column(Modifier.fillMaxSize()) {
        PageTop(vm, "Pick a scare")
        Column(Modifier.padding(horizontal = 12.dp)) {
            HCheck("Show discounts (off = base prices)", vm.showSales, C.Gold) { vm.changeShowSales(it) }
            HField(q, { q = it }, null, "type a word: light, door, steps... (searches all prices)",
                keyboard = KeyboardOptions(imeAction = ImeAction.Done))
        }
        if (info == null) { Dim("Pick a player on the board first (their game sets the prices).", Modifier.padding(12.dp)); return@Column }
        val sales = vm.showSales
        val bt = if (sales || info.baseTiers.isEmpty()) info.tiers else info.baseTiers
        val keys = listOf(Int.MIN_VALUE) + bt.map { it.price } + Int.MAX_VALUE
        Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(start = 12.dp, top = 8.dp)) {
            for (k in keys) {
                val n = when (k) { Int.MIN_VALUE -> bt.sumOf { it.items.size }; Int.MAX_VALUE -> 1; else -> bt.first { it.price == k }.items.size }
                Chip(tierName(k) + if (k == Int.MAX_VALUE) "" else "  ($n)", q.isBlank() && tier == k) { tier = k; vm.pickTier = k; q = "" }
            }
        }
        data class Row2(val header: String?, val id: String = "", val label: String = "", val price: Int = 0, val fresh: Boolean = false)
        val rows = remember(q, tier, bt, sales) {
            val out = mutableListOf<Row2>()
            if (q.isNotBlank()) {
                val hits = bt.flatMap { t -> t.items.map { it to Search.score(q, it.label, it.id) } }.filter { it.second > 0 }
                    .sortedWith(compareByDescending<Pair<Scare, Int>> { it.second }.thenBy { it.first.price })
                out += Row2(if (hits.isEmpty()) "Nothing matches \"" + q.trim() + "\"." else hits.size.toString() + " found in all prices")
                hits.forEach { out += Row2(null, it.first.id, it.first.label, it.first.price, it.first.fresh) }
                if (Search.score(q, "Random scare", "random") > 0) out += Row2(null, "random", "Random scare (varies)", -1)
            } else if (tier == Int.MAX_VALUE) { out += Row2("Random scare"); out += Row2(null, "random", "Random scare (varies)", -1) }
            else {
                if (!sales) out += Row2("Base prices (discounts hidden; friends may pay less right now)")
                for (t in bt) {
                    if (tier != Int.MIN_VALUE && t.price != tier) continue
                    out += Row2(tierName(t.price) + if (t.price >= 13) "  (pool spooks: friends chip in with a fear pot)" else "")
                    t.items.forEach { out += Row2(null, it.id, it.label, t.price, it.fresh) }
                }
            }
            out.toList()
        }
        LazyColumn(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
            items(rows) { r ->
                if (r.header != null) Text(r.header, color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 15.sp, modifier = Modifier.padding(top = 12.dp, bottom = 4.dp))
                else {
                    val text = r.label + "  (" + pts(r.price) + ")"
                    val base = info.base[r.id] ?: 0
                    val off = if (sales && r.price > 0 && base > r.price) ((base - r.price) * 100.0 / base).roundToInt() else 0
                    val picked = r.id == vm.pickId
                    val pooled = r.id in info.pooled
                    Box(Modifier.fillMaxWidth().padding(vertical = 3.dp).background(if (off > 0) C.SaleBg else C.Card)
                        .border(1.dp, if (picked) C.Eye else if (off > 0) C.SaleLine else if (pooled) C.Line else C.Purple)
                        .clickable { vm.pickId = r.id; vm.pickLabel = text; vm.sub = null }.padding(horizontal = 12.dp, vertical = 12.dp)) {
                        Text(buildAnnotatedString {
                            if (r.fresh) withStyle(SpanStyle(color = C.NewYellow, fontWeight = FontWeight.Bold)) { append("*NEW* ") }
                            append(text)
                            if (off > 0) withStyle(SpanStyle(color = C.Gold, fontWeight = FontWeight.Bold)) { append("  ($off% cheaper!)") }
                        }, color = if (picked) C.Eye else C.Text, fontSize = 15.sp)
                    }
                }
            }
            item { Spacer(Modifier.height(20.dp)) }
        }
    }
}
