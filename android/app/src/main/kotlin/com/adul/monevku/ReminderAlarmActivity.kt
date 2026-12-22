package com.adul.monevku

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.WindowManager
import android.widget.Button
import android.widget.TextView
import java.util.Locale

/**
 * Layar alarm penuh ala aplikasi Jam Beker untuk pengingat batas logbook
 * 23:59 WIB. Tampil di atas layar kunci tanpa mengekspos data pribadi akun.
 */
class ReminderAlarmActivity : Activity() {

    private var ringtone: Ringtone? = null
    private var vibrator: Vibrator? = null
    private val handler = Handler(Looper.getMainLooper())
    private var deadlineMillis: Long = 0L

    private lateinit var countdownView: TextView

    private val tickRunnable = object : Runnable {
        override fun run() {
            updateCountdown()
            handler.postDelayed(this, 1000L)
        }
    }

    private val autoStopRunnable = Runnable {
        stopAlertMedia()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        setContentView(R.layout.activity_reminder_alarm)

        val title = intent.getStringExtra(EXTRA_TITLE) ?: "Logbook hari ini belum diisi"
        val subtitle = intent.getStringExtra(EXTRA_SUBTITLE)
            ?: "Segera isi laporan harian di MagangHub sebelum 23:59 WIB."
        deadlineMillis = intent.getLongExtra(EXTRA_DEADLINE_MILLIS, 0L)
        val isTest = intent.getBooleanExtra(EXTRA_IS_TEST, false)

        findViewById<TextView>(R.id.alarm_badge).text =
            if (isTest) "UJI ALARM LAYAR PENUH" else "PENGINGAT LOGBOOK · 23:59 WIB"
        findViewById<TextView>(R.id.alarm_title).text = title
        findViewById<TextView>(R.id.alarm_subtitle).text = subtitle
        countdownView = findViewById(R.id.alarm_countdown)

        findViewById<Button>(R.id.alarm_open_site).setOnClickListener {
            stopAlertMedia()
            ReminderAlarmReceiver.dismissNotification(this)
            dismissKeyguardThen {
                startActivity(
                    Intent(
                        Intent.ACTION_VIEW,
                        Uri.parse(ReminderAlarmReceiver.MONEV_DASHBOARD_URL),
                    ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) },
                )
                finish()
            }
        }

        findViewById<Button>(R.id.alarm_snooze).setOnClickListener {
            stopAlertMedia()
            ReminderAlarmReceiver.dismissNotification(this)
            if (!isTest) {
                ReminderAlarmScheduler.scheduleSnooze(this, 15, deadlineMillis)
            }
            finish()
        }

        findViewById<Button>(R.id.alarm_dismiss).setOnClickListener {
            stopAlertMedia()
            ReminderAlarmReceiver.dismissNotification(this)
            finish()
        }

        updateCountdown()
        handler.postDelayed(tickRunnable, 1000L)
        startAlertMedia()
        // Matikan suara & getar otomatis setelah 2 menit supaya tidak menguras baterai.
        handler.postDelayed(autoStopRunnable, 120_000L)
    }

    private fun updateCountdown() {
        if (deadlineMillis <= 0L) {
            countdownView.text = "23:59 WIB"
            return
        }
        val remaining = (deadlineMillis - System.currentTimeMillis()).coerceAtLeast(0L)
        val hours = remaining / 3_600_000L
        val minutes = (remaining % 3_600_000L) / 60_000L
        val seconds = (remaining % 60_000L) / 1000L
        countdownView.text = String.format(Locale.US, "%02dj %02dm %02dd", hours, minutes, seconds)
    }

    private fun startAlertMedia() {
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            if (uri != null) {
                val player = RingtoneManager.getRingtone(applicationContext, uri)
                player?.audioAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    player?.isLooping = true
                }
                player?.play()
                ringtone = player
            }
        } catch (_: Exception) {
        }

        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vibrator = vib
            val pattern = longArrayOf(0, 700, 500, 700, 900)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vib.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopAlertMedia() {
        try {
            ringtone?.stop()
        } catch (_: Exception) {
        }
        ringtone = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        vibrator = null
    }

    private fun dismissKeyguardThen(action: () -> Unit) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            if (km.isKeyguardLocked) {
                km.requestDismissKeyguard(
                    this,
                    object : KeyguardManager.KeyguardDismissCallback() {
                        override fun onDismissSucceeded() {
                            action()
                        }

                        override fun onDismissCancelled() {
                            finish()
                        }

                        override fun onDismissError() {
                            action()
                        }
                    },
                )
                return
            }
        }
        action()
    }

    override fun onDestroy() {
        handler.removeCallbacks(tickRunnable)
        handler.removeCallbacks(autoStopRunnable)
        stopAlertMedia()
        super.onDestroy()
    }

    companion object {
        const val EXTRA_TITLE = "extra_title"
        const val EXTRA_SUBTITLE = "extra_subtitle"
        const val EXTRA_DEADLINE_MILLIS = "extra_deadline_millis"
        const val EXTRA_IS_TEST = "extra_is_test"
    }
}
