package com.example.my_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import org.json.JSONObject

// Where shared_preferences (legacy API) keeps what Dart writes, see widget_snapshot.dart.
private const val PREFS_FILE = "FlutterSharedPreferences"
private const val SNAPSHOT_KEY = "flutter.widget_shopping_v1"

// Sizes in dp, matching res/layout/shopping_widget*.xml. The text ones grow with the font scale.
private const val FALLBACK_HEIGHT_DP = 110
private const val PADDING_DP = 24
private const val HEADER_DP = 22
private const val ROW_DP = 23

/// Home-screen widget with the things still to buy. It only reads the snapshot the app
/// keeps on this device; a tap opens the Shopping screen.
class ShoppingWidgetProvider : AppWidgetProvider() {
    companion object {
        const val ACTION_OPEN_SHOPPING = "orario.action.OPEN_SHOPPING"
        private const val ACTION_NEW_DAY = "orario.action.WIDGET_NEW_DAY"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ShoppingWidgetProvider::class.java))
            for (id in ids) render(context, manager, id)
            if (ids.isNotEmpty()) scheduleNewDay(context)
        }

        private fun newDayIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ShoppingWidgetProvider::class.java).setAction(ACTION_NEW_DAY),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        /// Redraw shortly after midnight, so that yesterday's list does not stay. Inexact and
        /// not waking: a sleeping device gets it at its next wake-up.
        private fun scheduleNewDay(context: Context) {
            val next = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 5)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            context.getSystemService(AlarmManager::class.java)
                .set(AlarmManager.RTC, next.timeInMillis, newDayIntent(context))
        }

        private class Snapshot(val total: Int, val rows: List<Pair<String, String>>, val planned: Boolean)

        /// Null when there is nothing to show: no data, unreadable or outdated.
        private fun readSnapshot(context: Context): Snapshot? = try {
            val raw = context.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE)
                .getString(SNAPSHOT_KEY, null)
            if (raw == null) {
                null
            } else {
                val root = JSONObject(raw)
                val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
                if (root.getString("end") < today) {
                    null
                } else {
                    val items = root.getJSONArray("items")
                    val rows = (0 until items.length()).map {
                        val item = items.getJSONObject(it)
                        item.getString("t") to item.optString("q")
                    }
                    Snapshot(root.getInt("total"), rows, root.optBoolean("planned", true))
                }
            }
        } catch (e: Exception) {
            null
        }

        /// How many list rows fit into the current height of this widget.
        private fun rowSlots(context: Context, manager: AppWidgetManager, id: Int): Int {
            val configuration = context.resources.configuration
            val key = if (configuration.orientation == Configuration.ORIENTATION_LANDSCAPE) {
                AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
            } else {
                AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            }
            var height = manager.getAppWidgetOptions(id).getInt(key)
            if (height <= 0) height = FALLBACK_HEIGHT_DP
            val scale = configuration.fontScale
            val free = height - PADDING_DP - HEADER_DP * scale
            return (free / (ROW_DP * scale)).toInt().coerceAtLeast(1)
        }

        private fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.shopping_widget)
            val snapshot = readSnapshot(context)
            views.removeAllViews(R.id.widget_rows)
            if (snapshot == null || snapshot.total == 0) {
                views.setTextViewText(R.id.widget_header, context.getString(R.string.widget_title))
                views.setTextViewText(
                    R.id.widget_message,
                    context.getString(
                        when {
                            snapshot == null -> R.string.widget_no_data
                            !snapshot.planned -> R.string.widget_no_plan
                            else -> R.string.widget_all_bought
                        },
                    ),
                )
                views.setViewVisibility(R.id.widget_message, View.VISIBLE)
                views.setViewVisibility(R.id.widget_rows, View.GONE)
                views.setViewVisibility(R.id.widget_more, View.GONE)
            } else {
                views.setTextViewText(
                    R.id.widget_header,
                    context.getString(R.string.widget_title_count, snapshot.total),
                )
                val slots = rowSlots(context, manager, id)
                // One slot goes to the "more" line when not everything fits.
                val room = if (snapshot.total > slots) slots - 1 else slots
                val shown = minOf(snapshot.rows.size, room)
                for ((name, amount) in snapshot.rows.take(shown)) {
                    val row = RemoteViews(context.packageName, R.layout.shopping_widget_row)
                    row.setTextViewText(R.id.widget_row_name, name)
                    row.setTextViewText(R.id.widget_row_amount, amount)
                    views.addView(R.id.widget_rows, row)
                }
                val rest = snapshot.total - shown
                views.setTextViewText(R.id.widget_more, context.getString(R.string.widget_more, rest))
                views.setViewVisibility(R.id.widget_more, if (rest > 0) View.VISIBLE else View.GONE)
                views.setViewVisibility(R.id.widget_rows, View.VISIBLE)
                views.setViewVisibility(R.id.widget_message, View.GONE)
            }
            val open = Intent(context, MainActivity::class.java).apply {
                action = ACTION_OPEN_SHOPPING
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(
                    context,
                    0,
                    open,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            manager.updateAppWidget(id, views)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) render(context, appWidgetManager, id)
        if (appWidgetIds.isNotEmpty()) scheduleNewDay(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_NEW_DAY) {
            updateAll(context)
        } else {
            super.onReceive(context, intent)
        }
    }

    // The last widget is removed.
    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(newDayIntent(context))
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        render(context, appWidgetManager, appWidgetId)
    }
}
