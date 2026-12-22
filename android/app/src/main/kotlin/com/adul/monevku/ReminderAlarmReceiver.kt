package com.adul.monevku

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

class ReminderAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action.orEmpty()

        if (action == ACTION_DISMISS) {
            dismissNotification(context)
            return
        }

        if (action == ACTION_SNOOZE_BTN) {
            dismissNotification(context)
            val deadline = intent.getLongExtra(ReminderAlarmActivity.EXTRA_DEADLINE_MILLIS, 0L)
            ReminderAlarmScheduler.scheduleSnooze(context, 15, deadline)
            return
        }

        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val isSnooze = intent.getBooleanExtra(EXTRA_IS_SNOOZE, false)
        val enabled = prefs.getBoolean("flutter.full_screen_alarm", false)
        val signedOut = prefs.getBoolean("flutter.signed_out_intentional", false)

        if (signedOut || (!enabled && !isSnooze)) {
            ReminderAlarmScheduler.cancel(context)
            return
        }

        val wib = TimeZone.getTimeZone("Asia/Jakarta")
        val todayKey = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            .apply { timeZone = wib }
            .format(Calendar.getInstance(wib).time)
        val filledDate = prefs.getString("flutter.reminder_filled_date", "").orEmpty().trim()
        val offDates = prefs.getString("flutter.reminder_off_dates", "").orEmpty()
            .split(',')
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .toSet()

        if (!isSnooze && (filledDate == todayKey || offDates.contains(todayKey))) {
            // Hari ini sudah terisi atau hari libur: lewati diam-diam dan pasang
            // alarm untuk hari kerja berikutnya.
            ReminderAlarmScheduler.rescheduleNextFromPrefs(context, skipToday = true)
            return
        }

        val title = intent.getStringExtra(ReminderAlarmActivity.EXTRA_TITLE)
            ?: "Logbook hari ini belum diisi"
        val subtitle = intent.getStringExtra(ReminderAlarmActivity.EXTRA_SUBTITLE)
            ?: "Segera isi laporan harian sebelum 23:59 WIB"
        val deadlineMillis = intent.getLongExtra(
            ReminderAlarmActivity.EXTRA_DEADLINE_MILLIS,
            defaultWibDeadlineMillis(),
        )

        showFullScreenAlarmNotification(context, title, subtitle, deadlineMillis)

        if (!isSnooze) {
            ReminderAlarmScheduler.rescheduleNextFromPrefs(context, skipToday = true)
        }
    }

    private fun showFullScreenAlarmNotification(
        context: Context,
        title: String,
        subtitle: String,
        deadlineMillis: Long,
    ) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannel(manager)

        val fullScreenIntent = Intent(context, ReminderAlarmActivity::class.java).apply {
            putExtra(ReminderAlarmActivity.EXTRA_TITLE, title)
            putExtra(ReminderAlarmActivity.EXTRA_SUBTITLE, subtitle)
            putExtra(ReminderAlarmActivity.EXTRA_DEADLINE_MILLIS, deadlineMillis)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val fullScreenPending = PendingIntent.getActivity(
            context,
            5101,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val openSitePending = PendingIntent.getActivity(
            context,
            5102,
            Intent(Intent.ACTION_VIEW, Uri.parse(MONEV_DASHBOARD_URL)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val snoozePending = PendingIntent.getBroadcast(
            context,
            5103,
            Intent(context, ReminderAlarmReceiver::class.java).apply {
                action = ACTION_SNOOZE_BTN
                putExtra(ReminderAlarmActivity.EXTRA_DEADLINE_MILLIS, deadlineMillis)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val dismissPending = PendingIntent.getBroadcast(
            context,
            5104,
            Intent(context, ReminderAlarmReceiver::class.java).apply {
                action = ACTION_DISMISS
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ALARM_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setOngoing(true)
            .setContentIntent(fullScreenPending)
            .setFullScreenIntent(fullScreenPending, true)
            .addAction(0, "Buka MagangHub", openSitePending)
            .addAction(0, "Tunda 15m", snoozePending)
            .addAction(0, "Matikan", dismissPending)
            .build()

        manager.notify(NOTIFICATION_ALARM_ID, notification)
    }

    private fun ensureChannel(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val existing = manager.getNotificationChannel(CHANNEL_ALARM_ID)
        if (existing != null) return
        val alarmSound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val channel = NotificationChannel(
            CHANNEL_ALARM_ID,
            "Alarm pengingat logbook",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Alarm layar penuh agar tidak terlewat batas 23:59 WIB"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 600, 400, 600)
            setSound(alarmSound, audioAttributes)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            setBypassDnd(true)
        }
        manager.createNotificationChannel(channel)
    }

    private fun defaultWibDeadlineMillis(): Long {
        val wib = TimeZone.getTimeZone("Asia/Jakarta")
        val cal = Calendar.getInstance(wib).apply {
            set(Calendar.HOUR_OF_DAY, 23)
            set(Calendar.MINUTE, 59)
            set(Calendar.SECOND, 59)
            set(Calendar.MILLISECOND, 0)
        }
        return cal.timeInMillis
    }

    companion object {
        private const val FLUTTER_PREFS = "FlutterSharedPreferences"
        const val CHANNEL_ALARM_ID = "pengingat_alarm"
        const val NOTIFICATION_ALARM_ID = 1099
        const val ACTION_ALARM_FIRE = "com.adul.monevku.ACTION_ALARM_FIRE"
        const val ACTION_SNOOZE_FIRE = "com.adul.monevku.ACTION_SNOOZE_FIRE"
        const val ACTION_SNOOZE_BTN = "com.adul.monevku.ACTION_SNOOZE_BTN"
        const val ACTION_DISMISS = "com.adul.monevku.ACTION_DISMISS"
        const val EXTRA_IS_SNOOZE = "is_snooze"
        const val MONEV_DASHBOARD_URL = "https://monev.maganghub.kemnaker.go.id/dashboard"

        fun dismissNotification(context: Context) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.cancel(NOTIFICATION_ALARM_ID)
        }
    }
}

class ReminderAlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        ReminderAlarmScheduler.rescheduleNextFromPrefs(context, skipToday = false)
    }
}
