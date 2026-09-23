import 'package:workmanager/workmanager.dart';

import 'sync_worker.dart';

class SyncScheduler {
  const SyncScheduler._();

  /// Menyiapkan semua tugas latar.
  ///
  /// Mengembalikan pesan kesalahan kalau penjadwalan gagal, supaya pemanggil bisa
  /// menampilkannya. Sebelumnya kesalahan di sini ditelan diam-diam sehingga
  /// sinkronisasi latar tidak pernah berjalan tanpa ada yang tahu.
  static Future<String?> ensureScheduled({required int reminderHour}) async {
    try {
      await Workmanager().initialize(callbackDispatcher);
      await Workmanager().registerPeriodicTask(
        syncTaskName,
        syncTaskName,
        frequency: const Duration(minutes: 30),
        constraints: Constraints(networkType: NetworkType.connected),
      );
      await scheduleReminder(reminderHour);
      return null;
    } catch (error) {
      return error.toString();
    }
  }

  static Future<void> scheduleReminder(int hour) async {
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, hour);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    // Dibatalkan dulu supaya perubahan jam langsung berlaku.
    await Workmanager().cancelByUniqueName(reminderTaskName);
    await Workmanager().registerPeriodicTask(
      reminderTaskName,
      reminderTaskName,
      frequency: const Duration(hours: 1),
      initialDelay: next.difference(now),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }
}
