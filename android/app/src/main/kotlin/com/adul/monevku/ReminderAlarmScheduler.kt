package com.adul.monevku

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/**
 * Penjadwal alarm layar penuh memakai AlarmManager.setAlarmClock agar kebal
 * dari mode Doze Android, dengan fallback aman bila izin alarm presisi belum
 * diaktifkan.
 */
object ReminderAlarmScheduler {

    private const val FLUTTER_PREFS = "FlutterSharedPreferences"
    private const val REQUEST_CODE_MAIN = 4101
    private const val REQUEST_CODE_SNOOZE = 4102
    private const val REQUEST_CODE_SHOW = 4103

    fun scheduleExact(
        context: Context,
        triggerAtMillis: Long,
        deadlineMillis: Long,
        title: String,
        subtitle: String,
        isSnooze: Boolean,
    ): Boolean {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, ReminderAlarmReceiver::class.java).apply {
            action = if (isSnooze) ReminderAlarmReceiver.ACTION_SNOOZE_FIRE else ReminderAlarmReceiver.ACTION_ALARM_FIRE
            putExtra(ReminderAlarmActivity.EXTRA_TITLE, title)
            putExtra(ReminderAlarmActivity.EXTRA_SUBTITLE, subtitle)
            putExtra(ReminderAlarmActivity.EXTRA_DEADLINE_MILLIS, deadlineMillis)
            putExtra(ReminderAlarmReceiver.EXTRA_IS_SNOOZE, isSnooze)
        }
        val reqCode = if (isSnooze) REQUEST_CODE_SNOOZE else REQUEST_CODE_MAIN
        val pending = PendingIntent.getBroadcast(
            context,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return try {
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()
            if (canExact) {
                val showIntent = PendingIntent.getActivity(
                    context,
                    REQUEST_CODE_SHOW,
                    Intent(context, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(triggerAtMillis, showIntent),
                    pending,
                )
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pending,
                )
            }
            true
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pending,
            )
            true
        } catch (_: Exception) {
            false
        }
    }

    fun scheduleSnooze(context: Context, minutes: Int, deadlineMillis: Long) {
        val triggerAt = System.currentTimeMillis() + minutes * 60_000L
        scheduleExact(
            context = context,
            triggerAtMillis = triggerAt,
            deadlineMillis = deadlineMillis,
            title = "Pengingat tunda: logbook belum diisi",
            subtitle = "Sisa waktu semakin sedikit menuju batas 23:59 WIB",
            isSnooze = true,
        )
    }

    fun cancel(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        listOf(
            REQUEST_CODE_MAIN to ReminderAlarmReceiver.ACTION_ALARM_FIRE,
            REQUEST_CODE_SNOOZE to ReminderAlarmReceiver.ACTION_SNOOZE_FIRE,
        ).forEach { (code, actionName) ->
            val intent = Intent(context, ReminderAlarmReceiver::class.java).apply {
                action = actionName
            }
            val pending = PendingIntent.getBroadcast(
                context,
                code,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (pending != null) {
                alarmManager.cancel(pending)
                pending.cancel()
            }
        }
    }

    /**
     * Memasang ulang alarm layar penuh untuk hari kerja berikutnya berdasarkan
     * konfigurasi yang disimpan Flutter di FlutterSharedPreferences.
     */
    fun rescheduleNextFromPrefs(context: Context, skipToday: Boolean = false) {
        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean("flutter.full_screen_alarm", false)
        val signedOut = prefs.getBoolean("flutter.signed_out_intentional", false)
        if (!enabled || signedOut) {
            cancel(context)
            return
        }

        val hour = prefs.getLong("flutter.reminder_hour", 19L).toInt().coerceIn(0, 23)
        val minute = prefs.getLong("flutter.reminder_minute", 0L).toInt().coerceIn(0, 59)
        val offDates = prefs.getString("flutter.reminder_off_dates", "").orEmpty()
            .split(',')
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .toSet()
        val filledDate = prefs.getString("flutter.reminder_filled_date", "").orEmpty().trim()

        val wib = TimeZone.getTimeZone("Asia/Jakarta")
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = wib }
        val now = Calendar.getInstance(wib)
        val target = Calendar.getInstance(wib).apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (skipToday || !target.after(now)) {
            target.add(Calendar.DAY_OF_MONTH, 1)
        }

        // Lompati akhir pekan/hari libur yang tercatat di preferensi.
        for (i in 0 until 45) {
            val key = fmt.format(target.time)
            val dow = target.get(Calendar.DAY_OF_WEEK)
            val isDefaultWeekend = offDates.isEmpty() &&
                (dow == Calendar.SATURDAY || dow == Calendar.SUNDAY)
            val isSkipped = key == filledDate || offDates.contains(key) || isDefaultWeekend
            if (!isSkipped) break
            target.add(Calendar.DAY_OF_MONTH, 1)
        }

        val deadline = (target.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, 23)
            set(Calendar.MINUTE, 59)
            set(Calendar.SECOND, 59)
            set(Calendar.MILLISECOND, 0)
        }

        scheduleExact(
            context = context,
            triggerAtMillis = target.timeInMillis,
            deadlineMillis = deadline.timeInMillis,
            title = "Logbook hari ini belum diisi",
            subtitle = "Segera isi laporan harian sebelum 23:59 WIB",
            isSnooze = false,
        )
    }
}
