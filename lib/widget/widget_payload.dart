import '../core/calc.dart' as calc;
import '../core/formatters.dart';
import '../data/models.dart';

/// Data ringkas untuk widget layar utama. Dipakai aplikasi maupun worker latar.
class WidgetPayload {
  const WidgetPayload({
    required this.status,
    required this.countdown,
    required this.leave,
    required this.stipend,
    required this.state,
    required this.deadlineMillis,
    required this.updated,
    required this.dateLabel,
    required this.dateKey,
  });

  final String status;
  final String countdown;
  final String leave;
  final String stipend;

  /// Salah satu dari: approved, leave, pending, need_action, rejected, absent, empty, off.
  final String state;

  /// Batas 23:59 WIB dalam milidetik UTC. 0 kalau sudah diisi atau hari libur.
  final int deadlineMillis;

  /// Jam pembaruan terakhir, dipakai saat tidak ada hitung mundur.
  final String updated;

  /// Tanggal hari ini, dipakai chip di sudut widget.
  final String dateLabel;

  /// Tanggal WIB (`YYYY-MM-DD`) agar widget mendeteksi pergantian hari 00:00 WIB.
  final String dateKey;

  Map<String, String> toMap() => {
        'status': status,
        'countdown': countdown,
        'leave': leave,
        'stipend': stipend,
        'state': state,
        'deadline': '$deadlineMillis',
        'updated': updated,
        'dateLabel': dateLabel,
        'dateKey': dateKey,
      };

  static WidgetPayload build({
    required Profile profile,
    required HomeStatus? home,
    required List<DailyLog> logs,
    required List<Attendance> attendance,
    required List<Holiday> holidays,
    required DateTime now,
    int? umkManual,
  }) {
    final nowWib = toWibWallClock(now);
    final today = DateTime(nowWib.year, nowWib.month, nowWib.day);
    final todayKey = calc.dateKey(today);

    final filteredHolidays = holidays
        .where(
          (h) => h.appliesTo(
            provinceCode: profile.provinceCode,
            regencyCode: profile.regencyCode,
          ),
        )
        .toList(growable: false);
    final holidayDates = filteredHolidays
        .map((item) => DateTime(item.date.year, item.date.month, item.date.day))
        .toSet();
    final offWeekdays = calc.WorkdayCalendar.parseOffDays(profile.offDays);

    final todayLog =
        _firstOrNull(logs.where((log) => calc.dateKey(log.date) == todayKey));
    final todayAtt = _firstOrNull(
      attendance.where((att) => calc.dateKey(att.date) == todayKey),
    );

    final isHoliday =
        home?.isHoliday == true || holidayDates.contains(today);
    final isOffWeekday = home?.isScheduledOffDay == true ||
        offWeekdays.contains(today.weekday);

    final presence = calc.CalendarDay.resolvePresence(
      kind: todayAtt == null ? null : calc.statusToKind(todayAtt.status),
      approvalStatus: todayAtt?.approvalStatus,
      logState: todayLog?.state,
      hasLog: todayLog != null,
      isHoliday: isHoliday,
      isWeekend: isOffWeekday,
      isPast: false,
    );

    final (status, stateKey) = switch (presence) {
      calc.PresenceStatus.hariLibur => ('Hari libur', 'off'),
      calc.PresenceStatus.hadirDisetujui => ('Hadir disetujui', 'approved'),
      calc.PresenceStatus.izinDisetujui => ('Izin disetujui', 'leave'),
      calc.PresenceStatus.tidakHadir => ('Tidak hadir', 'absent'),
      calc.PresenceStatus.kehadiranDitolak => ('Kehadiran ditolak', 'rejected'),
      calc.PresenceStatus.perluTindakanAnda =>
        ('Perlu tindakan Anda', 'need_action'),
      calc.PresenceStatus.menungguMentor =>
        ('Menunggu review mentor', 'pending'),
      calc.PresenceStatus.belumDiisi => ('Belum diisi', 'empty'),
    };

    // Hitung mundur hanya aktif bila hari ini masih kosong (belum diisi) atau
    // perlu revisi; tidak muncul pada hari libur, izin disetujui, atau hadir.
    final needsCountdown = presence == calc.PresenceStatus.belumDiisi ||
        presence == calc.PresenceStatus.perluTindakanAnda;
    final midnightWib = wibMidnightAfter(nowWib);
    // Konversi tengah malam WIB (UTC+7) ke epoch UTC agar Android native
    // menghitung sisa waktu dengan benar di zona waktu WIB/WITA/WIT.
    final deadlineUtcMillis =
        DateTime.utc(midnightWib.year, midnightWib.month, midnightWib.day)
            .subtract(const Duration(hours: 7))
            .millisecondsSinceEpoch;
    final countdown = needsCountdown
        ? 'Sisa ${formatCountdown(midnightWib.difference(nowWib))} sampai 23:59 WIB'
        : '';

    final period = calc.PeriodCalculator.currentPeriod(
      profile.startDate ?? today,
      profile.endDate ?? today,
      today,
    );

    final logByDate = {for (final l in logs) calc.dateKey(l.date): l};
    final attendanceDays = attendance.map((item) {
      final log = logByDate[calc.dateKey(item.date)];
      return calc.AttendanceDay(
        date: item.date,
        kind: calc.statusToKind(item.status),
        approved: calc.isApprovedState(item.approvalStatus) ||
            calc.isApprovedState(log?.state),
        rejected: calc.isRejectedState(item.approvalStatus) ||
            calc.isRejectedState(log?.state),
        needAction: calc.isNeedActionState(item.approvalStatus) ||
            calc.isNeedActionState(log?.state),
      );
    }).toList(growable: false);

    final umk = calc.UmkDefaults.resolve(
      manual: umkManual,
      code: profile.regencyCode,
      provinceCode: profile.provinceCode,
      regencyName: profile.regencyName,
    );
    final breakdown = calc.StipendCalculator.compute(
      umk: umk,
      periodStart: period.$1,
      periodEnd: period.$2,
      today: today,
      offWeekdays: offWeekdays,
      holidays: holidayDates,
      attendance: attendanceDays,
    );

    final leaveUsed = breakdown.paidLeaveDays +
        breakdown.pendingPaidLeaveDays +
        breakdown.unpaidLeaveDays;
    final stipend = umk == null ? 'Atur UMK' : formatRupiah(breakdown.realized);

    return WidgetPayload(
      status: status,
      countdown: countdown,
      leave: '$leaveUsed dari ${calc.paidLeaveQuotaPerPeriod}',
      stipend: stipend,
      state: stateKey,
      deadlineMillis: needsCountdown ? deadlineUtcMillis : 0,
      updated: '${formatTime(nowWib)} WIB',
      dateLabel: formatShortDate(today),
      dateKey: todayKey,
    );
  }

  static T? _firstOrNull<T>(Iterable<T> items) =>
      items.isEmpty ? null : items.first;
}
