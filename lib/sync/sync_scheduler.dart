import 'package:workmanager/workmanager.dart';

import 'notification_service.dart';
import 'sync_tasks.dart';
import 'sync_worker.dart';

class SyncScheduler {
  const SyncScheduler._();

  /// Menyiapkan semua tugas latar.
  ///
  /// Mengembalikan pesan kesalahan kalau penjadwalan gagal, supaya pemanggil bisa
  /// menampilkannya. Sebelumnya kesalahan di sini ditelan diam-diam sehingga
  /// sinkronisasi latar tidak pernah berjalan tanpa ada yang tahu.
  static Future<String?> ensureScheduled({
    required int reminderHour,
    required int reminderMinute,
  }) async {
    try {
      await NotificationService.instance.scheduleExactLogbookReminder(
        hour: reminderHour,
        minute: reminderMinute,
      );
      await Workmanager().initialize(callbackDispatcher);
      await schedulePeriodicSync();
      await scheduleDailyReminder(reminderHour, reminderMinute);
      return null;
    } catch (error) {
      return error.toString();
    }
  }
}
