package com.haunt.companion

import org.junit.Assert.*
import org.junit.Test

class SearchTest {
    @Test fun empty() = assertEquals(1, Search.score("", "Lights out", "lights_out"))
    @Test fun wordStart() = assertTrue(Search.score("light", "Lights out", "lights_out") > Search.score("ight", "Lights out", "lights_out"))
    @Test fun typo() = assertTrue(Search.score("flshlight", "Flashlight flicker", "flashlight_flicker") > 0)
    @Test fun none() = assertEquals(0, Search.score("zzzz", "Lights out", "lights_out"))
    @Test fun moreWords() = assertTrue(Search.score("lights out", "Lights out", "lights_out") > Search.score("lights", "Lights out", "lights_out"))
    @Test fun versions() { assertTrue(Updater.newer("1.9.81", "1.9.80")); assertFalse(Updater.newer("1.9.80", "1.9.80")); assertTrue(Updater.newer("1.10.0", "1.9.99")) }
    @Test fun delays() { assertEquals("90s".let { "1m30s" }, delayArg(90)); assertEquals("30s", delayArg(30)); assertEquals("5m", delayArg(300)) }
}
