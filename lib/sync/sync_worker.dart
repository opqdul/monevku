import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/calc.dart' as calc;
import '../core/formatters.dart';
import '../data/api/monev_api.dart';
import '../data/cache/cache_store.dart';
import '../data/monitor_repository.dart';
import '../widget/home_widget_service.dart';
import '../widget/widget_payload.dart';
import 'notification_service.dart';

const syncTaskName = 'monev-sync';
const reminderTaskName = 'monev-reminder';

const _keyLogStates = 'snapshot_log_states';
const _keyAnnouncementIds = 'snapshot_announcement_ids';
const _keyLastReminderDate = 'last_reminder_date';
const _keyReminderHour = 'reminder_hour';

/// Dijalankan di isolate terpisah oleh WorkManager.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await NotificationService.instance.init();

      final api = await MonevApi.create();
      final cache = await CacheStore.create();
      final monitor = MonitorRepository(api, cache);

      final loggedIn = await api.refresh();
      if (!loggedIn) return true;

      final profile = await monitor.profile(force: true);
      final prefs = await SharedPreferences.getInstance();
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
      );
      await HomeWidgetService.push(payload.toMap());

      if (task == reminderTaskName) {
        await _maybeRemind(prefs, logs, home, now);
      } else {
        await _notifyChanges(prefs, logs, announcements);
      }
    } catch (_) {
      // worker latar tidak boleh melempar error
    }
    return true;
  });
}

Future<void> _maybeRemind(
  SharedPreferences prefs,
  List<dynamic> logs,
  dynamic home,
  DateTime now,
) async {
  final hour = prefs.getInt(_keyReminderHour) ?? 19;
  final todayKey = _dateKey(now);
  final hasLog = logs.any((log) => _dateKey(log.date as DateTime) == todayKey);
  final offDay = home?.isHoliday == true || home?.isScheduledOffDay == true;

  final decision = calc.LogbookReminder.decide(
    nowHour: now.hour,
    reminderHour: hour,
    alreadyRemindedToday: prefs.getString(_keyLastReminderDate) == todayKey,
    offDay: offDay,
    hasLogToday: hasLog,
  );
  if (decision != calc.ReminderDecision.send) return;

  final midnight = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
  await NotificationService.instance
      .showLogbookReminder(formatCountdown(midnight.difference(now)));
  await prefs.setString(_keyLastReminderDate, todayKey);
}

Future<void> _notifyChanges(
  SharedPreferences prefs,
  List<dynamic> logs,
  List<dynamic> announcements,
) async {
  final currentStates = {
    for (final log in logs) _dateKey(log.date as DateTime): log.state as String,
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

String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
