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

/// Kunci tanggal dalam bentuk 2026-09-24, dipakai untuk membandingkan hari.
String dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// 8 Status Kehadiran Resmi MagangHub:
/// 1. Hadir disetujui (✔)
/// 2. Izin disetujui (—)
/// 3. Tidak Hadir (●)
/// 4. Kehadiran Ditolak (✖)
/// 5. Perlu Tindakan Anda (▲)
/// 6. Menunggu Tindakan Mentor (◆)
/// 7. Belum Diisi (○)
/// 8. Hari Libur (■)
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

/// Nada warna sel kalender riwayat.
///
/// Dipisah dari tampilan supaya keputusannya bisa diuji: kehadiran yang belum
/// direview mentor tidak boleh tampil sebagai hijau.
enum CalendarTone { approved, pending, leave, missed, off, upcoming, needAction, rejected }

class CalendarDay {
  const CalendarDay._();

  static PresenceStatus resolvePresence({
    required DayKind? kind,
    String? approvalStatus,
    String? logState,
    required bool hasLog,
    required bool isHoliday,
    required bool isWeekend,
    required bool isPast,
  }) {
    final normApproval = approvalStatus?.trim().toUpperCase();
    final normLogState = logState?.trim().toUpperCase();

    // 1. Perlu Tindakan Anda (revisi / tindakan peserta)
    if (_isNeedAction(normApproval) || _isNeedAction(normLogState)) {
      return PresenceStatus.perluTindakanAnda;
    }

    // 2. Kehadiran Ditolak
    if (_isRejected(normApproval) || _isRejected(normLogState)) {
      return PresenceStatus.kehadiranDitolak;
    }

    // 3. Menunggu Tindakan Mentor
    if (_isPending(normApproval) || _isPending(normLogState)) {
      return PresenceStatus.menungguMentor;
    }

    // 4. Hari libur atau akhir pekan tanpa ada kehadiran/laporan
    if (kind == null && !hasLog && (isHoliday || isWeekend)) {
      return PresenceStatus.hariLibur;
    }

    // 5. Sudah disetujui
    final isApproved = normApproval == 'APPROVED' ||
        normApproval == 'DISETUJUI' ||
        normLogState == 'APPROVED';

    if (isApproved) {
      if (kind == DayKind.leave) return PresenceStatus.izinDisetujui;
      if (kind == DayKind.absent) return PresenceStatus.tidakHadir;
      return PresenceStatus.hadirDisetujui;
    }

    // 6. Kalau ada laporan atau kehadiran tercatat tapi approval belum jelas
    if (hasLog || kind == DayKind.present || kind == DayKind.unknown) {
      return PresenceStatus.menungguMentor;
    }

    if (kind == DayKind.leave) {
      return PresenceStatus.menungguMentor;
    }

    if (kind == DayKind.absent) {
      // Hari yang masih berjalan belum bisa disebut tidak hadir: peserta masih
      // punya waktu sampai 23:59 WIB untuk mengisi logbook.
      return isPast ? PresenceStatus.tidakHadir : PresenceStatus.belumDiisi;
    }

    // 7. Hari kerja tanpa laporan
    return isPast ? PresenceStatus.tidakHadir : PresenceStatus.belumDiisi;
  }

  static bool _isNeedAction(String? state) =>
      state == 'REVISION' ||
      state == 'REVISI' ||
      state == 'NEED_ACTION' ||
      state == 'ACTION_REQUIRED' ||
      state == 'PERLU_TINDAKAN';

  static bool _isRejected(String? state) =>
      state == 'REJECTED' || state == 'DITOLAK';

  static bool _isPending(String? state) =>
      state == 'PENDING' ||
      state == 'WAITING_MENTOR' ||
      state == 'SUBMITTED' ||
      state == 'MENUNGGU';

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
/// keputusannya bisa diuji tanpa menunggu waktu tertentu.
///
/// Waktu dibandingkan dalam menit sejak tengah malam, karena tugas latar sering
/// tertunda beberapa menit sehingga pengecekan tepat pada satu jam akan sering
/// terlewat.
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
///
/// Dipisah dari layanan notifikasi supaya keputusannya bisa diuji tanpa Android.
/// Alarm pengingat dipasang sekali jalan (bukan berulang setiap hari), jadi tiap
/// pemeriksaan sekaligus memutuskan apakah alarm berikutnya perlu dipasang lagi.
/// Tanpa itu, satu kali pembatalan setelah logbook diisi membuat pengingat hilang
/// untuk seterusnya.
class ReminderPlan {
  const ReminderPlan({
    required this.notify,
    required this.cancelToday,
    required this.reschedule,
  });

  /// Tampilkan notifikasi pengingat sekarang.
  final bool notify;

  /// Batalkan notifikasi pengingat yang masih menunggu hari ini.
  final bool cancelToday;

  /// Pastikan alarm pengingat berikutnya terpasang.
  final bool reschedule;

  static ReminderPlan decide({
    required int nowMinutes,
    required int reminderMinutes,
    required bool hasLog,
    required bool offDay,
    required bool alreadyNotified,
  }) {
    final reminderTimePassed = nowMinutes >= reminderMinutes;

    // Sudah diisi atau hari libur: tidak ada pengingat hari ini. Alarm untuk
    // esok dipasang setelah jam pengingat terlewat, supaya tidak ada notifikasi
    // susulan pada hari yang sama.
    if (hasLog || offDay) {
      return ReminderPlan(
        notify: false,
        cancelToday: true,
        reschedule: reminderTimePassed,
      );
    }

    // Belum waktunya: cukup pastikan alarm hari ini masih terpasang.
    if (!reminderTimePassed) {
      return const ReminderPlan(
        notify: false,
        cancelToday: false,
        reschedule: true,
      );
    }

    // Sudah lewat jam pengingat dan logbook belum diisi: kirim sekali saja,
    // lalu pasang alarm untuk besok.
    return ReminderPlan(
      notify: !alreadyNotified,
      cancelToday: false,
      reschedule: true,
    );
  }
}
