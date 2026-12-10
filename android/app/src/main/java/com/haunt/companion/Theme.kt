package com.haunt.companion

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlin.random.Random

// The HauntBot window's colours (HauntForm), so the app looks like the PC app.
object C {
    val Bg = Color(0xFF0C0812); val Card = Color(0xFF181022); val Line = Color(0xFF462864)
    val Text = Color(0xFFE1D7EB); val Dim = Color(0xFF9687AA); val Purple = Color(0xFFA050DC)
    val Eye = Color(0xFFEB285A); val Ecto = Color(0xFF6EDCAA); val Cyan = Color(0xFF5AC8EB)
    val NewYellow = Color(0xFFFFEB00)   // NEW tag (user 2026-12-10), same as the window's NewYellow
    val Gold = Color(0xFFFFC83C); val SaleBg = Color(0xFF301A48); val SaleLine = Color(0xFFBE7DF0)
    val Box = Color(0xFF08050C); val Log = Color(0xFF06040A); val Hover = Color(0xFF2D1941)
    val Green = Color(0xFF50E66E); val Footer = Color(0xFF6E5F82); val Red = Color(0xFFC8141E)
}
val Creepy = FontFamily(Font(R.font.creepster))
val Mono = FontFamily.Monospace

@Composable
fun HauntTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(primary = C.Purple, secondary = C.Ecto, background = C.Bg, surface = C.Card, onSurface = C.Text,
            onBackground = C.Text, error = C.Eye, surfaceVariant = C.Card, onSurfaceVariant = C.Dim, outline = C.Line),
        content = content)
}

// "HauntBot" in a creepy font, flickering like the window title (dark red for a moment, now and then)
@Composable
fun FlickerTitle(text: String, size: Int = 40) {
    var col by remember { mutableStateOf(C.Eye) }
    LaunchedEffect(Unit) {
        while (true) {
            delay(90)
            val r = Random.nextDouble()
            col = if (r < 0.04) Color(0xFF280814) else if (r < 0.08) Color(0xFF781432) else C.Eye
        }
    }
    Text(text, color = col, fontFamily = Creepy, fontSize = size.sp, lineHeight = (size + 4).sp)
}

@Composable
fun Panel(title: String? = null, modifier: Modifier = Modifier, titleColor: Color = C.Purple, content: @Composable ColumnScope.() -> Unit) {
    Column(modifier.fillMaxWidth().background(C.Card).border(1.dp, C.Line).padding(10.dp)) {
        if (title != null) Text(title, color = titleColor, fontWeight = FontWeight.Bold, fontSize = 15.sp, modifier = Modifier.padding(bottom = 6.dp))
        content()
    }
}

@Composable
fun HButton(text: String, border: Color = C.Purple, modifier: Modifier = Modifier, textColor: Color = C.Text, enabled: Boolean = true, onClick: () -> Unit) {
    OutlinedButton(onClick = onClick, enabled = enabled, modifier = modifier.heightIn(min = 44.dp), shape = RoundedCornerShape(2.dp),
        border = BorderStroke(1.dp, if (enabled) border else C.Line),
        colors = ButtonDefaults.outlinedButtonColors(containerColor = C.Card, contentColor = textColor, disabledContentColor = C.Dim),
        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp)) {
        Text(text, fontWeight = FontWeight.Bold, fontSize = 14.sp, textAlign = TextAlign.Center)
    }
}

@Composable
fun HCheck(text: String, checked: Boolean, color: Color = C.Text, enabled: Boolean = true, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(enabled = enabled) { onChange(!checked) }.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        Checkbox(checked = checked, onCheckedChange = if (enabled) onChange else null, enabled = enabled,
            colors = CheckboxDefaults.colors(checkedColor = C.Purple, uncheckedColor = C.Dim, checkmarkColor = C.Text))
        Text(text, color = if (enabled) color else C.Dim, fontSize = 14.sp)
    }
}

@Composable
fun HField(value: String, onChange: (String) -> Unit, label: String? = null, hint: String = "", modifier: Modifier = Modifier, singleLine: Boolean = true,
           minLines: Int = 1, maxLen: Int = 2000, password: Boolean = false, keyboard: KeyboardOptions = KeyboardOptions.Default) {
    Column(modifier) {
        if (label != null) Text(label, color = C.Dim, fontSize = 13.sp, modifier = Modifier.padding(bottom = 2.dp))
        OutlinedTextField(value = value, onValueChange = { onChange(it.take(maxLen)) }, singleLine = singleLine, minLines = minLines,
            placeholder = { Text(hint, color = C.Footer, fontSize = 14.sp) }, modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(2.dp),
            visualTransformation = if (password) PasswordVisualTransformation() else VisualTransformation.None, keyboardOptions = keyboard,
            textStyle = LocalTextStyle.current.copy(color = C.Cyan, fontSize = 15.sp),
            colors = OutlinedTextFieldDefaults.colors(focusedContainerColor = C.Box, unfocusedContainerColor = C.Box, focusedBorderColor = C.Purple,
                unfocusedBorderColor = C.Line, cursorColor = C.Cyan))
    }
}

@Composable
fun Dim(text: String, modifier: Modifier = Modifier, size: Int = 13, color: Color = C.Dim, italic: Boolean = false) {
    Text(text, color = color, fontSize = size.sp, modifier = modifier, fontStyle = if (italic) FontStyle.Italic else FontStyle.Normal)
}

// A box like the window's info and log boxes (dark, monospace)
@Composable
fun LogBox(text: String, modifier: Modifier = Modifier, color: Color = C.Text) {
    Box(modifier.fillMaxWidth().background(C.Log).border(1.dp, C.Line).padding(8.dp)) {
        Text(text, color = color, fontFamily = Mono, fontSize = 12.5.sp, lineHeight = 17.sp)
    }
}

// Discord-style text from HauntBot answers: **bold**, <t:unix:R> -> "in 2 min"
fun rich(s: String, nowMs: Long = System.currentTimeMillis()) = buildAnnotatedString {
    val t = Regex("<t:(\\d+):[A-Za-z]>").replace(s) { m ->
        val secs = m.groupValues[1].toLong() - nowMs / 1000
        if (secs <= 0) "now" else "in " + span(secs.toInt())
    }
    var bold = false
    for (part in t.split("**")) {
        if (bold) withStyle(SpanStyle(fontWeight = FontWeight.Bold, color = C.Text)) { append(part) } else append(part)
        bold = !bold
    }
}
fun span(s: Int): String = if (s < 60) "$s s" else (s / 60).toString() + " min" + if (s % 60 == 0) "" else " " + (s % 60) + " s"

@Composable
fun <T> Dropdown(label: String?, items: List<T>, selected: T?, name: (T) -> String, modifier: Modifier = Modifier, onPick: (T) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Column(modifier) {
        if (label != null) Text(label, color = C.Dim, fontSize = 13.sp, modifier = Modifier.padding(bottom = 2.dp))
        Box {
            Row(Modifier.fillMaxWidth().background(C.Card).border(1.dp, C.Line).clickable { open = true }.padding(horizontal = 10.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Text(if (selected != null) name(selected) else "", color = C.Text, fontSize = 14.sp, modifier = Modifier.weight(1f))
                Text("▾", color = C.Dim)
            }
            DropdownMenu(expanded = open, onDismissRequest = { open = false }, modifier = Modifier.background(C.Card)) {
                for (it in items) DropdownMenuItem(text = { Text(name(it), color = if (it == selected) C.Eye else C.Text) }, onClick = { open = false; onPick(it) })
            }
        }
    }
}

@Composable
fun Confirm(title: String, text: String, yes: String = "Yes", onYes: () -> Unit, onNo: () -> Unit) {
    AlertDialog(onDismissRequest = onNo, containerColor = C.Card, titleContentColor = C.Eye, textContentColor = C.Text,
        title = { Text(title) }, text = { Text(text) },
        confirmButton = { TextButton(onClick = onYes) { Text(yes, color = C.Eye, fontWeight = FontWeight.Bold) } },
        dismissButton = { TextButton(onClick = onNo) { Text("No", color = C.Dim) } })
}
