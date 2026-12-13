package com.caveman01011.lucidtracker.realitycheck

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Dart side: lib/features/reality_checks/reality_check_platform.dart. */
object RealityCheckChannel {
    private const val NAME = "lucidtracker/reality_checks"

    fun register(activity: Activity, messenger: BinaryMessenger) {
        val store = RealityCheckStore(activity.applicationContext)
        MethodChannel(messenger, NAME).setMethodCallHandler { call, result ->
            when (call.method) {
                "getConfig" -> result.success(toMap(store.config()))
                "setConfig" -> {
                    @Suppress("UNCHECKED_CAST")
                    store.save(fromMap(call.arguments as Map<String, Any?>))
                    RealityCheckScheduler.scheduleNext(activity.applicationContext)
                    result.success(null)
                }
                "status" -> result.success(
                    mapOf(
                        "triggersSupported" to true,
                        "listenerAccess" to hasListenerAccess(activity),
                        "notificationsAllowed" to
                            NotificationManagerCompat.from(activity).areNotificationsEnabled(),
                    ),
                )
                "openListenerSettings" -> {
                    openListenerSettings(activity)
                    result.success(null)
                }
                "requestNotifications" -> {
                    requestNotifications(activity)
                    result.success(null)
                }
                "tryNow" -> result.success(RealityCheckNotifier.post(activity, store))
                else -> result.notImplemented()
            }
        }
        // Re-arm the random reminder on every app open, in case an alarm was lost.
        RealityCheckScheduler.scheduleNext(activity.applicationContext)
    }

    private fun hasListenerAccess(activity: Activity): Boolean =
        NotificationManagerCompat.getEnabledListenerPackages(activity)
            .contains(activity.packageName)

    private fun openListenerSettings(activity: Activity) {
        val component = ComponentName(activity, RealityCheckListener::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                activity.startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                        .putExtra(
                            Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                            component.flattenToString(),
                        ),
                )
                return
            } catch (_: RuntimeException) {
                // Some OEM builds lack the detail screen; fall back to the list.
            }
        }
        activity.startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
    }

    private fun requestNotifications(activity: Activity) {
        val permission = Manifest.permission.POST_NOTIFICATIONS
        val prefs = activity.getSharedPreferences("reality_checks", Activity.MODE_PRIVATE)
        val askedBefore = prefs.getBoolean("asked_notifications", false)
        val canAsk = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(activity, permission) !=
            PackageManager.PERMISSION_GRANTED &&
            // After a "Don't allow" the system dialog won't show again; go to Settings.
            (!askedBefore || ActivityCompat.shouldShowRequestPermissionRationale(activity, permission))
        if (canAsk) {
            prefs.edit().putBoolean("asked_notifications", true).apply()
            ActivityCompat.requestPermissions(activity, arrayOf(permission), REQUEST_CODE)
            return
        }
        activity.startActivity(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName),
        )
    }

    private const val REQUEST_CODE = 4202

    private fun toMap(c: RealityCheckConfig): Map<String, Any> = mapOf(
        "enabled" to c.enabled,
        "triggers" to c.triggers.map { it.key },
        "randomPerDay" to c.randomPerDay,
        "windowStartMinute" to c.windowStartMinute,
        "windowEndMinute" to c.windowEndMinute,
        "cooldownMinutes" to c.cooldownMinutes,
        "checks" to c.checks,
    )

    private fun fromMap(m: Map<String, Any?>): RealityCheckConfig = RealityCheckConfig(
        enabled = m["enabled"] as? Boolean ?: false,
        triggers = (m["triggers"] as? List<*>).orEmpty()
            .mapNotNull { (it as? String)?.let(Trigger::fromKey) }.toSet(),
        randomPerDay = ((m["randomPerDay"] as? Number)?.toInt() ?: 0)
            .coerceIn(0, RealityCheckConfig.MAX_RANDOM_PER_DAY),
        windowStartMinute = ((m["windowStartMinute"] as? Number)?.toInt() ?: 600).coerceIn(0, 1439),
        windowEndMinute = ((m["windowEndMinute"] as? Number)?.toInt() ?: 1260).coerceIn(0, 1439),
        cooldownMinutes = ((m["cooldownMinutes"] as? Number)?.toInt() ?: 30).coerceIn(5, 24 * 60),
        checks = (m["checks"] as? List<*>).orEmpty().filterIsInstance<String>()
            .ifEmpty { RealityCheckConfig.DEFAULT_CHECKS },
    )
}
