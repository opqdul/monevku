import 'package:workmanager/workmanager.dart';

/// Nama tugas latar, dipakai aplikasi, worker, dan widget.
const syncTaskName = 'monev-sync';
const reminderTaskName = 'monev-reminder';

/// Kunci penyimpanan pengaturan dan catatan latar.
const reminderHourKey = 'reminder_hour';
const reminderMinuteKey = 'reminder_minute';
const lastReminderDateKey = 'last_reminder_date';
const lastBackgroundSyncKey = 'last_bg_sync';
const backgroundSyncErrorKey = 'bg_sync_error';
const backgroundWorkerErrorKey = 'bg_worker_error';
const lastSessionNoticeKey = 'last_session_notice';
const signedOutIntentionalKey = 'signed_out_intentional';
const autoLoginLastAttemptKey = 'auto_login_last_attempt';
const autoLoginFailuresKey = 'auto_login_failures';
const autoLoginLastSuccessKey = 'auto_login_last_success';

/// Sinkronisasi berkala. Memakai kebijakan "keep" supaya jadwal yang sudah ada
/// tidak direset setiap aplikasi dibuka, karena reset terus-menerus membuat
/// sinkronisasi berikutnya terdorong semakin jauh.
Future<void> schedulePeriodicSync() async {
  await Workmanager().registerPeriodicTask(
    syncTaskName,
    syncTaskName,
    frequency: const Duration(minutes: 30),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

/// Pengingat harian sebagai tugas sekali jalan, bukan tugas berkala.
///
/// Tugas berkala jam-an mudah tertunda oleh sistem, sehingga pengingat bisa
/// terlewat. Tugas sekali jalan dengan jeda ke waktu pengingat jauh lebih tepat,
/// lalu worker mendaftarkannya lagi untuk besok.
Future<void> scheduleDailyReminder(int hour, int minute) async {
  final now = DateTime.now();
  var next = DateTime(now.year, now.month, now.day, hour, minute);
  if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
  await Workmanager().registerOneOffTask(
    reminderTaskName,
    reminderTaskName,
    initialDelay: next.difference(now),
    existingWorkPolicy: ExistingWorkPolicy.replace,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}
