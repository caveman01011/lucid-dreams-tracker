package com.caveman01011.lucidtracker.realitycheck

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.ZoneId

/**
 * Random reminders: one inexact alarm at a time for the next random slot.
 * Inexact alarms need no SCHEDULE_EXACT_ALARM permission; a few minutes'
 * drift doesn't matter for a random reminder.
 */
object RealityCheckScheduler {
    const val ACTION_FIRE = "com.caveman01011.lucidtracker.REALITY_CHECK"

    fun scheduleNext(context: Context, nowMillis: Long = System.currentTimeMillis()) {
        val store = RealityCheckStore(context)
        val alarms = context.getSystemService(AlarmManager::class.java)
        val pending = pendingIntent(context)
        alarms.cancel(pending)
        val next = RandomSlots.next(store.config(), store.seed(), nowMillis, ZoneId.systemDefault())
            ?: return
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
    }

    private fun pendingIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, RealityCheckReceiver::class.java).setAction(ACTION_FIRE),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )
}

/** Handles the random-reminder alarm, and re-arms it after reboot or update. */
class RealityCheckReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RealityCheckScheduler.ACTION_FIRE -> {
                RealityCheckNotifier.fireIfAllowed(context, RealityCheckStore(context))
                RealityCheckScheduler.scheduleNext(context)
            }
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_TIME_CHANGED, // Broadcast as "android.intent.action.TIME_SET".
            -> RealityCheckScheduler.scheduleNext(context)
        }
    }
}
