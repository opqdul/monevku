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
import '../update/app_updater.dart';
import '../widget/home_widget_service.dart';
import '../widget/widget_payload.dart';
import 'change_tracker.dart';
import 'notification_service.dart';
import 'sync_tasks.dart';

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
      final nowUtc = DateTime.now().toUtc();
      final nowWib = toWibWallClock(nowUtc);
      final today = DateTime(nowWib.year, nowWib.month, nowWib.day);
      final start = profile.startDate ?? today;
      final end = profile.endDate ?? today;
      final periodIndex = calc.PeriodCalculator.currentIndex(start, end, today);
      final period = calc.PeriodCalculator.currentPeriod(start, end, today);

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
        monitor.paymentClaim(periodStart: period.$1, force: true),
        profile.batchId == null
            ? Future<ClaimsReadiness?>.value(null)
            : monitor.claimsReadiness(
                participantId: profile.id,
                scheduleId: profile.batchId!,
                periodStart: period.$1,
                force: true,
              ),
      ]);

      final home = results[0] as HomeStatus?;
      final logs = results[1] as List<DailyLog>;
      final attendance = results[2] as List<Attendance>;
      final holidays = results[3] as List<Holiday>;
      final announcements = results[4] as List<Announcement>;
      final claim = results[5] as ClaimSummary?;
      final readiness = results[6] as ClaimsReadiness?;

      final payload = WidgetPayload.build(
        profile: profile,
        home: home,
        logs: logs,
        attendance: attendance,
        holidays: holidays,
        now: nowUtc,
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
        await _notifyChanges(
          prefs: prefs,
          attendance: attendance,
          logs: logs,
          announcements: announcements,
        );
        await _notifyClaimWindow(
          prefs: prefs,
          periodIndex: periodIndex,
          claim: claim,
          readiness: readiness,
          nowUtc: nowUtc,
        );
        await _checkBackgroundAppUpdate();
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
  final hasLogOrAttendance =
      logs.any((log) => calc.dateKey(log.date) == todayKey) ||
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

Future<void> _notifyChanges({
  required SharedPreferences prefs,
  required List<Attendance> attendance,
  required List<DailyLog> logs,
  required List<Announcement> announcements,
}) async {
  final currentStates = StatusChangeTracker.buildSnapshot(
    attendance: attendance,
    logs: logs,
  );
  final previousStates =
      StatusChangeTracker.decodeMap(prefs.getString(snapshotDayStatesKey));
  final changes = StatusChangeTracker.diff(previousStates, currentStates);
  final batch = StatusChangeTracker.summarize(changes);

  if (batch.urgentMessage != null) {
    await NotificationService.instance
        .showUrgentStatusChange(batch.urgentMessage!);
  }
  if (batch.approvedMessage != null) {
    await NotificationService.instance.showStatusChange(batch.approvedMessage!);
  } else if (batch.otherMessage != null) {
    await NotificationService.instance.showStatusChange(batch.otherMessage!);
  }

  final merged = {...previousStates, ...currentStates};
  await prefs.setString(snapshotDayStatesKey, jsonEncode(merged));

  final currentIds = announcements.map((item) => '${item.id}').toSet();
  final previousIds =
      prefs.getStringList(snapshotAnnouncementIdsKey)?.toSet() ?? <String>{};
  final fresh = announcements
      .where((item) => !previousIds.contains('${item.id}'))
      .toList(growable: false);
  if (previousIds.isNotEmpty && fresh.isNotEmpty) {
    await NotificationService.instance
        .showNewAnnouncement(fresh.first.title, fresh.length);
  }
  await prefs.setStringList(
    snapshotAnnouncementIdsKey,
    {...previousIds, ...currentIds}.toList(growable: false),
  );
}

Future<void> _notifyClaimWindow({
  required SharedPreferences prefs,
  required int periodIndex,
  required ClaimSummary? claim,
  required ClaimsReadiness? readiness,
  required DateTime nowUtc,
}) async {
  final notice = ClaimWindowNotice.evaluate(
    periodIndex: periodIndex,
    claim: claim,
    readiness: readiness,
    nowUtc: nowUtc,
  );
  if (notice == null || !notice.isWindowOpen) return;
  if (prefs.getString(lastNotifiedClaimPeriodKey) == notice.windowKey) return;

  await NotificationService.instance.showClaimWindowOpen(
    title: notice.title,
    body: notice.subtitle,
  );
  await prefs.setString(lastNotifiedClaimPeriodKey, notice.windowKey);
}

Future<void> _checkBackgroundAppUpdate() async {
  try {
    final result = await AppUpdater.instance.check(manual: false);
    final release = result.available;
    if (release == null) return;
    final lastNotified = await AppSettings.lastNotifiedUpdateVersion();
    if (lastNotified == release.version) return;
    await NotificationService.instance.showAppUpdateAvailable(release.version);
    await AppSettings.setLastNotifiedUpdateVersion(release.version);
  } catch (_) {}
}
