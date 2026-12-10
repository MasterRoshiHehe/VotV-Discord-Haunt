package com.haunt.companion

import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay

// Team scares (Discord's /haunt-pot, /haunt-vote, /haunt-ritual and their buttons): open ones to join, and new ones to start.
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun TeamScreen(vm: AppVm) {
    var now by remember { mutableStateOf(System.currentTimeMillis() / 1000) }
    LaunchedEffect(Unit) { vm.refreshPots(); while (true) { delay(1000); now = System.currentTimeMillis() / 1000 } }
    val gates by vm.relay.gates.collectAsState()
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp)) {
        // wallets
        Panel("Your Spook Points") {
            if (vm.wallets.isEmpty()) Dim("Shows here once a player's HauntBot answers.")
            for ((g, w) in vm.wallets) {
                val n = vm.infos[g]?.name ?: gates.firstOrNull { it.gate == g }?.name ?: "?"
                Text("$n's game: ${w.have}/${w.max}" + if (w.pledged > 0) "  (${w.pledged} in pots)" else "", color = C.Text, fontSize = 14.sp)
            }
            Dim("Each player's game keeps your own points; they refill over time.", Modifier.padding(top = 4.dp), size = 12)
        }
        Spacer(Modifier.height(10.dp))

        // open pots and votes
        Text("Open fear pots and votes", color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        if (vm.pots.isEmpty()) Dim("None open right now.", Modifier.padding(vertical = 4.dp))
        for (p in vm.pots) {
            Panel(null, Modifier.padding(top = 6.dp)) {
                val left = (p.ends - now).toInt()
                Text((if (p.vote) "Fear vote" else "Fear pot: " + p.opts.firstOrNull()?.label) + " for " + p.playerName, color = C.Eye, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                Dim(if (left > 0) "closes in " + span(left) else "closing...")
                for ((i, o) in p.opts.withIndex()) {
                    Text((if (p.vote) o.label + ": " else "") + o.sum + "/" + o.price + " points" + (if (o.mine > 0) "  (you: " + o.mine + ")" else ""),
                        color = C.Text, fontSize = 14.sp, modifier = Modifier.padding(top = 4.dp))
                    if (o.who.isNotEmpty()) Dim(o.who, size = 12)
                    if (p.vote) HButton("+1 point on " + o.label, C.Purple, Modifier.fillMaxWidth().padding(top = 2.dp)) { vm.pressId(p.gate, "pot:" + p.id + ":" + i + ":" + p.player, "+1 point") }
                }
                FlowRow(Modifier.padding(top = 6.dp)) {
                    if (!p.vote) Chip("+1 point", false) { vm.pressId(p.gate, "pot:" + p.id + ":0:" + p.player, "+1 point") }
                    Chip("Take my points back", false) { vm.pressId(p.gate, "pot:" + p.id + ":x:" + p.player, "Take my points back") }
                    if (p.pool && p.ready && !p.confirmed) {
                        if (p.starter) Dim("Price reached: a second friend has to confirm.")
                        else Chip("Confirm", false, sale = true) { vm.pressId(p.gate, "pot:" + p.id + ":c:" + p.player, "Confirm") }
                    }
                }
            }
        }
        Spacer(Modifier.height(10.dp))
        Text("Rituals", color = C.Purple, fontWeight = FontWeight.Bold, fontSize = 15.sp)
        if (vm.rituals.isEmpty()) Dim("None open right now.", Modifier.padding(vertical = 4.dp))
        for (r in vm.rituals) Panel(null, Modifier.padding(top = 6.dp)) {
            Text("Ritual for " + r.playerName + ": " + r.names.size + "/" + r.need, color = C.Eye, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            if (r.names.isNotEmpty()) Dim(r.names.joinToString(", "))
            if (!r.joined) HButton("Join the ritual", C.Purple, Modifier.fillMaxWidth().padding(top = 6.dp)) { vm.pressId(r.gate, "ritual:" + r.id + ":" + r.player, "Join the ritual") }
            else Dim("You are in.", Modifier.padding(top = 4.dp), color = C.Ecto)
        }
        Spacer(Modifier.height(14.dp))
        StartTeam(vm)
        Spacer(Modifier.height(10.dp))
        Feed(vm, 15)
        Spacer(Modifier.height(16.dp))
    }
}

@Composable
private fun StartTeam(vm: AppVm) {
    val gates by vm.relay.gates.collectAsState()
    val targets = remember(gates, vm.infos.toMap()) { vm.gatesHere().filter { !vm.isMine(vm.infos[it.gate]) && vm.infos[it.gate] != null } }
    var gate by remember { mutableStateOf<String?>(null) }
    if (gate == null || targets.none { it.gate == gate }) gate = targets.firstOrNull()?.gate
    val info = gate?.let { vm.infos[it] }
    var kind by remember { mutableStateOf(0) }
    var pot by remember { mutableStateOf<Scare?>(null) }
    val vote = remember { mutableStateListOf<Scare>() }
    Panel("Start one") {
        if (targets.isEmpty()) { Dim("No other player with the phone link is online in this server."); return@Panel }
        Dropdown("Player", targets.map { it.gate }, gate, { g -> vm.infos[g]?.name ?: "?" }) { gate = it; pot = null; vote.clear() }
        Spacer(Modifier.height(6.dp))
        Dropdown("What", listOf(0, 1, 2), kind, { listOf("Fear pot (friends chip in)", "Fear vote (2 or 3 scares)", "Ritual (friends join, then it fires)")[it] }) { kind = it }
        Spacer(Modifier.height(6.dp))
        if (info == null) return@Panel
        val all = info.tiers.flatMap { it.items }.filter { it.id !in info.noPot }
        when (kind) {
            0 -> {
                ScareFinder(all, pot?.let { listOf(it) } ?: emptyList(), all.filter { it.id in info.pooled }) { pot = it }
                HButton("Open the fear pot" + (pot?.let { " (" + pts(it.price) + ")" } ?: ""), C.Ecto, Modifier.fillMaxWidth().padding(top = 6.dp), enabled = pot != null) {
                    pot?.let { vm.openPot(it.id, info.gate) }
                }
            }
            1 -> {
                ScareFinder(all, vote, all.filter { it.id in info.pooled }) { s -> if (s in vote) vote.remove(s) else if (vote.size < 3) vote.add(s) }
                Dim("Picked: " + (if (vote.isEmpty()) "none" else vote.joinToString(", ") { it.label }), Modifier.padding(top = 4.dp))
                HButton("Open the fear vote", C.Ecto, Modifier.fillMaxWidth().padding(top = 6.dp), enabled = vote.size >= 2) { vm.openVote(vote.map { it.id }, info.gate); vote.clear() }
            }
            else -> {
                Dim("A ritual needs several friends to join before it happens.")
                HButton("Start a ritual", C.Ecto, Modifier.fillMaxWidth().padding(top = 6.dp)) { vm.ritual(info.gate) }
            }
        }
    }
}

// a search box with the best matches as buttons
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ScareFinder(all: List<Scare>, picked: List<Scare>, suggest: List<Scare> = emptyList(), onPick: (Scare) -> Unit) {
    var q by remember { mutableStateOf("") }
    HField(q, { q = it }, "Scare", "type a word: light, door, steps...")
    val hits = remember(q, all, suggest) {
        if (q.isBlank()) suggest else all.map { it to Search.score(q, it.label, it.id) }.filter { it.second > 0 }
            .sortedWith(compareByDescending<Pair<Scare, Int>> { it.second }.thenBy { it.first.price }).take(8).map { it.first }
    }
    FlowRow(Modifier.padding(top = 6.dp)) {
        for (s in (picked + hits).distinct()) Chip(s.label + " (" + pts(s.price) + ")", s in picked, fresh = s.fresh) { onPick(s) }
    }
}
