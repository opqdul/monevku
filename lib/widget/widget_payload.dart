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
  });

  final String status;
  final String countdown;
  final String leave;
  final String stipend;

  /// Salah satu dari: approved, pending, rejected, empty, off.
  final String state;

  /// Batas 23:59 dalam milidetik. 0 kalau sudah diisi atau hari libur.
  final int deadlineMillis;

  /// Jam pembaruan terakhir, dipakai saat tidak ada hitung mundur.
  final String updated;

  /// Tanggal hari ini, dipakai chip di sudut widget.
  final String dateLabel;

  Map<String, String> toMap() => {
        'status': status,
        'countdown': countdown,
        'leave': leave,
        'stipend': stipend,
        'state': state,
        'deadline': '$deadlineMillis',
        'updated': updated,
        'dateLabel': dateLabel,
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
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = _key(today);
    final todayLog = logs.where((log) => _key(log.date) == todayKey).firstOrNull;
    final todayAtt = attendance.where((att) => _key(att.date) == todayKey).firstOrNull;
    final offDay = home?.isHoliday == true || home?.isScheduledOffDay == true;

    final normLog = todayLog?.state.trim().toUpperCase();
    final normAppr = todayAtt?.approvalStatus?.trim().toUpperCase();

    final isNeedAction = normLog == 'REVISION' ||
        normLog == 'REVISI' ||
        normLog == 'NEED_ACTION' ||
        normLog == 'ACTION_REQUIRED' ||
        normLog == 'PERLU_TINDAKAN' ||
        normAppr == 'REVISION' ||
        normAppr == 'REVISI' ||
        normAppr == 'NEED_ACTION' ||
        normAppr == 'ACTION_REQUIRED' ||
        normAppr == 'PERLU_TINDAKAN';

    final isRejected = normLog == 'REJECTED' ||
        normLog == 'DITOLAK' ||
        normAppr == 'REJECTED' ||
        normAppr == 'DITOLAK';

    final isApproved = normLog == 'APPROVED' ||
        normLog == 'DISETUJUI' ||
        normAppr == 'APPROVED' ||
        normAppr == 'DISETUJUI';

    final status = offDay
        ? 'Hari libur'
        : (todayLog == null && todayAtt == null)
            ? 'Belum diisi'
            : isNeedAction
                ? 'Perlu tindakan Anda'
                : isRejected
                    ? 'Kehadiran ditolak'
                    : isApproved
                        ? 'Hadir disetujui'
                        : 'Menunggu review mentor';

    final stateKey = offDay
        ? 'off'
        : (todayLog == null && todayAtt == null)
            ? 'empty'
            : isNeedAction
                ? 'need_action'
                : isRejected
                    ? 'rejected'
                    : isApproved
                        ? 'approved'
                        : 'pending';

    final midnight = today.add(const Duration(days: 1));
    final needsCountdown = todayLog == null && !offDay;
    final countdown =
        needsCountdown ? 'sisa ${formatCountdown(midnight.difference(now))} sampai 23:59' : '';

    final period = calc.PeriodCalculator.currentPeriod(
      profile.startDate ?? today,
      profile.endDate ?? today,
      today,
    );

    final attendanceDays = attendance
        .map((item) => calc.AttendanceDay(
              date: item.date,
              kind: calc.statusToKind(item.status),
              approved: item.approvalStatus?.toUpperCase() == 'APPROVED',
            ))
        .toList(growable: false);
    final leaveUsed = attendanceDays
        .where((day) => !day.date.isAfter(today) && day.kind == calc.DayKind.leave)
        .length;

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
      offWeekdays: calc.WorkdayCalendar.parseOffDays(profile.offDays),
      holidays: holidays.map((item) => item.date).toSet(),
      attendance: attendanceDays,
    );
    // Tanpa acuan upah, angka nol akan menyesatkan, jadi widget meminta diatur.
    final stipend = umk == null ? 'Atur UMK' : formatRupiah(breakdown.realized);

    return WidgetPayload(
      status: status,
      countdown: countdown,
      leave: '${leaveUsed < 0 ? 0 : leaveUsed} dari ${calc.paidLeaveQuotaPerPeriod}',
      stipend: stipend,
      state: stateKey,
      deadlineMillis: needsCountdown ? midnight.millisecondsSinceEpoch : 0,
      updated: formatTime(now),
      dateLabel: formatDate(now),
    );
  }

  static String _key(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
