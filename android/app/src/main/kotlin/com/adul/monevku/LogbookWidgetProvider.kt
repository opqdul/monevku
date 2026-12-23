package com.adul.monevku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import androidx.work.Constraints
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.workDataOf
import dev.fluttercommunity.workmanager.BackgroundWorker
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class LogbookWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_WIDGET_REFRESH) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, LogbookWidgetProvider::class.java),
            )
            ids.forEach { id -> render(context, manager, id, syncing = true) }
            enqueueSync(context, replace = true)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        enqueueSync(context, replace = false)
        appWidgetIds.forEach { id -> render(context, appWidgetManager, id, syncing = false) }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        enqueueSync(context, replace = false)
    }

    private fun enqueueSync(context: Context, replace: Boolean) {
        try {
            val builder = OneTimeWorkRequestBuilder<BackgroundWorker>()
                .setInputData(
                    workDataOf(BackgroundWorker.DART_TASK_KEY to SYNC_TASK_NAME),
                )
                .setConstraints(
                    Constraints.Builder()
                        .setRequiredNetworkType(NetworkType.CONNECTED)
                        .build(),
                )
            WorkManager.getInstance(context).enqueueUniqueWork(
                SYNC_REQUEST_NAME,
                if (replace) ExistingWorkPolicy.REPLACE else ExistingWorkPolicy.KEEP,
                builder.build(),
            )
        } catch (_: Exception) {
            // Kalau gagal, widget tetap digambar dengan data yang tersimpan.
        }
    }

    private fun render(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        syncing: Boolean,
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val status = prefs.getString("status", null)
            ?: context.getString(R.string.widget_placeholder_status)
        val state = prefs.getString("state", "empty") ?: "empty"
        val storedCountdown = prefs.getString("countdown", "").orEmpty()
        val updated = prefs.getString("updated", "").orEmpty()
        val dateLabel = prefs.getString("dateLabel", "").orEmpty()
        val storedDateKey = prefs.getString("dateKey", "").orEmpty()
        val leave = prefs.getString("leave", context.getString(R.string.widget_placeholder_leave)).orEmpty()
        val stipend = prefs.getString("stipend", context.getString(R.string.widget_placeholder_stipend)).orEmpty()
        val deadline = prefs.getString("deadline", "0")?.toLongOrNull() ?: 0L

        val todayWibKey = currentWibDateKey()
        val isRolledOver = storedDateKey.isNotEmpty() && storedDateKey != todayWibKey

        val views = RemoteViews(context.packageName, R.layout.widget_logbook)

        if (isRolledOver) {
            views.setTextViewText(R.id.widget_status, "Hari baru")
            views.setTextColor(R.id.widget_status, context.getColor(R.color.widget_muted))
            views.setTextViewText(
                R.id.widget_countdown,
                if (syncing) "Menyinkronkan data terbaru..." else "Ketuk ↻ untuk tarik status hari ini",
            )
            views.setTextViewText(R.id.widget_chip, currentWibShortDate())
            if (!syncing) {
                enqueueSync(context, replace = false)
            }
        } else {
            val statusColor = statusColor(context, state)
            views.setTextViewText(R.id.widget_status, status)
            views.setTextColor(R.id.widget_status, statusColor)
            views.setTextViewText(
                R.id.widget_countdown,
                if (syncing) "Menyinkronkan..." else countdownText(deadline, storedCountdown, updated),
            )
            if (dateLabel.isNotEmpty()) {
                views.setTextViewText(R.id.widget_chip, dateLabel.uppercase())
            }
        }

        views.setTextViewText(R.id.widget_leave, leave)
        views.setTextViewText(R.id.widget_stipend, stipend)

        views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
        views.setOnClickPendingIntent(R.id.widget_site, openSite(context))
        views.setOnClickPendingIntent(R.id.widget_refresh, refreshBroadcast(context))
        manager.updateAppWidget(widgetId, views)
    }

    private fun currentWibDateKey(): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        fmt.timeZone = TimeZone.getTimeZone("Asia/Jakarta")
        return fmt.format(Date())
    }

    private fun currentWibShortDate(): String {
        val fmt = SimpleDateFormat("d MMM", Locale("id", "ID"))
        fmt.timeZone = TimeZone.getTimeZone("Asia/Jakarta")
        return fmt.format(Date()).uppercase(Locale("id", "ID"))
    }

    /// Hitung mundur dihitung saat menggambar supaya angkanya selalu akurat.
    private fun countdownText(deadline: Long, stored: String, updated: String): String {
        if (deadline <= 0L) {
            return if (updated.isNotEmpty()) "Diperbarui $updated" else stored
        }
        val remaining = deadline - System.currentTimeMillis()
        if (remaining <= -7_200_000L) {
            return if (updated.isNotEmpty()) "Ketuk ↻ untuk perbarui · $updated" else "Ketuk ↻ untuk memperbarui"
        }
        if (remaining <= 0L) return "Batas 23:59 WIB sudah lewat"
        val hours = remaining / 3_600_000L
        val minutes = (remaining % 3_600_000L) / 60_000L
        return if (hours > 0) {
            "Sisa ${hours}j ${minutes.toString().padStart(2, '0')}m sampai 23:59 WIB"
        } else {
            "Sisa ${minutes}m sampai 23:59 WIB"
        }
    }

    /// Warna teks status mengikuti palet Harbor Metric Slate / Material You.
    private fun statusColor(context: Context, state: String): Int = when (state) {
        "approved", "leave" -> context.getColor(R.color.widget_on_ok)
        "pending" -> context.getColor(R.color.widget_accent)
        "need_action", "empty" -> context.getColor(R.color.widget_on_warn)
        "rejected", "absent" -> context.getColor(R.color.widget_on_danger)
        "off" -> context.getColor(R.color.widget_muted)
        else -> context.getColor(R.color.widget_text)
    }

    private fun openApp(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun openSite(context: Context): PendingIntent {
        val intent = Intent(
            Intent.ACTION_VIEW,
            Uri.parse("https://monev.maganghub.kemnaker.go.id/dashboard"),
        )
        return PendingIntent.getActivity(
            context,
            1,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun refreshBroadcast(context: Context): PendingIntent {
        val intent = Intent(context, LogbookWidgetProvider::class.java).apply {
            action = ACTION_WIDGET_REFRESH
        }
        return PendingIntent.getBroadcast(
            context,
            2,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    companion object {
        const val ACTION_WIDGET_REFRESH = "com.adul.monevku.ACTION_WIDGET_REFRESH"
        private const val PREFS_NAME = "HomeWidgetPreferences"
        private const val SYNC_TASK_NAME = "monev-sync"
        private const val SYNC_REQUEST_NAME = "monev-widget-sync"
    }
}
