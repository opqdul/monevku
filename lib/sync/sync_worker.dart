import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/calc.dart' as calc;
import '../core/formatters.dart';
import '../data/api/monev_api.dart';
import '../data/auth/auth_repository.dart';
import '../data/cache/cache_store.dart';
import '../data/local/app_settings.dart';
import '../data/monitor_repository.dart';
import '../widget/home_widget_service.dart';
import '../widget/widget_payload.dart';
import 'notification_service.dart';
import 'sync_tasks.dart';

const _keyLogStates = 'snapshot_log_states';
const _keyAnnouncementIds = 'snapshot_announcement_ids';

/// Dijalankan di isolate terpisah oleh WorkManager.
@pragma('vm:entry-point')
void callbackDispatcher() {
  debugPrint('[worker] dispatcher masuk');
  Workmanager().executeTask((task, inputData) async {
    debugPrint('[worker] tugas diterima: $task');
    WidgetsFlutterBinding.ensureInitialized();
    // Isolate latar punya memorinya sendiri, jadi data format tanggal harus
    // dimuat ulang di sini. Tanpa ini, semua pemformatan tanggal gagal dan
    // worker berhenti sebelum sempat memperbarui widget atau mengirim pengingat.
    await initializeDateFormatting('id_ID');
    final prefs = await SharedPreferences.getInstance();
    debugPrint('[worker] preferensi siap');
    try {
      await NotificationService.instance.init();
      debugPrint('[worker] notifikasi siap');

      final api = await MonevApi.create();
      final cache = await CacheStore.create();
      final monitor = MonitorRepository(api, cache);
      final auth = AuthRepository(api);
      api.onSessionLost = auth.autoLogin;
      debugPrint('[worker] api siap');

      if (!await api.refresh()) {
        // Sesi berakhir: coba masuk lagi diam-diam memakai kredensial tersimpan.
        debugPrint('[worker] sesi habis, coba login ulang otomatis');
        if (await auth.autoLogin()) {
          debugPrint('[worker] login ulang otomatis berhasil');
        } else {
          // Pengguna diberi tahu sekali sehari supaya tidak mengira pemantauan
          // masih jalan, tetapi tidak diganggu berulang-ulang.
          await prefs.setString(
            backgroundWorkerErrorKey,
            'Sesi berakhir, buka aplikasi untuk masuk lagi',
          );
          final todayKey = calc.dateKey(DateTime.now());
          if (calc.shouldNotifySessionExpired(
            lastNoticeDate: prefs.getString(lastSessionNoticeKey),
            todayKey: todayKey,
          )) {
            await NotificationService.instance.showStatusChange(
              'Sesi berakhir. Buka aplikasi untuk masuk lagi supaya pemantauan lanjut.',
            );
            await prefs.setString(lastSessionNoticeKey, todayKey);
          }
          return true;
        }
      }
      debugPrint('[worker] sesi tersegarkan');

      final profile = await monitor.profile(force: true);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final period = calc.PeriodCalculator.currentPeriod(
        profile.startDate ?? today,
        profile.endDate ?? today,
        today,
      );

      final results = await Future.wait([
        monitor.home(force: true),
        monitor.dailyLogs(
          participantId: profile.id,
          month: DateTime(now.year, now.month),
          force: true,
        ),
        monitor.attendance(
          participantId: profile.id,
          start: period.$1,
          end: period.$2,
          force: true,
        ),
        monitor.holidays(force: true),
        monitor.announcements(force: true),
      ]);

      final home = results[0] as dynamic;
      final logs = results[1] as dynamic;
      final attendance = results[2] as dynamic;
      final holidays = results[3] as dynamic;
      final announcements = results[4] as dynamic;

      final payload = WidgetPayload.build(
        profile: profile,
        home: home,
        logs: logs,
        attendance: attendance,
        holidays: holidays,
        now: now,
        umkManual: await AppSettings.umkOverride(),
      );
      await HomeWidgetService.push(payload.toMap());
      await prefs.setString(lastBackgroundSyncKey, now.toIso8601String());
      await prefs.setString(backgroundWorkerErrorKey, '');
      debugPrint('[worker] widget diperbarui');

      if (task == reminderTaskName) {
        await _maybeRemind(prefs, logs, home, now);
        // Daftarkan lagi untuk besok, karena pengingat berupa tugas sekali jalan.
        await scheduleDailyReminder(
          prefs.getInt(reminderHourKey) ?? 19,
          prefs.getInt(reminderMinuteKey) ?? 0,
        );
      } else {
        await _notifyChanges(prefs, logs, announcements);
        await _maybePeriodicRemind(prefs, logs, home, now);
      }
    } catch (error) {
      // Kesalahan disimpan supaya bisa dilihat pengguna, bukan ditelan diam-diam.
      debugPrint('[worker] gagal: $error');
      await prefs.setString(backgroundWorkerErrorKey, '$error');
    }
    debugPrint('[worker] selesai');
    return true;
  });
}

Future<void> _maybeRemind(
  SharedPreferences prefs,
  List<dynamic> logs,
  dynamic home,
  DateTime now,
) async {
  final hour = prefs.getInt(reminderHourKey) ?? 19;
  final minute = prefs.getInt(reminderMinuteKey) ?? 0;
  final todayKey = calc.dateKey(now);
  final hasLog = logs.any((log) => calc.dateKey(log.date as DateTime) == todayKey);
  final offDay = home?.isHoliday == true || home?.isScheduledOffDay == true;

  if (offDay || hasLog) {
    await NotificationService.instance.cancelReminder();
    return;
  }

  final decision = calc.LogbookReminder.decide(
    nowMinutes: calc.LogbookReminder.minutesOf(now),
    reminderMinutes: hour * 60 + minute,
    alreadyRemindedToday: prefs.getString(lastReminderDateKey) == todayKey,
    offDay: offDay,
    hasLogToday: hasLog,
  );
  if (decision != calc.ReminderDecision.send) return;

  final midnight = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
  await NotificationService.instance
      .showLogbookReminder(formatCountdown(midnight.difference(now)));
  await prefs.setString(lastReminderDateKey, todayKey);
}

Future<void> _maybePeriodicRemind(
  SharedPreferences prefs,
  List<dynamic> logs,
  dynamic home,
  DateTime now,
) async {
  final hour = prefs.getInt(reminderHourKey) ?? 19;
  final minute = prefs.getInt(reminderMinuteKey) ?? 0;
  final todayKey = calc.dateKey(now);
  final hasLog = logs.any((log) => calc.dateKey(log.date as DateTime) == todayKey);
  final offDay = home?.isHoliday == true || home?.isScheduledOffDay == true;

  if (offDay || hasLog) {
    await NotificationService.instance.cancelReminder();
    return;
  }

  final nowMinutes = calc.LogbookReminder.minutesOf(now);
  final reminderMinutes = hour * 60 + minute;

  // Jika sudah melewati jam pengingat dan logbook belum diisi, perbarui notifikasi pengingat
  if (nowMinutes >= reminderMinutes) {
    final midnight = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    await NotificationService.instance
        .showLogbookReminder(formatCountdown(midnight.difference(now)));
    await prefs.setString(lastReminderDateKey, todayKey);
  }
}

Future<void> _notifyChanges(
  SharedPreferences prefs,
  List<dynamic> logs,
  List<dynamic> announcements,
) async {
  final currentStates = {
    for (final log in logs) calc.dateKey(log.date as DateTime): log.state as String,
  };
  final previousStates = _decodeMap(prefs.getString(_keyLogStates));
  for (final entry in currentStates.entries) {
    final previous = previousStates[entry.key];
    if (previous != null && previous != entry.value) {
      await NotificationService.instance
          .showStatusChange('Laporan ${entry.key} sekarang ${_stateLabel(entry.value)}');
    }
  }
  await prefs.setString(_keyLogStates, jsonEncode(currentStates));

  final currentIds = announcements.map((item) => '${item.id}').toSet();
  final previousIds = prefs.getStringList(_keyAnnouncementIds)?.toSet() ?? <String>{};
  final fresh = announcements.where((item) => !previousIds.contains('${item.id}')).toList();
  if (previousIds.isNotEmpty && fresh.isNotEmpty) {
    await NotificationService.instance
        .showNewAnnouncement(fresh.first.title as String, fresh.length);
  }
  await prefs.setStringList(_keyAnnouncementIds, currentIds.toList());
}

Map<String, String> _decodeMap(String? raw) {
  if (raw == null || raw.isEmpty) return {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return decoded.map((key, value) => MapEntry('$key', '$value'));
    }
  } catch (_) {}
  return {};
}

String _stateLabel(String state) => switch (state.toUpperCase()) {
      'APPROVED' => 'disetujui',
      'PENDING' => 'menunggu review',
      'REJECTED' => 'ditolak',
      _ => state.toLowerCase(),
    };
