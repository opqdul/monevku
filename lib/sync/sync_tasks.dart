import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/calc.dart';
import '../core/formatters.dart';

/// Nama tugas latar, dipakai aplikasi, worker, dan widget.
const syncTaskName = 'monev-sync';
const reminderTaskName = 'monev-reminder';

/// Kunci penyimpanan pengaturan dan catatan latar.
const reminderHourKey = 'reminder_hour';
const reminderMinuteKey = 'reminder_minute';
const lastReminderDateKey = 'last_reminder_date';
const reminderFilledDateKey = 'reminder_filled_date';
const reminderOffDatesKey = 'reminder_off_dates';
const lastBackgroundSyncKey = 'last_bg_sync';
const backgroundSyncErrorKey = 'bg_sync_error';
const backgroundWorkerErrorKey = 'bg_worker_error';
const lastSessionNoticeKey = 'last_session_notice';
const signedOutIntentionalKey = 'signed_out_intentional';
const autoLoginLastAttemptKey = 'auto_login_last_attempt';
const autoLoginFailuresKey = 'auto_login_failures';
const autoLoginLastSuccessKey = 'auto_login_last_success';

/// Sinkronisasi berkala setiap 30 menit. Memakai kebijakan "keep" supaya jadwal
/// yang sudah ada tidak direset setiap aplikasi dibuka.
Future<void> schedulePeriodicSync() async {
  await Workmanager().registerPeriodicTask(
    syncTaskName,
    syncTaskName,
    frequency: const Duration(minutes: 30),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

/// Pengingat harian sebagai tugas sekali jalan dengan jam dinding WIB.
Future<void> scheduleDailyReminder(int hour, int minute) async {
  final nowWib = toWibWallClock(DateTime.now());
  var next = DateTime(nowWib.year, nowWib.month, nowWib.day, hour, minute);
  if (!next.isAfter(nowWib)) next = next.add(const Duration(days: 1));
  await Workmanager().registerOneOffTask(
    reminderTaskName,
    reminderTaskName,
    initialDelay: next.difference(nowWib),
    existingWorkPolicy: ExistingWorkPolicy.replace,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

/// Menyimpan status hari ini dan daftar hari libur/off-day 45 hari ke depan
/// ke SharedPreferences supaya receiver alarm native Android tidak pernah
/// berbunyi pada hari libur atau setelah logbook terisi.
Future<void> persistReminderContext({
  required DateTime todayWib,
  required bool todayDoneOrOff,
  required Set<int> offWeekdays,
  required Set<DateTime> holidays,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final todayStr = dateKey(todayWib);
  if (todayDoneOrOff) {
    await prefs.setString(reminderFilledDateKey, todayStr);
  } else if (prefs.getString(reminderFilledDateKey) == todayStr) {
    await prefs.remove(reminderFilledDateKey);
  }

  final normalizedHolidays =
      holidays.map((d) => DateTime(d.year, d.month, d.day)).toSet();
  final offList = <String>[];
  var cursor = DateTime(todayWib.year, todayWib.month, todayWib.day);
  for (var i = 0; i < 45; i++) {
    if (offWeekdays.contains(cursor.weekday) ||
        normalizedHolidays.contains(cursor)) {
      offList.add(dateKey(cursor));
    }
    cursor = cursor.add(const Duration(days: 1));
  }
  await prefs.setString(reminderOffDatesKey, offList.join(','));
}
