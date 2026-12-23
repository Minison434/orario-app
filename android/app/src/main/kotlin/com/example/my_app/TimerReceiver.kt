package com.example.my_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.provider.Settings

private const val EXTRA_ID = "id"
private const val EXTRA_TITLE = "title"
private const val EXTRA_BODY = "body"
private const val CHANNEL_ID = "cooking_timer_v1"

/// Shows the "time is up" notification when the alarm of a cooking timer fires.
class TimerReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return
        val id = intent.getIntExtra(EXTRA_ID, 0)

        val sound = Uri.parse("android.resource://${context.packageName}/raw/timer_done")
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val vibration = longArrayOf(0, 500, 300, 500, 300, 500)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nameId = context.resources.getIdentifier("timer_channel_name", "string", context.packageName)
            val channel = NotificationChannel(CHANNEL_ID, context.getString(nameId), NotificationManager.IMPORTANCE_HIGH)
            channel.setSound(sound, attributes)
            channel.enableVibration(true)
            channel.vibrationPattern = vibration
            manager.createNotificationChannel(channel)
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setSound(sound, attributes)
                .setPriority(Notification.PRIORITY_HIGH)
                .setVibrate(vibration)
        }

        builder
            .setSmallIcon(context.resources.getIdentifier("ic_stat_timer", "drawable", context.packageName))
            .setContentTitle(intent.getStringExtra(EXTRA_TITLE))
            .setContentText(intent.getStringExtra(EXTRA_BODY))
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
        context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            builder.setContentIntent(PendingIntent.getActivity(context, id, it, PendingIntent.FLAG_IMMUTABLE))
        }
        manager.notify(id, builder.build())
    }
}

/// Sets and removes the system alarms behind cooking timers.
object TimerScheduler {
    /// Returns "exact" or "inexact", depending on what the system allowed.
    fun schedule(context: Context, id: Int, atMillis: Long, title: String, body: String): String {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val pending = alarmIntent(context, id) {
            putExtra(EXTRA_ID, id)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
        }
        if (canScheduleExact(context)) {
            try {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
                return "exact"
            } catch (e: SecurityException) {
                // The permission was taken away in between: fall back to the inexact alarm.
            }
        }
        // Not setWindow: Android 12+ stretches windows shorter than 10 minutes,
        // and a window alarm does not fire in Doze.
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, pending)
        return "inexact"
    }

    fun cancel(context: Context, id: Int) {
        context.getSystemService(AlarmManager::class.java).cancel(alarmIntent(context, id))
        context.getSystemService(NotificationManager::class.java).cancel(id)
    }

    fun canScheduleExact(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    fun openExactAlarmSettings(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        try {
            context.startActivity(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${context.packageName}")),
            )
        } catch (e: ActivityNotFoundException) {
            // No such settings screen on this phone: timers stay inexact.
        }
    }

    private fun alarmIntent(context: Context, id: Int, extras: Intent.() -> Unit = {}): PendingIntent {
        val intent = Intent(context, TimerReceiver::class.java)
            .setAction("${context.packageName}.TIMER")
            .apply(extras)
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
