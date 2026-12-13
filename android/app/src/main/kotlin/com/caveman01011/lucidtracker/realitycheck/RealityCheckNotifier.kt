package com.caveman01011.lucidtracker.realitycheck

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.caveman01011.lucidtracker.R
import java.time.ZoneId

/** Posts the "Are you dreaming?" notification on its own channel. */
object RealityCheckNotifier {
    private const val CHANNEL_ID = "reality_checks"
    private const val NOTIFICATION_ID = 4201
    private const val TIMEOUT_MS = 15 * 60_000L

    private val PROMPTS = listOf(
        "Are you dreaming? Look at your hands and count your fingers.",
        "Read some text, look away, read it again. Did it change?",
        "Pinch your nose and try to breathe through it.",
        "Try to push a finger through your palm.",
        "How did you get here? Remember the last few minutes.",
        "Check a clock twice. Is the time stable?",
    )

    /** Fires if the gate allows it. Returns true if a notification was posted. */
    fun fireIfAllowed(context: Context, store: RealityCheckStore, nowMillis: Long = System.currentTimeMillis()): Boolean {
        val zone = ZoneId.systemDefault()
        val allowed = Gate.allowed(
            config = store.config(),
            nowMillis = nowMillis,
            minuteOfDay = RandomSlots.minuteOfDay(nowMillis, zone),
            lastFiredMillis = store.lastFiredMillis(),
            firedToday = store.firedToday(nowMillis, zone),
        )
        if (!allowed) return false
        if (!post(context, store)) return false
        store.recordFired(nowMillis, zone)
        return true
    }

    /** Posts right away, ignoring the gate. Used by the settings "Try it" button. */
    fun post(context: Context, store: RealityCheckStore): Boolean {
        val manager = NotificationManagerCompat.from(context)
        if (!manager.areNotificationsEnabled()) return false
        ensureChannel(context)
        val open = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            Intent(Intent.ACTION_VIEW, Uri.parse("lucidtracker://reality-check"))
                .setPackage(context.packageName)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val text = PROMPTS[store.nextPromptIndex(PROMPTS.size)]
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_reality_check)
            .setContentTitle("Reality check")
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(open)
            .setAutoCancel(true)
            // A stale check is useless; let it disappear on its own.
            .setTimeoutAfter(TIMEOUT_MS)
            .build()
        return try {
            manager.notify(NOTIFICATION_ID, notification)
            true
        } catch (_: SecurityException) {
            false // POST_NOTIFICATIONS revoked between the check and the post.
        }
    }

    private fun ensureChannel(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Reality checks", NotificationManager.IMPORTANCE_DEFAULT)
                .apply { description = "Reminders to ask yourself whether you are dreaming" },
        )
    }
}
