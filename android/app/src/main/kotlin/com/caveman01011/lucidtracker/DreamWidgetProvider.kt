package com.caveman01011.lucidtracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.text.format.DateFormat
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar
import java.util.Date

/**
 * Home-screen widget (spec §4.6, blueprint §7.3). Shows only counts and
 * times, never dream text. Each button opens the app on a lucidtracker://
 * URI, which Dart routes (lib/app/launch_actions.dart).
 *
 * Built with RemoteViews rather than Glance to avoid pulling Compose into
 * the app; the layouts are simple enough.
 */
class DreamWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val options = appWidgetManager.getAppWidgetOptions(id)
            appWidgetManager.updateAppWidget(id, build(context, options, widgetData))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val data = HomeWidgetPlugin.getData(context)
        appWidgetManager.updateAppWidget(appWidgetId, build(context, newOptions, data))
    }

    private fun build(context: Context, options: Bundle?, data: SharedPreferences): RemoteViews {
        val minWidth = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) ?: 250
        val wide = minWidth >= 200
        val views = RemoteViews(
            context.packageName,
            if (wide) R.layout.widget_wide else R.layout.widget_small,
        )

        views.setOnClickPendingIntent(R.id.btn_record, launch(context, "lucidtracker://capture/voice"))
        views.setOnClickPendingIntent(R.id.btn_write, launch(context, "lucidtracker://capture/text"))

        if (wide) {
            views.setOnClickPendingIntent(R.id.btn_journal, launch(context, "lucidtracker://journal"))
            val lastMs = readLong(data, "last_capture_epoch_ms")
            val streak = readLong(data, "streak_current").toInt()
            // Streak is "as of last app open"; it can only drop at midnight, so
            // show a dash once the last capture is older than yesterday.
            val alive = lastMs > 0 && lastMs >= startOfDay(-1)
            views.setTextViewText(
                R.id.txt_streak,
                when {
                    !alive -> "– nights"
                    streak == 1 -> "1 night"
                    else -> "$streak nights"
                },
            )
            views.setTextViewText(
                R.id.txt_last,
                when {
                    lastMs <= 0 -> "RECORD YOUR FIRST DREAM"
                    lastMs >= startOfDay(0) ->
                        "LAST DREAM · " + DateFormat.getTimeFormat(context).format(Date(lastMs))
                    else -> "NOTHING YET TONIGHT"
                },
            )
        }
        return views
    }

    private fun launch(context: Context, uri: String) =
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(uri))

    private fun readLong(data: SharedPreferences, key: String): Long =
        when (val v = data.all[key]) {
            is Number -> v.toLong()
            is String -> v.toLongOrNull() ?: 0L
            else -> 0L
        }

    /** Local midnight, [dayOffset] days from today. */
    private fun startOfDay(dayOffset: Int): Long = Calendar.getInstance().apply {
        add(Calendar.DAY_OF_YEAR, dayOffset)
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis
}
