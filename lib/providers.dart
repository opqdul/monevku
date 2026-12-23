import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/calc.dart';
import 'core/formatters.dart';
import 'data/api/monev_api.dart';
import 'data/auth/auth_repository.dart';
import 'data/cache/cache_store.dart';
import 'data/local/app_settings.dart';
import 'data/local/read_store.dart';
import 'data/models.dart';
import 'data/monitor_repository.dart';
import 'sync/change_tracker.dart';
import 'sync/notification_service.dart';
import 'sync/sync_scheduler.dart';
import 'sync/sync_tasks.dart';
import 'ui/pages/beranda_page.dart';
import 'update/app_updater.dart';
import 'widget/home_widget_service.dart';
import 'widget/widget_payload.dart';

class AppServices {
  const AppServices({
    required this.api,
    required this.auth,
    required this.monitor,
    required this.cache,
  });

  final MonevApi api;
  final AuthRepository auth;
  final MonitorRepository monitor;
  final CacheStore cache;
}

final appServicesProvider = FutureProvider<AppServices>((ref) async {
  final api = await MonevApi.create();
  final cache = await CacheStore.create();
  final auth = AuthRepository(api);
  api.onSessionLost = auth.autoLogin;
  return AppServices(
    api: api,
    auth: auth,
    monitor: MonitorRepository(api, cache),
    cache: cache,
  );
});

enum SessionPhase { loggedIn, loggedOut }

class SessionNotifier extends AsyncNotifier<SessionPhase> {
  @override
  Future<SessionPhase> build() async {
    final services = await ref.watch(appServicesProvider.future);
    var restored = await services.auth
        .restoreSession()
        .timeout(const Duration(seconds: 25), onTimeout: () => false);
    if (!restored) {
      restored = await services.auth
          .autoLogin()
          .timeout(const Duration(seconds: 30), onTimeout: () => false);
    }
    return restored ? SessionPhase.loggedIn : SessionPhase.loggedOut;
  }

  Future<bool> completeLogin(String code, String state) async {
    final services = await ref.read(appServicesProvider.future);
    final ok = await services.auth.completeLogin(code, state);
    if (ok) {
      ref.invalidateSelf();
    }
    return ok;
  }

  Future<bool> loginWithCredentials(String username, String password) async {
    final services = await ref.read(appServicesProvider.future);
    final ok = await services.auth.loginWithCredentials(username, password);
    if (ok) {
      ref.invalidateSelf();
    }
    return ok;
  }

  Future<void> logout() async {
    final services = await ref.read(appServicesProvider.future);
    await services.auth.logout();
    await services.cache.clear();
    await NotificationService.instance.cancelReminder();
    state = const AsyncData(SessionPhase.loggedOut);
    ref.invalidate(berandaProvider);
  }

  Future<void> logoutKeepingCredentials() async {
    final services = await ref.read(appServicesProvider.future);
    await services.auth.logoutKeepCredentials();
    await services.cache.clear();
    await NotificationService.instance.cancelReminder();
    state = const AsyncData(SessionPhase.loggedOut);
    ref.invalidate(berandaProvider);
  }
}

final sessionProvider =
    AsyncNotifierProvider<SessionNotifier, SessionPhase>(SessionNotifier.new);

/// Satu titik status hari kerja pada Period Pulse Strip di Beranda.
class WorkdayTick {
  const WorkdayTick({
    required this.date,
    required this.status,
    required this.isToday,
    required this.isFuture,
  });

  final DateTime date;
  final PresenceStatus status;
  final bool isToday;
  final bool isFuture;
}

/// Data lengkap untuk satu periode tertentu (Periode 1 sampai 6).
class PeriodSnapshot {
  const PeriodSnapshot({
    required this.period,
    required this.attendance,
    required this.logs,
    required this.stipend,
    required this.claim,
    required this.readiness,
    required this.workdayTicks,
  });

  final PeriodInfo period;
  final List<Attendance> attendance;
  final List<DailyLog> logs;
  final StipendBreakdown stipend;
  final ClaimSummary? claim;
  final ClaimsReadiness? readiness;
  final List<WorkdayTick> workdayTicks;
}

class BerandaState {
  const BerandaState({
    required this.view,
    required this.profile,
    required this.attendance,
    required this.logs,
    required this.holidays,
    required this.announcements,
    required this.readIds,
    required this.claim,
    required this.readiness,
    required this.stipend,
    required this.umk,
    required this.periodStart,
    required this.periodEnd,
    required this.periodIndex,
    required this.allPeriods,
    required this.todayWib,
    required this.workdayTicks,
    this.isRefreshing = false,
  });

  final BerandaViewData view;
  final Profile profile;
  final List<Attendance> attendance;
  final List<DailyLog> logs;
  final List<Holiday> holidays;
  final List<Announcement> announcements;
  final Set<int> readIds;
  final ClaimSummary? claim;
  final ClaimsReadiness? readiness;
  final StipendBreakdown stipend;
  final int? umk;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int periodIndex;
  final List<PeriodInfo> allPeriods;
  final DateTime todayWib;
  final List<WorkdayTick> workdayTicks;
  final bool isRefreshing;

  BerandaState copyWith({
    BerandaViewData? view,
    Set<int>? readIds,
    bool? isRefreshing,
  }) =>
      BerandaState(
        view: view ?? this.view,
        profile: profile,
        attendance: attendance,
        logs: logs,
        holidays: holidays,
        announcements: announcements,
        readIds: readIds ?? this.readIds,
        claim: claim,
        readiness: readiness,
        stipend: stipend,
        umk: umk,
        periodStart: periodStart,
        periodEnd: periodEnd,
        periodIndex: periodIndex,
        allPeriods: allPeriods,
        todayWib: todayWib,
        workdayTicks: workdayTicks,
        isRefreshing: isRefreshing ?? this.isRefreshing,
      );
}

class BerandaNotifier extends AsyncNotifier<BerandaState> {
  Duration _serverOffset = Duration.zero;

  @override
  Future<BerandaState> build() async {
    final loaded = await _load(force: false);
    await _pushWidget(loaded);
    await _syncReminderSchedule(loaded);
    await StatusChangeTracker.persistFromForeground(
      attendance: loaded.attendance,
      logs: loaded.logs,
      announcements: loaded.announcements,
    );
    return loaded;
  }

  /// Memperbarui data tanpa menghapus tampilan yang sudah ada di layar.
  /// Mengembalikan pesan galat bila gagal, null bila berhasil.
  Future<String?> refresh() async {
    final previous = state.value;
    if (previous != null) {
      state = AsyncData(previous.copyWith(isRefreshing: true));
    } else {
      state = const AsyncLoading();
    }
    try {
      final loaded = await _load(force: true);
      state = AsyncData(loaded);
      await _pushWidget(loaded);
      await _syncReminderSchedule(loaded);
      await StatusChangeTracker.persistFromForeground(
        attendance: loaded.attendance,
        logs: loaded.logs,
        announcements: loaded.announcements,
      );
      ref.invalidate(periodSnapshotProvider);
      return null;
    } catch (_) {
      if (previous != null) {
        state = AsyncData(previous.copyWith(isRefreshing: false));
      } else {
        state = AsyncError('Gagal memuat data magang.', StackTrace.current);
      }
      return 'Gagal menyinkronkan data. Menampilkan data terakhir.';
    }
  }

  /// Mendorong ulang tampilan widget secara lokal saat tema gelap/terang
  /// berubah, tanpa memicu muat ulang jaringan.
  Future<void> pushWidgetOnly() async {
    final current = state.value;
    if (current != null) {
      await _pushWidget(current);
    }
  }

  Future<void> markAnnouncementRead(int id) async {
    final ids = await ReadStore.instance.markRead(id);
    _applyReadIds(ids);
  }

  Future<void> markAllAnnouncementsRead() async {
    final current = state.value;
    if (current == null) return;
    final ids = await ReadStore.instance
        .markAllRead(current.announcements.map((a) => a.id));
    _applyReadIds(ids);
  }

  void _applyReadIds(Set<int> ids) {
    final current = state.value;
    if (current == null) return;
    final sorted = [...current.announcements]
      ..sort((a, b) => b.id.compareTo(a.id));
    final unreadCount =
        current.announcements.where((a) => !ids.contains(a.id)).length;
    final updatedView = current.view.copyWith(
      unreadAnnouncements: unreadCount,
      recentAnnouncements: sorted
          .take(3)
          .map(
            (item) => AnnouncementPreview(
              id: item.id,
              title: item.title,
              date: item.createdAt,
              unread: !ids.contains(item.id),
            ),
          )
          .toList(growable: false),
    );
    state = AsyncData(current.copyWith(readIds: ids, view: updatedView));
  }

  DateTime get serverNowWib =>
      toWibWallClock(DateTime.now().toUtc().add(_serverOffset));

  Future<BerandaState> _load({required bool force}) async {
    final services = await ref.read(appServicesProvider.future);
    final monitor = services.monitor;

    // Ambil profil & waktu server lebih dulu agar tanggal WIB akurat sejak
    // pemuatan pertama (termasuk pada perangkat WITA/WIT).
    final boot = await Future.wait([
      monitor.profile(force: force),
      monitor.serverTime(),
    ]);
    final profile = boot[0] as Profile;
    final serverUtc = boot[1] as DateTime;
    _serverOffset = serverUtc.difference(DateTime.now().toUtc());

    final nowWib = serverNowWib;
    final today = DateTime(nowWib.year, nowWib.month, nowWib.day);
    final start = profile.startDate ?? today;
    final end = profile.endDate ?? today;
    final allPeriods = PeriodCalculator.allPeriods(start, end);
    final currentIndex = PeriodCalculator.currentIndex(start, end, today);
    final currentPeriod = allPeriods[currentIndex - 1];

    final results = await Future.wait([
      monitor.home(force: force),
      monitor.dailyLogsForPeriod(
        participantId: profile.id,
        start: currentPeriod.start,
        end: currentPeriod.end,
        force: force,
      ),
      monitor.attendance(
        participantId: profile.id,
        start: currentPeriod.start,
        end: currentPeriod.end,
        force: force,
      ),
      monitor.announcements(force: force),
      monitor.holidaysForProfile(profile, force: force),
      ReadStore.instance.announcementIds(),
      monitor.paymentClaim(periodStart: currentPeriod.start, force: force),
      profile.batchId == null
          ? Future<ClaimsReadiness?>.value(null)
          : monitor.claimsReadiness(
              participantId: profile.id,
              scheduleId: profile.batchId!,
              periodStart: currentPeriod.start,
              force: force,
            ),
    ]);

    final home = results[0] as HomeStatus?;
    final logs = results[1] as List<DailyLog>;
    final attendance = results[2] as List<Attendance>;
    final announcements = results[3] as List<Announcement>;
    final holidays = results[4] as List<Holiday>;
    final readIds = results[5] as Set<int>;
    final claim = results[6] as ClaimSummary?;
    final readiness = results[7] as ClaimsReadiness?;

    final umkManual = await AppSettings.umkOverride();
    final umk = UmkDefaults.resolve(
      manual: umkManual,
      code: profile.regencyCode,
      provinceCode: profile.provinceCode,
      regencyName: profile.regencyName,
    );
    final offDays = WorkdayCalendar.parseOffDays(profile.offDays);
    final holidayDates = holidays
        .map((h) => DateTime(h.date.year, h.date.month, h.date.day))
        .toSet();

    final snapshot = buildPeriodSnapshot(
      period: currentPeriod,
      today: today,
      umk: umk,
      offWeekdays: offDays,
      holidayDates: holidayDates,
      attendance: attendance,
      logs: logs,
      claim: claim,
      readiness: readiness,
    );

    final todayKey = dateKey(today);
    final todayLog =
        logs.where((log) => dateKey(log.date) == todayKey).firstOrNull;
    final todayAtt =
        attendance.where((att) => dateKey(att.date) == todayKey).firstOrNull;
    final isTodayHoliday =
        home?.isHoliday == true || holidayDates.contains(today);
    final isTodayOff =
        home?.isScheduledOffDay == true || offDays.contains(today.weekday);

    final todayPresence = CalendarDay.resolvePresence(
      kind: todayAtt == null ? null : statusToKind(todayAtt.status),
      approvalStatus: todayAtt?.approvalStatus,
      logState: todayLog?.state,
      hasLog: todayLog != null,
      isHoliday: isTodayHoliday,
      isWeekend: isTodayOff,
      isPast: false,
    );
    final logbookStatus = _presenceToLogbookStatus(todayPresence);

    final midnightWib = wibMidnightAfter(nowWib);
    final needsCountdown = logbookStatus == LogbookStatus.empty ||
        logbookStatus == LogbookStatus.needAction;

    final sortedAnnouncements = [...announcements]
      ..sort((a, b) => b.id.compareTo(a.id));
    final breakdown = snapshot.stipend;
    final leaveUsed = breakdown.paidLeaveDays +
        breakdown.pendingPaidLeaveDays +
        breakdown.unpaidLeaveDays;

    final claimNotice = ClaimWindowNotice.evaluate(
      periodIndex: currentPeriod.index,
      claim: claim,
      readiness: readiness,
      nowUtc: serverUtc,
    );

    final view = BerandaViewData(
      name: profile.name,
      unit: profile.unitLabel,
      photoUrl: profile.photoUrl,
      todayWib: today,
      logbookStatus: logbookStatus,
      countdown: needsCountdown ? midnightWib.difference(nowWib) : null,
      leaveUsed: leaveUsed,
      leaveQuota: paidLeaveQuotaPerPeriod,
      umk: umk,
      regencyName: profile.regencyName,
      realized: breakdown.realized,
      pendingRealized: breakdown.pendingRealized,
      projection: breakdown.projection,
      presentDays: breakdown.presentDays,
      pendingDays: breakdown.pendingPayableDays,
      paidDays: breakdown.approvedPayableDays,
      approvedPercent: breakdown.approvedPercent,
      notReportedDays: breakdown.missingDays,
      workdaysElapsed: breakdown.workdaysElapsed,
      workdaysTotal: breakdown.workdaysInPeriod,
      periodIndex: currentPeriod.index,
      totalPeriods: allPeriods.length,
      periodStart: currentPeriod.start,
      periodEnd: currentPeriod.end,
      unreadAnnouncements:
          announcements.where((item) => !readIds.contains(item.id)).length,
      recentAnnouncements: sortedAnnouncements
          .take(3)
          .map(
            (item) => AnnouncementPreview(
              id: item.id,
              title: item.title,
              date: item.createdAt,
              unread: !readIds.contains(item.id),
            ),
          )
          .toList(growable: false),
      workdayTicks: snapshot.workdayTicks,
      claimNotice: claimNotice,
      syncedLabel: 'Diperbarui ${formatTime(nowWib)} WIB',
    );

    return BerandaState(
      view: view,
      profile: profile,
      attendance: attendance,
      logs: logs,
      holidays: holidays,
      announcements: announcements,
      readIds: readIds,
      claim: claim,
      readiness: readiness,
      stipend: breakdown,
      umk: umk,
      periodStart: currentPeriod.start,
      periodEnd: currentPeriod.end,
      periodIndex: currentPeriod.index,
      allPeriods: allPeriods,
      todayWib: today,
      workdayTicks: snapshot.workdayTicks,
    );
  }

  Future<void> _pushWidget(BerandaState current) async {
    final payload = WidgetPayload.build(
      profile: current.profile,
      home: current.view.logbookStatus == LogbookStatus.offDay
          ? const HomeStatus(date: null, isHoliday: true)
          : null,
      logs: current.logs,
      attendance: current.attendance,
      holidays: current.holidays,
      now: DateTime.now(),
      umkManual: await AppSettings.umkOverride(),
    );
    await HomeWidgetService.push(payload.toMap());
  }

  /// Menyelaraskan konteks pengingat dan jadwal alarm dengan hari libur &
  /// status logbook hari ini supaya alarm tidak pernah salah bunyi.
  Future<void> _syncReminderSchedule(BerandaState current) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if ((prefs.getString(backgroundWorkerErrorKey) ?? '').isNotEmpty) {
        await prefs.setString(backgroundWorkerErrorKey, '');
      }
      final hour = prefs.getInt(reminderHourKey) ?? 19;
      final minute = prefs.getInt(reminderMinuteKey) ?? 0;
      final fullScreen = await AppSettings.fullScreenAlarmEnabled();
      final offWeekdays =
          WorkdayCalendar.parseOffDays(current.profile.offDays);
      final holidayDates = current.holidays
          .map((h) => DateTime(h.date.year, h.date.month, h.date.day))
          .toSet();
      final status = current.view.logbookStatus;
      final doneOrOff = status != LogbookStatus.empty &&
          status != LogbookStatus.needAction;

      await persistReminderContext(
        todayWib: current.todayWib,
        todayDoneOrOff: doneOrOff,
        offWeekdays: offWeekdays,
        holidays: holidayDates,
      );
      if (doneOrOff) {
        await NotificationService.instance.cancelReminder();
      }
      await SyncScheduler.ensureScheduled(
        reminderHour: hour,
        reminderMinute: minute,
        forceReplace: doneOrOff,
        fullScreenAlarm: fullScreen,
        skipToday: doneOrOff,
        offWeekdays: offWeekdays,
        holidays: holidayDates,
      );
    } catch (_) {}
  }

  static LogbookStatus _presenceToLogbookStatus(PresenceStatus presence) =>
      switch (presence) {
        PresenceStatus.hadirDisetujui => LogbookStatus.approved,
        PresenceStatus.izinDisetujui => LogbookStatus.leave,
        PresenceStatus.tidakHadir => LogbookStatus.absent,
        PresenceStatus.kehadiranDitolak => LogbookStatus.rejected,
        PresenceStatus.perluTindakanAnda => LogbookStatus.needAction,
        PresenceStatus.menungguMentor => LogbookStatus.pending,
        PresenceStatus.hariLibur => LogbookStatus.offDay,
        PresenceStatus.belumDiisi => LogbookStatus.empty,
      };
}

/// Menghitung seluruh rincian kehadiran, uang saku, dan titik pulse untuk satu
/// periode (dipakai bersama oleh Beranda dan pemilih Periode 1–6).
PeriodSnapshot buildPeriodSnapshot({
  required PeriodInfo period,
  required DateTime today,
  required int? umk,
  required Set<int> offWeekdays,
  required Set<DateTime> holidayDates,
  required List<Attendance> attendance,
  required List<DailyLog> logs,
  required ClaimSummary? claim,
  required ClaimsReadiness? readiness,
}) {
  final logByDate = {for (final log in logs) dateKey(log.date): log};
  final attByDate = {for (final att in attendance) dateKey(att.date): att};

  final attendanceDays = attendance.map((item) {
    final log = logByDate[dateKey(item.date)];
    return AttendanceDay(
      date: item.date,
      kind: statusToKind(item.status),
      approved: isApprovedState(item.approvalStatus) ||
          isApprovedState(log?.state),
      rejected: isRejectedState(item.approvalStatus) ||
          isRejectedState(log?.state),
      needAction: isNeedActionState(item.approvalStatus) ||
          isNeedActionState(log?.state),
    );
  }).toList(growable: false);

  final breakdown = StipendCalculator.compute(
    umk: umk,
    periodStart: period.start,
    periodEnd: period.end,
    today: today,
    offWeekdays: offWeekdays,
    holidays: holidayDates,
    attendance: attendanceDays,
  );

  final workdays = WorkdayCalendar.workdays(
    start: period.start,
    end: period.end,
    offWeekdays: offWeekdays,
    holidays: holidayDates,
  );
  final cleanToday = DateTime(today.year, today.month, today.day);

  final ticks = workdays.map((day) {
    final key = dateKey(day);
    final att = attByDate[key];
    final log = logByDate[key];
    final isToday = day.year == cleanToday.year &&
        day.month == cleanToday.month &&
        day.day == cleanToday.day;
    final isFuture = day.isAfter(cleanToday);
    final status = CalendarDay.resolvePresence(
      kind: att == null ? null : statusToKind(att.status),
      approvalStatus: att?.approvalStatus,
      logState: log?.state,
      hasLog: log != null,
      isHoliday: false,
      isWeekend: false,
      isPast: day.isBefore(cleanToday),
    );
    return WorkdayTick(
      date: day,
      status: status,
      isToday: isToday,
      isFuture: isFuture,
    );
  }).toList(growable: false);

  return PeriodSnapshot(
    period: period,
    attendance: attendance,
    logs: logs,
    stipend: breakdown,
    claim: claim,
    readiness: readiness,
    workdayTicks: ticks,
  );
}

final berandaProvider =
    AsyncNotifierProvider<BerandaNotifier, BerandaState>(BerandaNotifier.new);

/// Memuat data Riwayat & Uang Saku untuk periode pilihan pengguna (Periode 1–6).
final periodSnapshotProvider =
    FutureProvider.family<PeriodSnapshot, int>((ref, periodIndex) async {
  final beranda = await ref.watch(berandaProvider.future);
  final clamped = periodIndex.clamp(1, beranda.allPeriods.length);
  final target = beranda.allPeriods[clamped - 1];

  // Periode berjalan langsung memakai data yang sudah dimuat Beranda.
  if (target.index == beranda.periodIndex) {
    return PeriodSnapshot(
      period: target,
      attendance: beranda.attendance,
      logs: beranda.logs,
      stipend: beranda.stipend,
      claim: beranda.claim,
      readiness: beranda.readiness,
      workdayTicks: beranda.workdayTicks,
    );
  }

  final services = await ref.read(appServicesProvider.future);
  final monitor = services.monitor;
  final profile = beranda.profile;

  final results = await Future.wait([
    monitor.attendance(
      participantId: profile.id,
      start: target.start,
      end: target.end,
    ),
    monitor.dailyLogsForPeriod(
      participantId: profile.id,
      start: target.start,
      end: target.end,
    ),
    monitor.paymentClaim(periodStart: target.start),
    profile.batchId == null
        ? Future<ClaimsReadiness?>.value(null)
        : monitor.claimsReadiness(
            participantId: profile.id,
            scheduleId: profile.batchId!,
            periodStart: target.start,
          ),
  ]);

  final attendance = results[0] as List<Attendance>;
  final logs = results[1] as List<DailyLog>;
  final claim = results[2] as ClaimSummary?;
  final readiness = results[3] as ClaimsReadiness?;
  final offDays = WorkdayCalendar.parseOffDays(profile.offDays);
  final holidayDates = beranda.holidays
      .map((h) => DateTime(h.date.year, h.date.month, h.date.day))
      .toSet();

  return buildPeriodSnapshot(
    period: target,
    today: beranda.todayWib,
    umk: beranda.umk,
    offWeekdays: offDays,
    holidayDates: holidayDates,
    attendance: attendance,
    logs: logs,
    claim: claim,
    readiness: readiness,
  );
});

/// Pemeriksaan pembaruan aplikasi otomatis saat peluncuran (maks 1x/3 jam).
final appUpdateProvider = FutureProvider<AppRelease?>((ref) async {
  final result = await AppUpdater.instance.check(manual: false);
  return result.available;
});

/// Mode tema aplikasi (Ikuti sistem / Terang / Gelap) yang disimpan lokal.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _loadSaved();
    return ThemeMode.system;
  }

  Future<void> _loadSaved() async {
    final saved = await AppSettings.themeMode();
    if (state != saved) {
      state = saved;
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await AppSettings.setThemeMode(mode);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

extension FirstOrNullX<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
