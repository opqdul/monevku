package com.adul.monevku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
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

class LogbookWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        enqueueSync(context)
        appWidgetIds.forEach { id -> render(context, appWidgetManager, id) }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        enqueueSync(context)
    }

    private fun enqueueSync(context: Context) {
        try {
            val request = OneTimeWorkRequestBuilder<BackgroundWorker>()
                .setInputData(
                    workDataOf(BackgroundWorker.DART_TASK_KEY to SYNC_TASK_NAME),
                )
                .setConstraints(
                    Constraints.Builder()
                        .setRequiredNetworkType(NetworkType.CONNECTED)
                        .build(),
                )
                .build()
            WorkManager.getInstance(context).enqueueUniqueWork(
                SYNC_REQUEST_NAME,
                ExistingWorkPolicy.KEEP,
                request,
            )
        } catch (_: Exception) {
            // Kalau gagal, widget tetap digambar dengan data yang tersimpan.
        }
    }

    private fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val status = prefs.getString("status", null)
            ?: context.getString(R.string.widget_placeholder_status)
        val state = prefs.getString("state", "empty") ?: "empty"
        val storedCountdown = prefs.getString("countdown", "").orEmpty()
        val updated = prefs.getString("updated", "").orEmpty()
        val dateLabel = prefs.getString("dateLabel", "").orEmpty()
        val leave = prefs.getString("leave", context.getString(R.string.widget_placeholder_leave)).orEmpty()
        val stipend = prefs.getString("stipend", context.getString(R.string.widget_placeholder_stipend)).orEmpty()
        val deadline = prefs.getString("deadline", "0")?.toLongOrNull() ?: 0L

        val statusColor = statusColor(context, state)
        val views = RemoteViews(context.packageName, R.layout.widget_logbook)

        views.setTextViewText(R.id.widget_status, status)
        views.setTextColor(R.id.widget_status, statusColor)
        views.setTextViewText(R.id.widget_countdown, countdownText(deadline, storedCountdown, updated))
        views.setTextViewText(R.id.widget_leave, leave)
        views.setTextViewText(R.id.widget_stipend, stipend)
        if (dateLabel.isNotEmpty()) {
            views.setTextViewText(R.id.widget_chip, dateLabel.uppercase())
        }

        views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
        views.setOnClickPendingIntent(R.id.widget_site, openSite(context))
        manager.updateAppWidget(widgetId, views)
    }

    /// Hitung mundur dihitung saat menggambar supaya angkanya selalu akurat.
    private fun countdownText(deadline: Long, stored: String, updated: String): String {
        if (deadline <= 0L) {
            return if (updated.isNotEmpty()) "Diperbarui $updated" else stored
        }
        val remaining = deadline - System.currentTimeMillis()
        // Jika sudah lewat lebih dari 2 jam (hari sudah berganti sebelum sinkron),
        // arahkan pengguna menyinkronkan ulang daripada menampilkan batas kemarin.
        if (remaining <= -7_200_000L) {
            return if (updated.isNotEmpty()) "Ketuk untuk perbarui · $updated" else "Ketuk untuk memperbarui"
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

    companion object {
        private const val PREFS_NAME = "HomeWidgetPreferences"
        private const val SYNC_TASK_NAME = "monev-sync"
        private const val SYNC_REQUEST_NAME = "monev-widget-sync"
    }
}
