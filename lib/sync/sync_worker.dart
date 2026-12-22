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
import '../data/models.dart';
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
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('id_ID');
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final hour = prefs.getInt(reminderHourKey) ?? 19;
    final minute = prefs.getInt(reminderMinuteKey) ?? 0;

    var shouldRetry = false;
    try {
      await NotificationService.instance.init();

      if (prefs.getBool(signedOutIntentionalKey) == true) {
        return true;
      }

      final api = await MonevApi.create();
      final cache = await CacheStore.create();
      final monitor = MonitorRepository(api, cache);
      final auth = AuthRepository(api);
      api.onSessionLost = auth.autoLogin;

      if (!await api.refresh()) {
        if (!await auth.autoLogin()) {
          await prefs.setString(
            backgroundWorkerErrorKey,
            'Sesi berakhir, buka aplikasi untuk masuk lagi',
          );
          final todayKey = calc.dateKey(toWibWallClock(DateTime.now()));
          if (calc.shouldNotifySessionExpired(
            lastNoticeDate: prefs.getString(lastSessionNoticeKey),
            todayKey: todayKey,
          )) {
            await NotificationService.instance.showSessionExpired(
              'Buka aplikasi untuk masuk lagi supaya pemantauan lanjut.',
            );
            await prefs.setString(lastSessionNoticeKey, todayKey);
          }
          return true;
        }
      }

      final profile = await monitor.profile(force: true);
      final nowWib = toWibWallClock(DateTime.now());
      final today = DateTime(nowWib.year, nowWib.month, nowWib.day);
      final period = calc.PeriodCalculator.currentPeriod(
        profile.startDate ?? today,
        profile.endDate ?? today,
        today,
      );

      final results = await Future.wait([
        monitor.home(force: true),
        monitor.dailyLogsForPeriod(
          participantId: profile.id,
          start: period.$1,
          end: period.$2,
          force: true,
        ),
        monitor.attendance(
          participantId: profile.id,
          start: period.$1,
          end: period.$2,
          force: true,
        ),
        monitor.holidaysForProfile(profile, force: true),
        monitor.announcements(force: true),
      ]);

      final home = results[0] as HomeStatus?;
      final logs = results[1] as List<DailyLog>;
      final attendance = results[2] as List<Attendance>;
      final holidays = results[3] as List<Holiday>;
      final announcements = results[4] as List<Announcement>;

      final payload = WidgetPayload.build(
        profile: profile,
        home: home,
        logs: logs,
        attendance: attendance,
        holidays: holidays,
        now: DateTime.now(),
        umkManual: await AppSettings.umkOverride(),
      );
      await HomeWidgetService.push(payload.toMap());
      await prefs.setString(
        lastBackgroundSyncKey,
        DateTime.now().toIso8601String(),
      );
      await prefs.setString(backgroundWorkerErrorKey, '');

      final offWeekdays = calc.WorkdayCalendar.parseOffDays(profile.offDays);
      final holidayDates = holidays
          .map((h) => DateTime(h.date.year, h.date.month, h.date.day))
          .toSet();

      if (task != reminderTaskName) {
        await _notifyChanges(prefs, logs, announcements);
      }

      await _applyReminderPlan(
        prefs: prefs,
        logs: logs,
        attendance: attendance,
        home: home,
        offWeekdays: offWeekdays,
        holidayDates: holidayDates,
        nowWib: nowWib,
        hour: hour,
        minute: minute,
      );
    } catch (error) {
      debugPrint('[worker] gagal: $error');
      await prefs.setString(backgroundWorkerErrorKey, '$error');
      shouldRetry = true;
    } finally {
      // Pastikan pengingat harian selalu terdaftar ulang untuk esok walau
      // sinkronisasi malam ini terkendala jaringan.
      if (task == reminderTaskName) {
        try {
          await scheduleDailyReminder(hour, minute);
        } catch (_) {}
      }
    }
    return !shouldRetry;
  });
}

Future<void> _applyReminderPlan({
  required SharedPreferences prefs,
  required List<DailyLog> logs,
  required List<Attendance> attendance,
  required HomeStatus? home,
  required Set<int> offWeekdays,
  required Set<DateTime> holidayDates,
  required DateTime nowWib,
  required int hour,
  required int minute,
}) async {
  final todayKey = calc.dateKey(nowWib);
  final todayDate = DateTime(nowWib.year, nowWib.month, nowWib.day);
  final hasLogOrAttendance = logs.any((log) => calc.dateKey(log.date) == todayKey) ||
      attendance.any((att) => calc.dateKey(att.date) == todayKey);
  final offDay = home?.isHoliday == true ||
      home?.isScheduledOffDay == true ||
      offWeekdays.contains(todayDate.weekday) ||
      holidayDates.contains(todayDate);

  await persistReminderContext(
    todayWib: nowWib,
    todayDoneOrOff: hasLogOrAttendance || offDay,
    offWeekdays: offWeekdays,
    holidays: holidayDates,
  );

  final plan = calc.ReminderPlan.decide(
    nowMinutes: calc.LogbookReminder.minutesOf(nowWib),
    reminderMinutes: hour * 60 + minute,
    hasLog: hasLogOrAttendance,
    offDay: offDay,
    alreadyNotified: prefs.getString(lastReminderDateKey) == todayKey,
  );

  if (plan.cancelToday) {
    await NotificationService.instance.cancelReminder();
  }

  final fullScreenAlarm = await AppSettings.fullScreenAlarmEnabled();

  if (plan.notify) {
    final remaining = wibMidnightAfter(nowWib).difference(nowWib);
    await NotificationService.instance
        .showLogbookReminder(formatCountdown(remaining));
    await prefs.setString(lastReminderDateKey, todayKey);
  }

  if (plan.reschedule && !fullScreenAlarm) {
    await NotificationService.instance.scheduleExactLogbookReminder(
      hour: hour,
      minute: minute,
      forceReplace: true,
      fullScreenAlarm: false,
      skipToday: hasLogOrAttendance || offDay || plan.notify,
      offWeekdays: offWeekdays,
      holidays: holidayDates,
    );
  }
}

Future<void> _notifyChanges(
  SharedPreferences prefs,
  List<DailyLog> logs,
  List<Announcement> announcements,
) async {
  final currentStates = {
    for (final log in logs) calc.dateKey(log.date): log.state,
  };
  final previousStates = _decodeMap(prefs.getString(_keyLogStates));
  for (final entry in currentStates.entries) {
    final previous = previousStates[entry.key];
    if (previous != null && previous != entry.value) {
      final parsedDate = parseIsoDate(entry.key);
      final labelDate =
          parsedDate == null ? entry.key : formatShortDate(parsedDate);
      await NotificationService.instance.showStatusChange(
        'Laporan $labelDate sekarang ${_stateLabel(entry.value)}',
      );
    }
  }
  await prefs.setString(_keyLogStates, jsonEncode(currentStates));

  final currentIds = announcements.map((item) => '${item.id}').toSet();
  final previousIds =
      prefs.getStringList(_keyAnnouncementIds)?.toSet() ?? <String>{};
  final fresh =
      announcements.where((item) => !previousIds.contains('${item.id}')).toList();
  if (previousIds.isNotEmpty && fresh.isNotEmpty) {
    await NotificationService.instance
        .showNewAnnouncement(fresh.first.title, fresh.length);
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

String _stateLabel(String state) => switch (state.trim().toUpperCase()) {
      'APPROVED' || 'DISETUJUI' => 'disetujui mentor',
      'PENDING' || 'SUBMITTED' || 'WAITING_MENTOR' || 'MENUNGGU' =>
        'menunggu review mentor',
      'REVISION' || 'REVISI' || 'NEED_ACTION' || 'ACTION_REQUIRED' ||
      'PERLU_TINDAKAN' || 'RETURNED' =>
        'perlu diperbaiki',
      'REJECTED' || 'DITOLAK' => 'ditolak mentor',
      _ => state.toLowerCase().replaceAll('_', ' '),
    };
