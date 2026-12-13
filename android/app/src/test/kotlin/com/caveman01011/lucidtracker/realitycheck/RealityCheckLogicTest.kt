package com.caveman01011.lucidtracker.realitycheck

import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RealityCheckLogicTest {
    private val all = Trigger.entries.toSet()
    private val zone = ZoneId.of("Europe/Paris")

    private fun match(
        pkg: String,
        category: String? = "msg",
        ongoing: Boolean = false,
        summary: Boolean = false,
        enabled: Set<Trigger> = all,
    ) = TriggerMatcher.match(pkg, category, ongoing, summary, "com.caveman01011.lucidtracker", "com.example.sms", enabled)

    @Test fun callsMatchByCategoryFromAnyApp() {
        assertEquals(Trigger.CALLS, match("com.google.android.dialer", category = "call", ongoing = true))
        assertEquals(Trigger.CALLS, match("com.whatsapp", category = "call"))
        assertEquals(Trigger.CALLS, match("com.samsung.android.incallui", category = "missed_call"))
    }

    @Test fun messagingAppsMatchByPackage() {
        assertEquals(Trigger.WHATSAPP, match("com.whatsapp"))
        assertEquals(Trigger.SMS, match("com.example.sms", category = null))
        assertEquals(Trigger.SMS, match("com.google.android.apps.messaging"))
        assertEquals(Trigger.OTHER_MESSAGING, match("org.telegram.messenger"))
    }

    @Test fun ignoresOwnSummariesOngoingAndUnknown() {
        assertNull(match("com.caveman01011.lucidtracker", category = "call"))
        assertNull(match("com.whatsapp", summary = true))
        assertNull(match("com.whatsapp", ongoing = true))
        assertNull(match("com.spotify.music"))
    }

    @Test fun respectsEnabledTriggers() {
        assertNull(match("com.whatsapp", enabled = setOf(Trigger.SMS)))
        assertNull(match("com.google.android.dialer", category = "call", enabled = setOf(Trigger.WHATSAPP)))
    }

    @Test fun windowHandlesOvernightAndAllDay() {
        assertTrue(Gate.inWindow(600, 600, 1260))
        assertFalse(Gate.inWindow(1260, 600, 1260))
        assertTrue(Gate.inWindow(1380, 1320, 120))
        assertTrue(Gate.inWindow(60, 1320, 120))
        assertFalse(Gate.inWindow(600, 1320, 120))
        assertTrue(Gate.inWindow(5, 0, 0))
    }

    @Test fun gateEnforcesCooldownAndCap() {
        val c = RealityCheckConfig(enabled = true, cooldownMinutes = 30, dailyCap = 3)
        val now = 10_000_000_000L
        assertTrue(Gate.allowed(c, now, 720, 0, 0))
        assertFalse(Gate.allowed(c, now, 720, now - 29 * 60_000L, 0))
        assertTrue(Gate.allowed(c, now, 720, now - 30 * 60_000L, 0))
        assertFalse(Gate.allowed(c, now, 720, 0, 3))
        assertFalse(Gate.allowed(c.copy(enabled = false), now, 720, 0, 0))
        assertFalse(Gate.allowed(c, now, 22 * 60, 0, 0))
    }

    @Test fun slotsAreSpreadStableAndInsideWindow() {
        val a = RandomSlots.offsetsForDay(20_000, 42, 5, 600, 1260)
        assertEquals(a, RandomSlots.offsetsForDay(20_000, 42, 5, 600, 1260))
        assertEquals(5, a.size)
        a.forEachIndexed { i, off -> assertTrue(off in i * 132 until (i + 1) * 132) }
        assertTrue(a != RandomSlots.offsetsForDay(20_001, 42, 5, 600, 1260))
    }

    @Test fun nextFindsTheUpcomingSlot() {
        val c = RealityCheckConfig(enabled = true, randomPerDay = 4)
        val morning = LocalDateTime.of(2026, 12, 13, 8, 0).atZone(zone).toInstant().toEpochMilli()
        val next = RandomSlots.next(c, 7, morning, zone)!!
        val t = java.time.Instant.ofEpochMilli(next).atZone(zone)
        assertEquals(13, t.dayOfMonth)
        assertTrue(t.hour * 60 + t.minute in 600 until 1260)

        val night = LocalDateTime.of(2026, 12, 13, 22, 0).atZone(zone).toInstant().toEpochMilli()
        val tomorrow = java.time.Instant.ofEpochMilli(RandomSlots.next(c, 7, night, zone)!!).atZone(zone)
        assertEquals(14, tomorrow.dayOfMonth)

        assertNull(RandomSlots.next(c.copy(randomPerDay = 0), 7, morning, zone))
    }
}

class CheckPromptsTest {
    @Test fun rotatesThroughChosenChecks() {
        val chosen = listOf("nose", "gravity")
        val first = CheckPrompts.pick(chosen, 0)
        val second = CheckPrompts.pick(chosen, 1)
        assertTrue(first.contains("nose"))
        assertTrue(second.contains("float"))
        assertEquals(first, CheckPrompts.pick(chosen, 2))
    }

    @Test fun unknownKeysFallBackToDefaults() {
        assertTrue(CheckPrompts.pick(listOf("telepathy"), 0).contains("fingers"))
    }
}
