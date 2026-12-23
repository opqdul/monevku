package com.adul.monevku

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canUseFullScreenIntent" -> {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            nm.canUseFullScreenIntent()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "openFullScreenIntentSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                                data = Uri.parse("package:$packageName")
                            }
                        } else {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        }
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(null)
                    }

                    "scheduleFullScreenAlarm" -> {
                        val triggerAt = (call.argument<Number>("triggerAtMillis"))?.toLong() ?: 0L
                        val deadline = (call.argument<Number>("deadlineMillis"))?.toLong() ?: 0L
                        val title = call.argument<String>("title") ?: "Logbook hari ini belum diisi"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        if (triggerAt <= 0L) {
                            result.success(false)
                        } else {
                            val ok = ReminderAlarmScheduler.scheduleExact(
                                context = this,
                                triggerAtMillis = triggerAt,
                                deadlineMillis = deadline,
                                title = title,
                                subtitle = subtitle,
                                isSnooze = false,
                            )
                            result.success(ok)
                        }
                    }

                    "cancelFullScreenAlarm" -> {
                        ReminderAlarmScheduler.cancel(this)
                        result.success(null)
                    }

                    "triggerTestFullScreenAlarm" -> {
                        val intent = Intent(this, ReminderAlarmActivity::class.java).apply {
                            putExtra(ReminderAlarmActivity.EXTRA_TITLE, "Uji alarm logbook")
                            putExtra(
                                ReminderAlarmActivity.EXTRA_SUBTITLE,
                                "Begini tampilan pengingat layar penuh saat mendekati batas 23:59 WIB.",
                            )
                            putExtra(
                                ReminderAlarmActivity.EXTRA_DEADLINE_MILLIS,
                                System.currentTimeMillis() + 4 * 3_600_000L + 15 * 60_000L,
                            )
                            putExtra(ReminderAlarmActivity.EXTRA_IS_TEST, true)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    }

                    "supportedAbis" -> {
                        result.success(Build.SUPPORTED_ABIS.toList())
                    }

                    "appVersion" -> {
                        val version = try {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0).versionName ?: "0.2.2"
                        } catch (_: Exception) {
                            "0.2.2"
                        }
                        result.success(version)
                    }

                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        val ignoring = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            pm.isIgnoringBatteryOptimizations(packageName)
                        } else {
                            true
                        }
                        result.success(ignoring)
                    }

                    "openBatteryOptimizationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        } catch (_: Exception) {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallback)
                        }
                        result.success(null)
                    }

                    "canRequestPackageInstalls" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "openUnknownSourcesSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        }
                        result.success(null)
                    }

                    "installApk" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            result.success(launchApkInstaller(File(filePath)))
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun launchApkInstaller(file: File): Boolean {
        if (!file.exists() || file.length() <= 0L) return false
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    companion object {
        private const val CHANNEL = "com.adul.monevku/native"
    }
}
