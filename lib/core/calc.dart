/// Logika murni: periode bulanan 21 sampai 20, hari kerja, dan estimasi uang saku.
library;

import 'umk_data.dart';

class PeriodCalculator {
  const PeriodCalculator._();

  static int currentIndex(DateTime start, DateTime end, DateTime today) {
    if (today.isBefore(start)) return 1;
    var index = 1;
    var cursor = start;
    while (cursor.isBefore(today) && !cursor.isAfter(end)) {
      final next = _addMonths(start, index);
      if (!today.isBefore(next)) {
        index += 1;
        cursor = next;
      } else {
        break;
      }
    }
    return index;
  }

  static (DateTime, DateTime) periodAt(DateTime start, DateTime end, int index) {
    final periodStart = _addMonths(start, index - 1);
    final rawEnd = _addMonths(start, index).subtract(const Duration(days: 1));
    final periodEnd = rawEnd.isAfter(end) ? end : rawEnd;
    return (periodStart, periodEnd);
  }

  static (DateTime, DateTime) currentPeriod(DateTime start, DateTime end, DateTime today) {
    final index = currentIndex(start, end, today);
    return periodAt(start, end, index);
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
    final result = <DateTime>[];
    var day = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!day.isAfter(last)) {
      if (!offWeekdays.contains(day.weekday) && !holidays.contains(day)) {
        result.add(day);
      }
      day = day.add(const Duration(days: 1));
    }
    return result;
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
    this.approved = false,
  });

  final DateTime date;
  final DayKind kind;
  final bool approved;
}

const paidLeaveQuotaPerPeriod = 3;

class StipendBreakdown {
  const StipendBreakdown({
    required this.dailyRate,
    required this.workdaysInPeriod,
    required this.workdaysElapsed,
    required this.presentDays,
    required this.paidLeaveDays,
    required this.unpaidLeaveDays,
    required this.absentDays,
    required this.realized,
    required this.projection,
  });

  final int dailyRate;
  final int workdaysInPeriod;
  final int workdaysElapsed;
  final int presentDays;
  final int paidLeaveDays;
  final int unpaidLeaveDays;
  final int absentDays;
  final int realized;
  final int projection;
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

    final byDate = {
      for (final day in attendance) _dateKey(day.date): day,
    };

    var present = 0;
    var paidLeave = 0;
    var unpaidLeave = 0;
    var absent = 0;
    var paidDaysElapsed = 0;
    var elapsed = 0;

    for (final day in workdays) {
      final isElapsed = !day.isAfter(today);
      if (isElapsed) elapsed += 1;
      final record = byDate[_dateKey(day)];
      switch (record?.kind) {
        case DayKind.present:
          present += 1;
          if (isElapsed) paidDaysElapsed += 1;
        case DayKind.leave:
          if (paidLeave < paidLeaveQuotaPerPeriod) {
            paidLeave += 1;
            if (isElapsed) paidDaysElapsed += 1;
          } else {
            unpaidLeave += 1;
          }
        case DayKind.absent:
          absent += 1;
        default:
          break;
      }
    }

    // Hitungan hari tetap dihitung walau acuan UMK belum diketahui, supaya
    // kehadiran dan progres periode tidak ikut menjadi nol.
    return StipendBreakdown(
      dailyRate: umk == null ? 0 : umk ~/ total,
      workdaysInPeriod: total,
      workdaysElapsed: elapsed,
      presentDays: present,
      paidLeaveDays: paidLeave,
      unpaidLeaveDays: unpaidLeave,
      absentDays: absent,
      realized: umk == null ? 0 : umk * paidDaysElapsed ~/ total,
      projection: umk ?? 0,
    );
  }

  static String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class UmkDefaults {
  const UmkDefaults._();

  static const kotaBogorCode = '3271';
  static const kotaBogorAmount = 5437203;

  /// Mencari acuan bawaan: UMK kota/kabupaten lebih dulu, lalu UMP provinsi
  /// (dari kode provinsi maupun dua digit awal kode wilayah), terakhir menebak
  /// dari nama wilayah kalau kode wilayahnya tidak dikirim API.
  static UmkArea? lookup({String? code, String? provinceCode, String? regencyName}) {
    final clean = code?.trim() ?? '';
    if (clean.isNotEmpty) {
      final regency = regencyMinimumWages[clean];
      if (regency != null) return regency;
    }

    final province = clean.length >= 2
        ? provinceMinimumWages[clean.substring(0, 2)]
        : null;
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
          : lookup(code: code, provinceCode: provinceCode, regencyName: regencyName)
              ?.amount;

  /// Keterangan asal acuan, dipakai di halaman Akun.
  static String? sourceLabel({
    int? manual,
    String? code,
    String? provinceCode,
    String? regencyName,
  }) {
    if (manual != null && manual > 0) return 'Diisi manual';
    final area = lookup(code: code, provinceCode: provinceCode, regencyName: regencyName);
    return area == null ? null : '${area.name} $umkDataYear';
  }

  /// Upah minimum ditetapkan ulang setiap awal tahun, jadi tabel bawaan perlu
  /// ditandai kedaluwarsa supaya pengguna tahu kapan harus memastikan sendiri.
  static bool isStale(DateTime now) => now.year > umkDataYear;
}

/// Pemberitahuan sesi berakhir dikirim paling banyak sekali sehari. Tanpa
/// batas ini pengingat akan muncul setiap kali tugas latar berjalan, tetapi
/// tanpa pemberitahuan sama sekali pengguna tidak tahu pemantauan berhenti.
bool shouldNotifySessionExpired({
  required String? lastNoticeDate,
  required String todayKey,
}) =>
    lastNoticeDate != todayKey;

DayKind statusToKind(String? status) {
  switch (status?.toUpperCase()) {
    case 'PRESENT':
    case 'HADIR':
      return DayKind.present;
    case 'LEAVE':
    case 'PERMISSION':
    case 'IZIN':
    case 'SICK':
    case 'SAKIT':
      return DayKind.leave;
    case 'ABSENT':
    case 'ALPA':
    case 'TIDAK_HADIR':
      return DayKind.absent;
    default:
      return DayKind.unknown;
  }
}

/// Kunci tanggal dalam bentuk 2026-09-24, dipakai untuk membandingkan hari.
String dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Nada warna sel kalender riwayat.
///
/// Dipisah dari tampilan supaya keputusannya bisa diuji: kehadiran yang belum
/// direview mentor tidak boleh tampil sebagai hijau.
enum CalendarTone { approved, pending, leave, missed, off, upcoming }

class CalendarDay {
  const CalendarDay._();

  static CalendarTone tone({
    required DayKind? kind,
    required bool approvalApproved,
    required bool approvalRejected,
    required bool hasLog,
    required bool isHoliday,
    required bool isWeekend,
    required bool isPast,
  }) {
    // Tanpa kehadiran dan tanpa laporan: libur, hari yang terlewat, atau hari
    // yang belum berjalan.
    if (kind == null && !hasLog) {
      if (isHoliday || isWeekend) return CalendarTone.off;
      return isPast ? CalendarTone.missed : CalendarTone.upcoming;
    }

    switch (kind) {
      case DayKind.present:
        if (approvalApproved) return CalendarTone.approved;
        if (approvalRejected) return CalendarTone.missed;
        return CalendarTone.pending;
      case DayKind.leave:
        return CalendarTone.leave;
      case DayKind.absent:
        return CalendarTone.missed;
      case DayKind.unknown:
      case null:
        return CalendarTone.pending;
    }
  }
}

/// Alasan pengingat logbook dikirim atau tidak. Dipisah dari worker supaya
/// keputusannya bisa diuji tanpa menunggu jam tertentu.
enum ReminderDecision { send, wrongHour, alreadyReminded, offDay, alreadyFilled }

class LogbookReminder {
  const LogbookReminder._();

  static ReminderDecision decide({
    required int nowHour,
    required int reminderHour,
    required bool alreadyRemindedToday,
    required bool offDay,
    required bool hasLogToday,
    bool lateAllowed = false,
  }) {
    // Tanpa lateAllowed, pengingat hanya boleh dikirim tepat pada jamnya.
    // Dengan lateAllowed, pengingat yang terlewat masih boleh dikirim setelah
    // jamnya lewat, misalnya saat aplikasi dibuka sore hari.
    if (nowHour < reminderHour) return ReminderDecision.wrongHour;
    if (nowHour > reminderHour && !lateAllowed) return ReminderDecision.wrongHour;
    if (alreadyRemindedToday) return ReminderDecision.alreadyReminded;
    if (offDay) return ReminderDecision.offDay;
    if (hasLogToday) return ReminderDecision.alreadyFilled;
    return ReminderDecision.send;
  }
}
