package com.caveman01011.lucidtracker.realitycheck

import android.content.Context
import android.content.SharedPreferences
import java.time.ZoneId
import kotlin.random.Random

/**
 * Settings and firing state, kept in SharedPreferences so the notification
 * listener and alarm receiver can read them without starting Flutter.
 */
class RealityCheckStore(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("reality_checks", Context.MODE_PRIVATE)

    fun config(): RealityCheckConfig = RealityCheckConfig(
        enabled = prefs.getBoolean(K_ENABLED, false),
        triggers = (prefs.getStringSet(K_TRIGGERS, emptySet()) ?: emptySet())
            .mapNotNull(Trigger::fromKey).toSet(),
        randomPerDay = prefs.getInt(K_RANDOM, 0),
        windowStartMinute = prefs.getInt(K_START, 10 * 60),
        windowEndMinute = prefs.getInt(K_END, 21 * 60),
        cooldownMinutes = prefs.getInt(K_COOLDOWN, 30),
        checks = prefs.getString(K_CHECKS, null)
            ?.split(',')?.filter { it.isNotBlank() }
            ?.ifEmpty { null } ?: RealityCheckConfig.DEFAULT_CHECKS,
    )

    fun save(config: RealityCheckConfig) {
        prefs.edit()
            .putBoolean(K_ENABLED, config.enabled)
            .putStringSet(K_TRIGGERS, config.triggers.map { it.key }.toSet())
            .putInt(K_RANDOM, config.randomPerDay)
            .putInt(K_START, config.windowStartMinute)
            .putInt(K_END, config.windowEndMinute)
            .putInt(K_COOLDOWN, config.cooldownMinutes)
            .putString(K_CHECKS, config.checks.joinToString(","))
            .apply()
    }

    /** Per-install seed for the random reminder times. */
    fun seed(): Long {
        if (!prefs.contains(K_SEED)) prefs.edit().putLong(K_SEED, Random.nextLong()).apply()
        return prefs.getLong(K_SEED, 0L)
    }

    fun lastFiredMillis(): Long = prefs.getLong(K_LAST_FIRED, 0L)

    fun firedToday(nowMillis: Long, zone: ZoneId): Int =
        if (prefs.getLong(K_FIRED_DAY, -1L) == RandomSlots.epochDay(nowMillis, zone)) {
            prefs.getInt(K_FIRED_COUNT, 0)
        } else {
            0
        }

    fun recordFired(nowMillis: Long, zone: ZoneId) {
        val count = firedToday(nowMillis, zone) + 1
        prefs.edit()
            .putLong(K_LAST_FIRED, nowMillis)
            .putLong(K_FIRED_DAY, RandomSlots.epochDay(nowMillis, zone))
            .putInt(K_FIRED_COUNT, count)
            .apply()
    }

    /** A counter that rotates through the user's checks. */
    fun nextPromptCounter(): Int {
        val i = prefs.getInt(K_PROMPT, 0)
        prefs.edit().putInt(K_PROMPT, i + 1).apply()
        return i
    }

    private companion object {
        const val K_ENABLED = "enabled"
        const val K_TRIGGERS = "triggers"
        const val K_RANDOM = "random_per_day"
        const val K_START = "window_start"
        const val K_END = "window_end"
        const val K_COOLDOWN = "cooldown"
        const val K_CHECKS = "checks"
        const val K_SEED = "seed"
        const val K_LAST_FIRED = "last_fired"
        const val K_FIRED_DAY = "fired_day"
        const val K_FIRED_COUNT = "fired_count"
        const val K_PROMPT = "prompt_index"
    }
}
