package com.caveman01011.lucidtracker.realitycheck

import java.time.Instant
import java.time.ZoneId
import kotlin.random.Random

// Pure logic for reality-check reminders (docs/REALITY_CHECKS.md). No Android
// imports here, so it runs in plain JVM unit tests.

/** What kind of incoming event can prompt a reality check. */
enum class Trigger(val key: String) {
    CALLS("calls"),
    SMS("sms"),
    WHATSAPP("whatsapp"),
    OTHER_MESSAGING("other_messaging");

    companion object {
        fun fromKey(key: String): Trigger? = entries.firstOrNull { it.key == key }
    }
}

data class RealityCheckConfig(
    val enabled: Boolean = false,
    val triggers: Set<Trigger> = emptySet(),
    /** Random reminders per day inside the window. 0 turns them off. */
    val randomPerDay: Int = 0,
    /** Minutes after midnight. A window with start > end runs past midnight. */
    val windowStartMinute: Int = 10 * 60,
    val windowEndMinute: Int = 21 * 60,
    val cooldownMinutes: Int = 30,
    val dailyCap: Int = DEFAULT_DAILY_CAP,
    /** Keys of the checks the user practises (Dart `RealityCheckKind`). */
    val checks: List<String> = DEFAULT_CHECKS,
) {
    companion object {
        const val DEFAULT_DAILY_CAP = 12
        const val MAX_RANDOM_PER_DAY = 10
        val DEFAULT_CHECKS = listOf("hands", "nose", "palm")
    }
}

/**
 * Reminder text for each check, said as if it will work (the check only
 * helps if you expect to be dreaming). Mirrors Dart `RealityCheckKind.how`.
 */
object CheckPrompts {
    private val HOW = linkedMapOf(
        "hands" to "Palms up. Count your fingers and expect them to look wrong.",
        "nose" to "Pinch your nose shut and try to breathe. Expect the air to come through.",
        "palm" to "Gently push a finger into your other palm. Expect it to go through.",
        "gravity" to "Think \"if this is a dream, I can float\", push off gently and expect to rise.",
        "change" to "Look at something and expect it to change colour or shape when you will it.",
        "switch" to "Flip a light switch. Expect the light not to change.",
        "reading" to "Read some text, look away, read it again. Expect it to have changed.",
    )

    /** The [counter]-th prompt, rotating through the user's checks. */
    fun pick(checks: List<String>, counter: Int): String {
        val known = checks.filter { it in HOW }.ifEmpty { RealityCheckConfig.DEFAULT_CHECKS }
        return HOW.getValue(known[Math.floorMod(counter, known.size)])
    }
}

object TriggerMatcher {
    // Same strings as android.app.Notification.CATEGORY_*.
    const val CATEGORY_CALL = "call"
    const val CATEGORY_MISSED_CALL = "missed_call"

    val WHATSAPP_PACKAGES = setOf("com.whatsapp", "com.whatsapp.w4b")

    val SMS_PACKAGES = setOf(
        "com.google.android.apps.messaging",
        "com.samsung.android.messaging",
        "com.android.mms",
        "com.android.messaging",
    )

    val OTHER_MESSAGING_PACKAGES = setOf(
        "org.telegram.messenger",
        "org.telegram.messenger.web",
        "org.thoughtcrime.securesms", // Signal
        "com.facebook.orca", // Messenger
        "com.viber.voip",
        "com.discord",
        "jp.naver.line.android",
        "com.snapchat.android",
    )

    /**
     * Decides whether a posted notification should prompt a reality check.
     * Only the posting package and the category are used. Notification
     * content is never read.
     */
    fun match(
        packageName: String,
        category: String?,
        isOngoing: Boolean,
        isGroupSummary: Boolean,
        ownPackage: String,
        defaultSmsPackage: String?,
        enabled: Set<Trigger>,
    ): Trigger? {
        if (packageName == ownPackage || isGroupSummary) return null
        val kind = when {
            // Incoming-call notifications are often ongoing, so check calls first.
            category == CATEGORY_CALL || category == CATEGORY_MISSED_CALL -> Trigger.CALLS
            isOngoing -> null
            packageName in WHATSAPP_PACKAGES -> Trigger.WHATSAPP
            packageName == defaultSmsPackage || packageName in SMS_PACKAGES -> Trigger.SMS
            packageName in OTHER_MESSAGING_PACKAGES -> Trigger.OTHER_MESSAGING
            else -> null
        }
        return kind?.takeIf { it in enabled }
    }
}

object Gate {
    fun inWindow(minuteOfDay: Int, start: Int, end: Int): Boolean = when {
        start == end -> true
        start < end -> minuteOfDay in start until end
        else -> minuteOfDay >= start || minuteOfDay < end
    }

    /** Whether a reality check may fire now. */
    fun allowed(
        config: RealityCheckConfig,
        nowMillis: Long,
        minuteOfDay: Int,
        lastFiredMillis: Long,
        firedToday: Int,
    ): Boolean {
        if (!config.enabled) return false
        if (!inWindow(minuteOfDay, config.windowStartMinute, config.windowEndMinute)) return false
        if (lastFiredMillis > 0 && nowMillis - lastFiredMillis < config.cooldownMinutes * 60_000L) {
            return false
        }
        return firedToday < config.dailyCap
    }
}

object RandomSlots {
    private fun windowLength(start: Int, end: Int): Int {
        val len = Math.floorMod(end - start, 24 * 60)
        return if (len == 0) 24 * 60 else len
    }

    /**
     * Minute offsets from the window start for one day. The window is split
     * into [count] equal slots with one random time in each, so reminders are
     * spread out. The same seed and day always give the same times, which
     * lets us recompute them after a reboot without storing them.
     */
    fun offsetsForDay(epochDay: Long, seed: Long, count: Int, start: Int, end: Int): List<Int> {
        if (count <= 0) return emptyList()
        val len = windowLength(start, end)
        val slot = len / count
        val rnd = Random(seed xor (epochDay * 0x9E3779B97F4A7C15uL.toLong()))
        return List(count) { i -> i * slot + rnd.nextInt(maxOf(1, slot)) }
    }

    /** The next random reminder strictly after [nowMillis], or null if off. */
    fun next(config: RealityCheckConfig, seed: Long, nowMillis: Long, zone: ZoneId): Long? {
        if (!config.enabled || config.randomPerDay <= 0) return null
        val count = config.randomPerDay.coerceAtMost(RealityCheckConfig.MAX_RANDOM_PER_DAY)
        val today = Instant.ofEpochMilli(nowMillis).atZone(zone).toLocalDate()
        // Start from yesterday: a window that runs past midnight can still be open.
        for (dayOffset in -1L..2L) {
            val day = today.plusDays(dayOffset)
            val windowStart = day.atStartOfDay(zone)
                .plusMinutes(config.windowStartMinute.toLong())
            val times = offsetsForDay(
                day.toEpochDay(), seed, count, config.windowStartMinute, config.windowEndMinute,
            ).map { windowStart.plusMinutes(it.toLong()).toInstant().toEpochMilli() }
            times.firstOrNull { it > nowMillis }?.let { return it }
        }
        return null
    }

    fun epochDay(nowMillis: Long, zone: ZoneId): Long =
        Instant.ofEpochMilli(nowMillis).atZone(zone).toLocalDate().toEpochDay()

    fun minuteOfDay(nowMillis: Long, zone: ZoneId): Int {
        val t = Instant.ofEpochMilli(nowMillis).atZone(zone)
        return t.hour * 60 + t.minute
    }
}
