import 'package:workmanager/workmanager.dart';

import 'notification_service.dart';
import 'sync_tasks.dart';
import 'sync_worker.dart';

class SyncScheduler {
  const SyncScheduler._();

  static bool _wmInitialized = false;

  /// Menyiapkan semua tugas latar dan jadwal pengingat.
  static Future<String?> ensureScheduled({
    required int reminderHour,
    required int reminderMinute,
    bool forceReplace = false,
    bool fullScreenAlarm = false,
    bool skipToday = false,
    Set<int> offWeekdays = const {DateTime.saturday, DateTime.sunday},
    Set<DateTime> holidays = const {},
  }) async {
    try {
      await NotificationService.instance.scheduleExactLogbookReminder(
        hour: reminderHour,
        minute: reminderMinute,
        forceReplace: forceReplace,
        fullScreenAlarm: fullScreenAlarm,
        skipToday: skipToday,
        offWeekdays: offWeekdays,
        holidays: holidays,
      );
      if (!_wmInitialized) {
        await Workmanager().initialize(callbackDispatcher);
        _wmInitialized = true;
      }
      await schedulePeriodicSync();
      await scheduleDailyReminder(reminderHour, reminderMinute);
      return null;
    } catch (error) {
      return error.toString();
    }
  }
}
