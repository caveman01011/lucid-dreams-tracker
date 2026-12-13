package com.caveman01011.lucidtracker.realitycheck

import android.app.Notification
import android.provider.Telephony
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Prompts a reality check when a call or message notification arrives.
 *
 * Privacy: only the posting app's package name and the notification
 * category are looked at. Title, text, sender and extras are never read or
 * stored. Enabled by the user in Settings > Notification access.
 */
class RealityCheckListener : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val store = RealityCheckStore(applicationContext)
        val config = store.config()
        if (!config.enabled || config.triggers.isEmpty()) return
        val notification = sbn.notification ?: return
        TriggerMatcher.match(
            packageName = sbn.packageName,
            category = notification.category,
            isOngoing = sbn.isOngoing,
            isGroupSummary = notification.flags and Notification.FLAG_GROUP_SUMMARY != 0,
            ownPackage = packageName,
            defaultSmsPackage = defaultSmsPackage(),
            enabled = config.triggers,
        ) ?: return
        RealityCheckNotifier.fireIfAllowed(applicationContext, store)
    }

    private fun defaultSmsPackage(): String? = try {
        Telephony.Sms.getDefaultSmsPackage(this)
    } catch (_: RuntimeException) {
        null // Devices without telephony.
    }
}
