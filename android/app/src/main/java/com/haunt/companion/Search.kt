package com.haunt.companion

// The same scare search as HauntBot (HauntBot.SearchScore, 1.9.33): each typed word scores against the scare's
// name and id. Word start 3, inside 2, letters in order or one typo ("flshlight", "ghsot") 1, no match 0.
// Returns words matched * 10 + score; 0 = no match.
object Search {
    fun score(query: String?, label: String, id: String): Int {
        val words = (query ?: "").lowercase().split(' ', ',', '_', '-').filter { it.isNotEmpty() }
        if (words.isEmpty()) return 1
        val text = (label + " " + id.replace('_', ' ')).lowercase()
        val parts = text.split(' ', ',', '_', '-', '(', ')', ':', '+').filter { it.isNotEmpty() }
        var matched = 0; var score = 0
        for (w in words) {
            val best = if (parts.any { it.startsWith(w) }) 3 else if (text.contains(w)) 2
                else if (w.length >= 3 && parts.any { p -> oneTypo(w, if (p.length > w.length + 1) p.substring(0, w.length) else p) || inOrder(w, p) }) 1 else 0
            if (best > 0) { matched++; score += best }
        }
        return if (matched == 0) 0 else matched * 10 + score
    }
    private fun inOrder(w: String, p: String): Boolean {
        var i = 0
        for (c in p) if (i < w.length && c == w[i]) i++
        return i == w.length && p.length <= w.length * 2
    }
    private fun oneTypo(a: String, b: String): Boolean {
        if (Math.abs(a.length - b.length) > 1) return false
        var i = 0; var j = 0; var d = 0
        while (i < a.length && j < b.length) {
            if (a[i] == b[j]) { i++; j++; continue }
            if (++d > 1) return false
            if (a.length > b.length) i++
            else if (b.length > a.length) j++
            else if (i + 1 < a.length && j + 1 < b.length && a[i] == b[j + 1] && a[i + 1] == b[j]) { i += 2; j += 2 }   // swapped letters
            else { i++; j++ }
        }
        return d + (a.length - i) + (b.length - j) <= 1
    }
}
