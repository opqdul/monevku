/// Logika murni: periode bulanan 21 sampai 20, hari kerja, status resmi
/// MagangHub, pengingat, dan estimasi uang saku.
library;

import 'umk_data.dart';

class PeriodInfo {
  const PeriodInfo({
    required this.index,
    required this.start,
    required this.end,
  });

  final int index;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }
}

class PeriodCalculator {
  const PeriodCalculator._();

  static DateTime _dayOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Daftar seluruh periode magang (umumnya Periode 1 sampai 6).
  static List<PeriodInfo> allPeriods(DateTime start, DateTime end) {
    final cleanStart = _dayOnly(start);
    final cleanEnd = _dayOnly(end);
    if (cleanEnd.isBefore(cleanStart)) {
      return [PeriodInfo(index: 1, start: cleanStart, end: cleanStart)];
    }
    final periods = <PeriodInfo>[];
    var index = 1;
    while (true) {
      final periodStart = _addMonths(cleanStart, index - 1);
      if (periodStart.isAfter(cleanEnd)) break;
      final rawEnd = _addMonths(cleanStart, index).subtract(const Duration(days: 1));
      final periodEnd = rawEnd.isAfter(cleanEnd) ? cleanEnd : rawEnd;
      periods.add(PeriodInfo(index: index, start: periodStart, end: periodEnd));
      index += 1;
      if (index > 24) break; // pengaman rentang tidak wajar
    }
    return periods;
  }

  static int totalPeriods(DateTime start, DateTime end) =>
      allPeriods(start, end).length;

  /// Indeks periode aktif (1-indexed), selalu terikat dalam 1..totalPeriods
  /// termasuk setelah magang selesai supaya rentang tanggal tidak pernah terbalik.
  static int currentIndex(DateTime start, DateTime end, DateTime today) {
    final periods = allPeriods(start, end);
    final day = _dayOnly(today);
    if (day.isBefore(periods.first.start)) return 1;
    for (final period in periods) {
      if (!day.isBefore(period.start) && !day.isAfter(period.end)) {
        return period.index;
      }
    }
    return periods.last.index;
  }

  static (DateTime, DateTime) periodAt(DateTime start, DateTime end, int index) {
    final periods = allPeriods(start, end);
    final clamped = index.clamp(1, periods.length);
    final chosen = periods[clamped - 1];
    return (chosen.start, chosen.end);
  }

  static (DateTime, DateTime) currentPeriod(
    DateTime start,
    DateTime end,
    DateTime today,
  ) {
    final index = currentIndex(start, end, today);
    return periodAt(start, end, index);
  }

  /// Bulan kalender (tanggal 1 tiap bulan) yang tercakup dalam rentang periode.
  /// Periode 21 Des – 20 Jan mengembalikan [2026-12-01, 2027-01-01].
  static List<DateTime> periodMonths(DateTime start, DateTime end) {
    final cleanStart = _dayOnly(start);
    final cleanEnd = _dayOnly(end);
    final months = <DateTime>[];
    var cursor = DateTime(cleanStart.year, cleanStart.month);
    final last = DateTime(cleanEnd.year, cleanEnd.month);
    while (!cursor.isAfter(last)) {
      months.add(cursor);
      cursor = DateTime(cursor.year, cursor.month + 1);
    }
    return months;
  }

  static DateTime _addMonths(DateTime date, int months) {
    final monthIndex = date.month - 1 + months;
    final year = date.year + (monthIndex ~/ 12);
    final month = (monthIndex % 12) + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = date.day > lastDay ? lastDay : date.day;
    return DateTime(year, month, day);
  }
}

class WorkdayCalendar {
  const WorkdayCalendar._();

  static List<DateTime> workdays({
    required DateTime start,
    required DateTime end,
    required Set<int> offWeekdays,
    required Set<DateTime> holidays,
  }) {
    final normalizedHolidays = holidays
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet();
    final result = <DateTime>[];
    var day = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!day.isAfter(last)) {
      if (!offWeekdays.contains(day.weekday) &&
          !normalizedHolidays.contains(day)) {
        result.add(day);
      }
      day = day.add(const Duration(days: 1));
    }
    return result;
  }

  /// Mencari hari kerja berikutnya mulai dari [from] (inklusif bila
  /// [includeFrom] true) agar pengingat alarm tidak pernah berbunyi pada akhir
  /// pekan atau hari libur nasional.
  static DateTime nextWorkday({
    required DateTime from,
    required Set<int> offWeekdays,
    required Set<DateTime> holidays,
    bool includeFrom = true,
  }) {
    final normalizedHolidays = holidays
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet();
    var cursor = DateTime(from.year, from.month, from.day);
    if (!includeFrom) cursor = cursor.add(const Duration(days: 1));
    for (var i = 0; i < 60; i++) {
      if (!offWeekdays.contains(cursor.weekday) &&
          !normalizedHolidays.contains(cursor)) {
        return cursor;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return cursor;
  }

  static Set<int> parseOffDays(List<String> names) {
    const map = {
      'MONDAY': DateTime.monday,
      'TUESDAY': DateTime.tuesday,
      'WEDNESDAY': DateTime.wednesday,
      'THURSDAY': DateTime.thursday,
      'FRIDAY': DateTime.friday,
      'SATURDAY': DateTime.saturday,
      'SUNDAY': DateTime.sunday,
    };
    return names
        .map((name) => map[name.trim().toUpperCase()])
        .whereType<int>()
        .toSet();
  }
}

enum DayKind { present, leave, absent, unknown }

class AttendanceDay {
  const AttendanceDay({
    required this.date,
    required this.kind,
    this.approved = true,
    this.rejected = false,
    this.needAction = false,
  });

  final DateTime date;
  final DayKind kind;
  final bool approved;
  final bool rejected;
  final bool needAction;
}

const paidLeaveQuotaPerPeriod = 3;

class StipendBreakdown {
  const StipendBreakdown({
    required this.dailyRate,
    required this.workdaysInPeriod,
    required this.workdaysElapsed,
    required this.presentDays,
    this.pendingPresentDays = 0,
    required this.paidLeaveDays,
    this.pendingPaidLeaveDays = 0,
    required this.unpaidLeaveDays,
    required this.absentDays,
    this.rejectedDays = 0,
    this.missingDays = 0,
    required this.realized,
    this.pendingRealized = 0,
    required this.projection,
  });

  final int dailyRate;
  final int workdaysInPeriod;
  final int workdaysElapsed;

  /// Hadir yang sudah disetujui mentor (dibayar).
  final int presentDays;

  /// Hadir yang masih menunggu review atau revisi mentor.
  final int pendingPresentDays;

  /// Izin disetujui dalam kuota 3 hari (dibayar).
  final int paidLeaveDays;

  /// Izin menunggu review yang masih masuk sisa kuota 3 hari.
  final int pendingPaidLeaveDays;

  /// Izin di luar kuota 3 hari (tidak dibayar).
  final int unpaidLeaveDays;

  /// Tidak hadir tanpa keterangan (eksplisit `ABSENT`, tidak dibayar).
  final int absentDays;

  /// Kehadiran ditolak mentor (tidak dibayar).
  final int rejectedDays;

  /// Hari kerja yang sudah terlewat tanpa catatan kehadiran (tidak dibayar).
  final int missingDays;

  /// Realisasi rupiah dari hari yang sudah **disetujui** (`FLOOR_TO_RUPIAH`).
  final int realized;

  /// Tambahan rupiah potensial dari hari yang masih **menunggu review**.
  final int pendingRealized;

  /// Proyeksi maksimal akhir periode setelah dikurangi hari tidak dibayar
  /// (alpa, ditolak, tanpa catatan di hari lalu, izin di luar kuota).
  final int projection;

  int get approvedPayableDays => presentDays + paidLeaveDays;
  int get pendingPayableDays => pendingPresentDays + pendingPaidLeaveDays;
  int get totalPayableDays => approvedPayableDays + pendingPayableDays;
  int get totalRealizedWithPending => realized + pendingRealized;
  int get unpaidLostDays =>
      absentDays + rejectedDays + missingDays + unpaidLeaveDays;

  /// Persentase dibayar resmi MagangHub (selalu dibulatkan ke bawah / floor).
  int get approvedPercent =>
      workdaysInPeriod <= 0 ? 0 : (approvedPayableDays * 100) ~/ workdaysInPeriod;

  int get elapsedPercent =>
      workdaysInPeriod <= 0 ? 0 : (workdaysElapsed * 100) ~/ workdaysInPeriod;
}

class StipendCalculator {
  const StipendCalculator._();

  static StipendBreakdown compute({
    required int? umk,
    required DateTime periodStart,
    required DateTime periodEnd,
    required DateTime today,
    required Set<int> offWeekdays,
    required Set<DateTime> holidays,
    required List<AttendanceDay> attendance,
  }) {
    final workdays = WorkdayCalendar.workdays(
      start: periodStart,
      end: periodEnd,
      offWeekdays: offWeekdays,
      holidays: holidays,
    );
    final total = workdays.length;
    if (total == 0) {
      return const StipendBreakdown(
        dailyRate: 0,
        workdaysInPeriod: 0,
        workdaysElapsed: 0,
        presentDays: 0,
        paidLeaveDays: 0,
        unpaidLeaveDays: 0,
        absentDays: 0,
        realized: 0,
        projection: 0,
      );
    }

    final cleanToday = DateTime(today.year, today.month, today.day);
    final byDate = {
      for (final day in attendance) dateKey(day.date): day,
    };

    var approvedPresent = 0;
    var pendingPresent = 0;
    var approvedLeave = 0;
    var pendingLeave = 0;
    var unpaidLeave = 0;
    var absent = 0;
    var rejected = 0;
    var missingPast = 0;
    var elapsed = 0;

    // Kuota 3 hari izin dibayar dihitung dulu dari izin yang sudah disetujui,
    // lalu sisa kuota dipakai untuk menaksir izin yang masih menunggu review.
    for (final day in workdays) {
      final isElapsed = !day.isAfter(cleanToday);
      final isStrictlyPast = day.isBefore(cleanToday);
      if (isElapsed) elapsed += 1;

      final record = byDate[dateKey(day)];
      if (record == null) {
        if (isStrictlyPast) missingPast += 1;
        continue;
      }

      if (record.rejected) {
        rejected += 1;
        continue;
      }

      switch (record.kind) {
        case DayKind.present:
          if (record.approved && !record.needAction) {
            approvedPresent += 1;
          } else {
            pendingPresent += 1;
          }
        case DayKind.leave:
          if (record.approved && !record.needAction) {
            approvedLeave += 1;
          } else {
            pendingLeave += 1;
          }
        case DayKind.absent:
          absent += 1;
        case DayKind.unknown:
          if (isStrictlyPast) {
            missingPast += 1;
          }
      }
    }

    final paidLeave = approvedLeave.clamp(0, paidLeaveQuotaPerPeriod);
    final remainingLeaveQuota = paidLeaveQuotaPerPeriod - paidLeave;
    final pendingPaidLeave = pendingLeave.clamp(0, remainingLeaveQuota);
    unpaidLeave = (approvedLeave - paidLeave) + (pendingLeave - pendingPaidLeave);

    final approvedPayable = approvedPresent + paidLeave;
    final totalPayable = approvedPayable + pendingPresent + pendingPaidLeave;
    final lostDays = absent + rejected + missingPast + unpaidLeave;
    final maxAchievable = (total - lostDays).clamp(0, total);

    final approvedRupiah = umk == null ? 0 : (umk * approvedPayable) ~/ total;
    final totalWithPendingRupiah =
        umk == null ? 0 : (umk * totalPayable) ~/ total;
    final pendingRupiah =
        (totalWithPendingRupiah - approvedRupiah).clamp(0, umk ?? 0);
    final projectionRupiah = umk == null ? 0 : (umk * maxAchievable) ~/ total;

    return StipendBreakdown(
      dailyRate: umk == null ? 0 : umk ~/ total,
      workdaysInPeriod: total,
      workdaysElapsed: elapsed,
      presentDays: approvedPresent,
      pendingPresentDays: pendingPresent,
      paidLeaveDays: paidLeave,
      pendingPaidLeaveDays: pendingPaidLeave,
      unpaidLeaveDays: unpaidLeave,
      absentDays: absent,
      rejectedDays: rejected,
      missingDays: missingPast,
      realized: approvedRupiah,
      pendingRealized: pendingRupiah,
      projection: projectionRupiah,
    );
  }
}

class UmkDefaults {
  const UmkDefaults._();

  static const kotaBogorCode = '3271';
  static const kotaBogorAmount = 5437203;

  /// Mencari acuan bawaan: UMK kota/kabupaten lebih dulu, lalu UMP provinsi
  /// (dari kode provinsi maupun dua digit awal kode wilayah), terakhir menebak
  /// dari nama wilayah kalau kode wilayahnya tidak dikirim API.
  static UmkArea? lookup({
    String? code,
    String? provinceCode,
    String? regencyName,
  }) {
    final clean = code?.trim() ?? '';
    if (clean.isNotEmpty) {
      final regency = regencyMinimumWages[clean];
      if (regency != null) return regency;
    }

    final province =
        clean.length >= 2 ? provinceMinimumWages[clean.substring(0, 2)] : null;
    if (province != null) return province;

    final provinceFromCode = provinceCode?.trim() ?? '';
    if (provinceFromCode.length >= 2) {
      final fallback = provinceMinimumWages[provinceFromCode.substring(0, 2)];
      if (fallback != null) return fallback;
    }

    final name = regencyName?.toLowerCase() ?? '';
    if (name.isNotEmpty) {
      for (final entry in areaNameKeywords.entries) {
        if (name.contains(entry.key)) {
          return lookup(code: entry.value);
        }
      }
    }
    return null;
  }

  /// Acuan yang dipakai: isian manual pengguna lebih diutamakan daripada
  /// bawaan wilayah.
  static int? resolve({
    int? manual,
    String? code,
    String? provinceCode,
    String? regencyName,
  }) =>
      manual != null && manual > 0
          ? manual
          : lookup(
              code: code,
              provinceCode: provinceCode,
              regencyName: regencyName,
            )?.amount;

  /// Keterangan asal acuan, dipakai di halaman Akun.
  static String? sourceLabel({
    int? manual,
    String? code,
    String? provinceCode,
    String? regencyName,
  }) {
    if (manual != null && manual > 0) return 'Diisi manual';
    final area = lookup(
      code: code,
      provinceCode: provinceCode,
      regencyName: regencyName,
    );
    return area == null ? null : '${area.name} $umkDataYear';
  }

  /// Upah minimum ditetapkan ulang setiap awal tahun, jadi tabel bawaan perlu
  /// ditandai kedaluwarsa supaya pengguna tahu kapan harus memastikan sendiri.
  static bool isStale(DateTime now) => now.year > umkDataYear;
}

/// Pemberitahuan sesi berakhir dikirim paling banyak sekali sehari.
bool shouldNotifySessionExpired({
  required String? lastNoticeDate,
  required String todayKey,
}) =>
    lastNoticeDate != todayKey;

DayKind statusToKind(String? status) {
  switch (status?.trim().toUpperCase()) {
    case 'PRESENT':
    case 'HADIR':
    case 'HADIR_KERJA':
    case 'IN_OFFICE':
    case 'WFO':
    case 'WFH':
      return DayKind.present;
    case 'LEAVE':
    case 'ON_LEAVE':
    case 'ONLEAVE':
    case 'PERMISSION':
    case 'IZIN':
    case 'SICK':
    case 'SAKIT':
    case 'CUTI':
    case 'DISPENSATION':
    case 'DISPENSASI':
      return DayKind.leave;
    case 'ABSENT':
    case 'ALPA':
    case 'ALPHA':
    case 'TIDAK_HADIR':
      return DayKind.absent;
    default:
      return DayKind.unknown;
  }
}

bool isNeedActionState(String? state) {
  switch (state?.trim().toUpperCase()) {
    case 'REVISION':
    case 'REVISI':
    case 'NEED_ACTION':
    case 'ACTION_REQUIRED':
    case 'PERLU_TINDAKAN':
    case 'RETURNED':
      return true;
    default:
      return false;
  }
}

bool isRejectedState(String? state) {
  switch (state?.trim().toUpperCase()) {
    case 'REJECTED':
    case 'DITOLAK':
      return true;
    default:
      return false;
  }
}

bool isApprovedState(String? state) {
  switch (state?.trim().toUpperCase()) {
    case 'APPROVED':
    case 'DISETUJUI':
      return true;
    default:
      return false;
  }
}

bool isPendingState(String? state) {
  switch (state?.trim().toUpperCase()) {
    case 'PENDING':
    case 'WAITING_MENTOR':
    case 'SUBMITTED':
    case 'MENUNGGU':
      return true;
    default:
      return false;
  }
}

/// Kunci tanggal dalam bentuk 2026-09-24, dipakai untuk membandingkan hari.
String dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// 8 Status Kehadiran Resmi MagangHub:
/// 1. Hadir disetujui (✔)
/// 2. Izin disetujui (—)
/// 3. Tidak Hadir (●) — hanya untuk status eksplisit `ABSENT`
/// 4. Kehadiran Ditolak (✖)
/// 5. Perlu Tindakan Anda (▲)
/// 6. Menunggu Tindakan Mentor (◆)
/// 7. Belum Diisi (○) — hari kerja tanpa catatan (lalu, hari ini, maupun mendatang)
/// 8. Hari Libur (■) — libur nasional/daerah sesuai wilayah atau jadwal libur posisi
enum PresenceStatus {
  hadirDisetujui,
  izinDisetujui,
  tidakHadir,
  kehadiranDitolak,
  perluTindakanAnda,
  menungguMentor,
  belumDiisi,
  hariLibur;

  String get label => switch (this) {
        PresenceStatus.hadirDisetujui => 'Hadir disetujui',
        PresenceStatus.izinDisetujui => 'Izin disetujui',
        PresenceStatus.tidakHadir => 'Tidak Hadir',
        PresenceStatus.kehadiranDitolak => 'Kehadiran Ditolak',
        PresenceStatus.perluTindakanAnda => 'Perlu Tindakan Anda',
        PresenceStatus.menungguMentor => 'Menunggu Tindakan Mentor',
        PresenceStatus.belumDiisi => 'Belum Diisi',
        PresenceStatus.hariLibur => 'Hari Libur',
      };

  String get symbol => switch (this) {
        PresenceStatus.hadirDisetujui => '✔',
        PresenceStatus.izinDisetujui => '—',
        PresenceStatus.tidakHadir => '●',
        PresenceStatus.kehadiranDitolak => '✖',
        PresenceStatus.perluTindakanAnda => '▲',
        PresenceStatus.menungguMentor => '◆',
        PresenceStatus.belumDiisi => '○',
        PresenceStatus.hariLibur => '■',
      };
}

class CalendarDay {
  const CalendarDay._();

  /// Menentukan satu dari 8 status resmi MagangHub sesuai perilaku situs resmi.
  ///
  /// Aturan penting dari MagangHub resmi:
  /// - `Tidak Hadir` (●) hanya untuk catatan eksplisit `status == ABSENT`.
  /// - Hari kerja tanpa catatan (baik masa lalu, hari ini, maupun masa depan)
  ///   tampil sebagai `Belum Diisi` (○) di kalender.
  static PresenceStatus resolvePresence({
    required DayKind? kind,
    String? approvalStatus,
    String? logState,
    required bool hasLog,
    required bool isHoliday,
    required bool isWeekend,
    required bool isPast,
  }) {
    // 1. Perlu Tindakan Anda (revisi / tindakan peserta)
    if (isNeedActionState(approvalStatus) || isNeedActionState(logState)) {
      return PresenceStatus.perluTindakanAnda;
    }

    // 2. Kehadiran Ditolak
    if (isRejectedState(approvalStatus) || isRejectedState(logState)) {
      return PresenceStatus.kehadiranDitolak;
    }

    // 3. Tidak Hadir eksplisit (langsung tercatat, tidak menunggu persetujuan mentor)
    if (kind == DayKind.absent) {
      return PresenceStatus.tidakHadir;
    }

    // 4. Menunggu Tindakan Mentor
    if (isPendingState(approvalStatus) || isPendingState(logState)) {
      return PresenceStatus.menungguMentor;
    }

    // 5. Hari libur atau jadwal libur posisi tanpa catatan kehadiran/laporan
    if (kind == null && !hasLog && (isHoliday || isWeekend)) {
      return PresenceStatus.hariLibur;
    }

    // 6. Sudah disetujui
    if (isApprovedState(approvalStatus) || isApprovedState(logState)) {
      if (kind == DayKind.leave) return PresenceStatus.izinDisetujui;
      return PresenceStatus.hadirDisetujui;
    }

    // 7. Ada laporan atau kehadiran namun persetujuan belum jelas
    if (hasLog ||
        kind == DayKind.present ||
        kind == DayKind.leave ||
        kind == DayKind.unknown) {
      return PresenceStatus.menungguMentor;
    }

    // 8. Hari kerja tanpa catatan (baik hari lalu, hari ini, maupun mendatang)
    return PresenceStatus.belumDiisi;
  }
}

/// Alasan pengingat logbook dikirim atau tidak.
enum ReminderDecision { send, tooEarly, alreadyReminded, offDay, alreadyFilled }

class LogbookReminder {
  const LogbookReminder._();

  static int minutesOf(DateTime time) => time.hour * 60 + time.minute;

  static ReminderDecision decide({
    required int nowMinutes,
    required int reminderMinutes,
    required bool alreadyRemindedToday,
    required bool offDay,
    required bool hasLogToday,
  }) {
    if (nowMinutes < reminderMinutes) return ReminderDecision.tooEarly;
    if (alreadyRemindedToday) return ReminderDecision.alreadyReminded;
    if (offDay) return ReminderDecision.offDay;
    if (hasLogToday) return ReminderDecision.alreadyFilled;
    return ReminderDecision.send;
  }
}

/// Rencana pengingat untuk satu kali pemeriksaan latar.
class ReminderPlan {
  const ReminderPlan({
    required this.notify,
    required this.cancelToday,
    required this.reschedule,
  });

  final bool notify;
  final bool cancelToday;
  final bool reschedule;

  static ReminderPlan decide({
    required int nowMinutes,
    required int reminderMinutes,
    required bool hasLog,
    required bool offDay,
    required bool alreadyNotified,
  }) {
    final reminderTimePassed = nowMinutes >= reminderMinutes;

    if (hasLog || offDay) {
      return ReminderPlan(
        notify: false,
        cancelToday: true,
        reschedule: reminderTimePassed,
      );
    }

    if (!reminderTimePassed) {
      return const ReminderPlan(
        notify: false,
        cancelToday: false,
        reschedule: true,
      );
    }

    return ReminderPlan(
      notify: !alreadyNotified,
      cancelToday: false,
      reschedule: true,
    );
  }
}
