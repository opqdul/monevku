import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/calc.dart';
import 'core/formatters.dart';
import 'data/api/monev_api.dart';
import 'data/local/app_settings.dart';
import 'data/auth/auth_repository.dart';
import 'data/cache/cache_store.dart';
import 'data/local/read_store.dart';
import 'data/models.dart';
import 'data/monitor_repository.dart';
import 'ui/pages/beranda_page.dart';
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
  // Sesi yang putus di tengah pemakaian dipulihkan diam-diam lewat login ulang.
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
      // Sesi berakhir sendiri: coba masuk lagi memakai kredensial tersimpan
      // supaya pengguna tidak perlu mengetik ulang.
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

  /// Login langsung lewat API. Mengembalikan true kalau sesi berhasil dibuat.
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
    state = const AsyncData(SessionPhase.loggedOut);
    ref.invalidate(berandaProvider);
  }

  Future<void> logoutKeepingCredentials() async {
    final services = await ref.read(appServicesProvider.future);
    await services.auth.logoutKeepCredentials();
    await services.cache.clear();
    state = const AsyncData(SessionPhase.loggedOut);
    ref.invalidate(berandaProvider);
  }
}

final sessionProvider =
    AsyncNotifierProvider<SessionNotifier, SessionPhase>(SessionNotifier.new);

class BerandaState {
  const BerandaState({
    required this.view,
    required this.profile,
    required this.attendance,
    required this.logs,
    required this.holidays,
    required this.announcements,
    required this.readIds,
    required this.readiness,
    required this.stipend,
    required this.umk,
    required this.periodStart,
    required this.periodEnd,
    required this.periodIndex,
  });

  final BerandaViewData view;
  final Profile profile;
  final List<Attendance> attendance;
  final List<DailyLog> logs;
  final List<Holiday> holidays;
  final List<Announcement> announcements;
  final Set<int> readIds;
  final ClaimsReadiness? readiness;

  /// Hitungan periode selalu ada. Angka uangnya bernilai nol selama acuan UMK
  /// belum diatur, tetapi jumlah hari kerja tetap terisi.
  final StipendBreakdown stipend;
  final int? umk;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int periodIndex;

  BerandaState copyWith({Set<int>? readIds}) => BerandaState(
        view: view,
        profile: profile,
        attendance: attendance,
        logs: logs,
        holidays: holidays,
        announcements: announcements,
        readIds: readIds ?? this.readIds,
        readiness: readiness,
        stipend: stipend,
        umk: umk,
        periodStart: periodStart,
        periodEnd: periodEnd,
        periodIndex: periodIndex,
      );
}

class BerandaNotifier extends AsyncNotifier<BerandaState> {
  Duration? _serverOffset;

  @override
  Future<BerandaState> build() async {
    final loaded = await _load(force: false);
    await _pushWidget(loaded);
    return loaded;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(() => _load(force: true));
    state = next;
    final value = next.value;
    if (value != null) await _pushWidget(value);
  }

  Future<void> markAnnouncementRead(int id) async {
    final ids = await ReadStore.instance.markRead(id);
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(readIds: ids));
    }
  }

  DateTime get serverNow =>
      DateTime.now().add(_serverOffset ?? Duration.zero);

  Future<BerandaState> _load({required bool force}) async {
    final services = await ref.read(appServicesProvider.future);
    final monitor = services.monitor;

    final profile = await monitor.profile(force: force);
    final period = _resolvePeriod(profile);
    final today = serverNow;

    final results = await Future.wait([
      monitor.home(force: force),
      monitor.dailyLogs(
        participantId: profile.id,
        month: DateTime(today.year, today.month),
        force: force,
      ),
      monitor.attendance(
        participantId: profile.id,
        start: period.$1,
        end: period.$2,
        force: force,
      ),
      monitor.announcements(force: force),
      monitor.holidays(force: force),
      monitor.serverTime(),
      _readIds(),
    ]);

    final home = results[0] as HomeStatus?;
    final logs = results[1] as List<DailyLog>;
    final attendance = results[2] as List<Attendance>;
    final announcements = results[3] as List<Announcement>;
    final holidays = results[4] as List<Holiday>;
    final serverTime = results[5] as DateTime;
    final readIds = results[6] as Set<int>;

    _serverOffset = serverTime.difference(DateTime.now().toUtc());

    final umkManual = await AppSettings.umkOverride();
    final umk = UmkDefaults.resolve(
      manual: umkManual,
      code: profile.regencyCode,
      provinceCode: profile.provinceCode,
      regencyName: profile.regencyName,
    );
    final offDays = WorkdayCalendar.parseOffDays(profile.offDays);
    final holidayDates = holidays
        .map((holiday) => DateTime(holiday.date.year, holiday.date.month, holiday.date.day))
        .toSet();
    final attendanceDays = attendance
        .map((item) => AttendanceDay(
              date: item.date,
              kind: statusToKind(item.status),
              approved: item.approvalStatus?.toUpperCase() == 'APPROVED',
            ))
        .toList(growable: false);

    final todayKey = _dateKey(today);
    final todayLog = logs.where((log) => _dateKey(log.date) == todayKey).firstOrNull;

    final breakdown = StipendCalculator.compute(
      umk: umk,
      periodStart: period.$1,
      periodEnd: period.$2,
      today: today,
      offWeekdays: offDays,
      holidays: holidayDates,
      attendance: attendanceDays,
    );

    final leaveUsed = attendanceDays
        .where((day) => !day.date.isAfter(today) && day.kind == DayKind.leave)
        .length;

    final todayAtt = attendance.where((att) => _dateKey(att.date) == todayKey).firstOrNull;
    final status = _statusOf(home: home, log: todayLog, attendance: todayAtt);
    final midnight = DateTime(today.year, today.month, today.day)
        .add(const Duration(days: 1));

    final sortedAnnouncements = [...announcements]..sort((a, b) => b.id.compareTo(a.id));
    final notReported = (breakdown.workdaysElapsed -
            breakdown.presentDays -
            breakdown.paidLeaveDays -
            breakdown.unpaidLeaveDays -
            breakdown.absentDays)
        .clamp(0, 999);
    final paidDays = breakdown.presentDays + breakdown.paidLeaveDays;

    // Klaim kesiapan pengajuan uang saku dinilai dari periode berjalan.
    final readiness = profile.batchId == null
        ? null
        : await monitor.claimsReadiness(
            participantId: profile.id,
            scheduleId: profile.batchId!,
            periodStart: period.$1,
            force: force,
          );

    final view = BerandaViewData(
      name: profile.name,
      unit: [profile.company, profile.jobRole]
          .whereType<String>()
          .where((part) => part.isNotEmpty)
          .join(', '),
      photoUrl: profile.photoUrl,
      logbookStatus: status,
      countdown: status == LogbookStatus.empty || status == LogbookStatus.pending
          ? midnight.difference(today)
          : null,
      leaveUsed: leaveUsed,
      leaveQuota: paidLeaveQuotaPerPeriod,
      umk: umk,
      regencyName: profile.regencyName,
      realized: breakdown.realized,
      projection: breakdown.projection,
      presentDays: breakdown.presentDays,
      paidDays: paidDays,
      notReportedDays: notReported,
      workdaysElapsed: breakdown.workdaysElapsed,
      workdaysTotal: breakdown.workdaysInPeriod,
      periodIndex: period.$3,
      periodStart: period.$1,
      periodEnd: period.$2,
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
      syncedLabel: 'Diperbarui ${formatTime(today)}',
    );

    return BerandaState(
      view: view,
      profile: profile,
      attendance: attendance,
      logs: logs,
      holidays: holidays,
      announcements: announcements,
      readIds: readIds,
      readiness: readiness,
      stipend: breakdown,
      umk: umk,
      periodStart: period.$1,
      periodEnd: period.$2,
      periodIndex: period.$3,
    );
  }

  /// Menyimpan data ringkas ke widget layar utama.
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

  Future<Set<int>> _readIds() => ReadStore.instance.announcementIds();

  LogbookStatus _statusOf({HomeStatus? home, DailyLog? log, Attendance? attendance}) {
    if (home?.isHoliday == true || home?.isScheduledOffDay == true) {
      return LogbookStatus.offDay;
    }
    if (log == null && attendance == null) return LogbookStatus.empty;

    final normLog = log?.state.trim().toUpperCase();
    final normAppr = attendance?.approvalStatus?.trim().toUpperCase();

    if (_isNeedAction(normLog) || _isNeedAction(normAppr)) {
      return LogbookStatus.needAction;
    }
    if (normLog == 'REJECTED' ||
        normLog == 'DITOLAK' ||
        normAppr == 'REJECTED' ||
        normAppr == 'DITOLAK') {
      return LogbookStatus.rejected;
    }
    if (normLog == 'APPROVED' ||
        normLog == 'DISETUJUI' ||
        normAppr == 'APPROVED' ||
        normAppr == 'DISETUJUI') {
      return LogbookStatus.approved;
    }
    return LogbookStatus.pending;
  }

  static bool _isNeedAction(String? state) =>
      state == 'REVISION' ||
      state == 'REVISI' ||
      state == 'NEED_ACTION' ||
      state == 'ACTION_REQUIRED' ||
      state == 'PERLU_TINDAKAN';

  (DateTime, DateTime, int) _resolvePeriod(Profile profile) {
    final start = profile.startDate ?? serverNow;
    final end = profile.endDate ?? serverNow;
    final period = PeriodCalculator.currentPeriod(start, end, serverNow);
    final index = PeriodCalculator.currentIndex(start, end, serverNow);
    return (period.$1, period.$2, index);
  }

  static String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

final berandaProvider =
    AsyncNotifierProvider<BerandaNotifier, BerandaState>(BerandaNotifier.new);

extension FirstOrNullX<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
