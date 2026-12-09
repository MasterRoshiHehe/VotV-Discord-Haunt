package com.haunt.companion

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.json.JSONObject

// "How to haunt" (window button) = Discord's /haunt-help: the same pages, read live from a player's HauntBot
@Composable
fun HowToScreen(vm: AppVm) {
    val ctx = LocalContext.current
    var page by remember { mutableStateOf(0) }
    var data by remember { mutableStateOf<JSONObject?>(null) }
    var tried by remember { mutableStateOf(false) }
    LaunchedEffect(page, vm.guild) { tried = false; data = vm.help(page); tried = true }
    Column(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
        val titles = data?.optJSONArray("titles")?.let { strList(it) } ?: vm.infos.values.firstOrNull()?.help ?: emptyList()
        Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(top = 4.dp)) {
            titles.forEachIndexed { i, t -> Chip((i + 1).toString() + ". " + t, i == page) { page = i } }
        }
        val text = data?.optString("text") ?: if (tried) "These pages come from a player's HauntBot. None is online in this server right now." else "Loading..."
        Box(Modifier.weight(1f).fillMaxWidth()) {
            Text(rich(text), color = C.Text, fontSize = 15.sp, lineHeight = 21.sp, modifier = Modifier.verticalScroll(rememberScrollState()).padding(vertical = 8.dp))
        }
        Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            HButton("Back", C.Purple, Modifier.weight(1f), enabled = page > 0) { page-- }
            HButton("Copy this page", C.Ecto, Modifier.weight(1.3f), enabled = data != null) {
                (ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(ClipData.newPlainText("Haunt", text))
                vm.note("Page copied.")
            }
            HButton("Next", C.Purple, Modifier.weight(1f), enabled = page < titles.size - 1) { page++ }
        }
    }
}
