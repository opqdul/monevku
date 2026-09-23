package com.adul.monevku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

class LogbookWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { id -> render(context, appWidgetManager, id) }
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

    /// Hitung mundur dihitung saat menggambar supaya angkanya selalu benar.
    private fun countdownText(deadline: Long, stored: String, updated: String): String {
        if (deadline <= 0L) {
            return if (updated.isNotEmpty()) "Diperbarui $updated" else stored
        }
        val remaining = deadline - System.currentTimeMillis()
        if (remaining <= 0L) return "Batas 23:59 sudah lewat"
        val hours = remaining / 3_600_000L
        val minutes = (remaining % 3_600_000L) / 60_000L
        return if (hours > 0) {
            "sisa ${hours}j ${minutes}m sampai 23:59 WIB"
        } else {
            "sisa ${minutes}m sampai 23:59 WIB"
        }
    }

    /// Warna teks status mengikuti palet pastel aplikasi.
    private fun statusColor(context: Context, state: String): Int = when (state) {
        "approved" -> context.getColor(R.color.widget_on_mint)
        "pending" -> context.getColor(R.color.widget_on_mango)
        "rejected" -> context.getColor(R.color.widget_on_red)
        "off" -> context.getColor(R.color.widget_muted)
        else -> context.getColor(R.color.widget_on_pink)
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
        // Sama dengan nama penyimpanan bawaan plugin home_widget di Android.
        private const val PREFS_NAME = "HomeWidgetPreferences"
    }
}
