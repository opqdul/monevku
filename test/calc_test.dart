import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';
import 'package:monevku/data/models.dart';

void main() {
  final start = DateTime(2026, 9, 21);
  final end = DateTime(2027, 3, 20);
  const offDays = {
    DateTime.saturday,
    DateTime.sunday,
  };
  const umk = 5437203;

  group('PeriodCalculator', () {
    test('hari pertama magang adalah periode 1', () {
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, start);
      expect(periodStart, DateTime(2026, 9, 21));
      expect(periodEnd, DateTime(2026, 10, 20));
    });

    test('hari terakhir periode 1 masih periode 1', () {
      final today = DateTime(2026, 10, 20);
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, today);
      expect(periodStart, DateTime(2026, 9, 21));
      expect(periodEnd, today);
    });

    test('sehari setelah periode 1 masuk periode 2', () {
      final today = DateTime(2026, 10, 21);
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, today);
      expect(periodStart, today);
      expect(periodEnd, DateTime(2026, 11, 20));
    });

    test('periode terakhir dipotong di akhir magang', () {
      final today = DateTime(2027, 3, 1);
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, today);
      expect(periodStart, DateTime(2027, 2, 21));
      expect(periodEnd, end);
    });

    test('setelah magang selesai tetap tertahan di periode terakhir', () {
      final afterEnd = DateTime(2027, 4, 5);
      final index = PeriodCalculator.currentIndex(start, end, afterEnd);
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, afterEnd);
      expect(index, 6);
      expect(periodStart, DateTime(2027, 2, 21));
      expect(periodEnd, end);
      expect(periodStart.isBefore(periodEnd), isTrue);
    });

    test('allPeriods menghasilkan tepat 6 periode', () {
      final all = PeriodCalculator.allPeriods(start, end);
      expect(all.length, 6);
      expect(all.first.start, DateTime(2026, 9, 21));
      expect(all.last.end, DateTime(2027, 3, 20));
    });

    test('periodMonths mencakup dua bulan kalender lintas batas', () {
      final months = PeriodCalculator.periodMonths(
        DateTime(2026, 12, 21),
        DateTime(2027, 1, 20),
      );
      expect(months, [DateTime(2026, 12, 1), DateTime(2027, 1, 1)]);
    });
  });

  group('Holiday scope filter', () {
    test('menyaring libur regional Papua agar tidak berlaku di Kota Bogor', () {
      final national = Holiday(
        id: 1,
        date: DateTime(2026, 12, 25),
        name: 'Natal',
        scope: 'NATIONAL',
      );
      final papuaProvince = Holiday(
        id: 2,
        date: DateTime(2026, 10, 26),
        name: 'HUT GKI Papua',
        scope: 'PROVINCE',
        provinceCode: '91',
      );
      final papuaRegency = Holiday(
        id: 3,
        date: DateTime(2026, 12, 1),
        name: 'Force Majeure Papua',
        scope: 'REGENCY',
        regencyCode: '9501',
      );
      final bogorRegency = Holiday(
        id: 4,
        date: DateTime(2026, 12, 10),
        name: 'Libur Kota Bogor',
        scope: 'REGENCY',
        regencyCode: '3271',
      );

      expect(
        national.appliesTo(provinceCode: '32', regencyCode: '3271'),
        isTrue,
      );
      expect(
        papuaProvince.appliesTo(provinceCode: '32', regencyCode: '3271'),
        isFalse,
      );
      expect(
        papuaRegency.appliesTo(provinceCode: '32', regencyCode: '3271'),
        isFalse,
      );
      expect(
        bogorRegency.appliesTo(provinceCode: '32', regencyCode: '3271'),
        isTrue,
      );
    });
  });

  group('StipendCalculator', () {
    test('periode pertama punya 22 hari kerja', () {
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, start);
      final days = WorkdayCalendar.workdays(
        start: periodStart,
        end: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
      );
      expect(days.length, 22);
    });

    test('Periode 4 Kota Bogor (4 libur nasional) tepat 19 hari kerja', () {
      final p4Start = DateTime(2026, 12, 21);
      final p4End = DateTime(2027, 1, 20);
      final holidays = {
        DateTime(2026, 12, 24),
        DateTime(2026, 12, 25),
        DateTime(2027, 1, 1),
        DateTime(2027, 1, 5),
      };
      final breakdown = StipendCalculator.compute(
        umk: umk,
        periodStart: p4Start,
        periodEnd: p4End,
        today: DateTime(2026, 12, 22),
        offWeekdays: offDays,
        holidays: holidays,
        attendance: [
          AttendanceDay(
            date: DateTime(2026, 12, 21),
            kind: DayKind.present,
            approved: true,
          ),
        ],
      );
      expect(breakdown.workdaysInPeriod, 19);
      expect(breakdown.workdaysElapsed, 2);
      expect(breakdown.presentDays, 1);
      expect(breakdown.missingDays, 0);
      expect(breakdown.realized, umk * 1 ~/ 19);
      expect(breakdown.approvedPercent, 5);
      expect(breakdown.projection, umk);
    });

    test('Periode 2 (22 dari 23 hari dibayar) memakai floor 95% dan proyeksi terpotong', () {
      final p2Start = DateTime(2026, 10, 21);
      final p2End = DateTime(2026, 11, 20);
      final days = WorkdayCalendar.workdays(
        start: p2Start,
        end: p2End,
        offWeekdays: offDays,
        holidays: const {},
      );
      expect(days.length, 23);
      final attended = days
          .where((d) => d != DateTime(2026, 11, 3))
          .map(
            (d) => AttendanceDay(
              date: d,
              kind: d == DateTime(2026, 11, 11) ? DayKind.leave : DayKind.present,
              approved: true,
            ),
          )
          .toList();
      final breakdown = StipendCalculator.compute(
        umk: umk,
        periodStart: p2Start,
        periodEnd: p2End,
        today: DateTime(2026, 12, 22),
        offWeekdays: offDays,
        holidays: const {},
        attendance: attended,
      );
      expect(breakdown.presentDays, 21);
      expect(breakdown.paidLeaveDays, 1);
      expect(breakdown.missingDays, 1);
      expect(breakdown.approvedPercent, 95);
      expect(breakdown.realized, umk * 22 ~/ 23);
      expect(breakdown.projection, umk * 22 ~/ 23);
    });

    test('memisahkan realisasi disetujui vs menunggu dan mengecualikan hari ditolak', () {
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, start);
      final days = WorkdayCalendar.workdays(
        start: periodStart,
        end: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
      );
      final breakdown = StipendCalculator.compute(
        umk: umk,
        periodStart: periodStart,
        periodEnd: periodEnd,
        today: days[4],
        offWeekdays: offDays,
        holidays: const {},
        attendance: [
          AttendanceDay(date: days[0], kind: DayKind.present, approved: true),
          AttendanceDay(date: days[1], kind: DayKind.present, approved: true),
          AttendanceDay(date: days[2], kind: DayKind.present, approved: false),
          AttendanceDay(
            date: days[3],
            kind: DayKind.present,
            approved: false,
            rejected: true,
          ),
        ],
      );
      expect(breakdown.presentDays, 2);
      expect(breakdown.pendingPresentDays, 1);
      expect(breakdown.rejectedDays, 1);
      expect(breakdown.realized, umk * 2 ~/ 22);
      expect(breakdown.pendingRealized, (umk * 3 ~/ 22) - (umk * 2 ~/ 22));
      // 1 hari ditolak mengurangi proyeksi maksimal dari 22 menjadi 21 hari.
      expect(breakdown.projection, umk * 21 ~/ 22);
    });

    test('izin dalam kuota dibayar, selebihnya tidak dan memotong proyeksi', () {
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, start);
      final days = WorkdayCalendar.workdays(
        start: periodStart,
        end: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
      );
      final leaveDays = days.take(5).toList();
      final presentDays = days.skip(5).toList();
      final breakdown = StipendCalculator.compute(
        umk: umk,
        periodStart: periodStart,
        periodEnd: periodEnd,
        today: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
        attendance: [
          ...presentDays
              .map((day) => AttendanceDay(date: day, kind: DayKind.present)),
          ...leaveDays
              .map((day) => AttendanceDay(date: day, kind: DayKind.leave)),
        ],
      );
      expect(breakdown.paidLeaveDays, 3);
      expect(breakdown.unpaidLeaveDays, 2);
      expect(breakdown.realized, umk * 20 ~/ 22);
      expect(breakdown.projection, umk * 20 ~/ 22);
    });

    test('tanpa keterangan tidak pernah dibayar dan memotong proyeksi', () {
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, start);
      final days = WorkdayCalendar.workdays(
        start: periodStart,
        end: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
      );
      final absent = days.take(2).toList();
      final present = days.skip(2).toList();
      final breakdown = StipendCalculator.compute(
        umk: umk,
        periodStart: periodStart,
        periodEnd: periodEnd,
        today: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
        attendance: [
          ...present
              .map((day) => AttendanceDay(date: day, kind: DayKind.present)),
          ...absent
              .map((day) => AttendanceDay(date: day, kind: DayKind.absent)),
        ],
      );
      expect(breakdown.absentDays, 2);
      expect(breakdown.realized, umk * 20 ~/ 22);
      expect(breakdown.projection, umk * 20 ~/ 22);
    });
  });

  group('WorkdayCalendar.nextWorkday', () {
    test('melompati akhir pekan dan hari libur nasional', () {
      final next = WorkdayCalendar.nextWorkday(
        from: DateTime(2026, 12, 24),
        offWeekdays: offDays,
        holidays: {DateTime(2026, 12, 24), DateTime(2026, 12, 25)},
        includeFrom: true,
      );
      expect(next, DateTime(2026, 12, 28));
    });
  });

  group('statusToKind', () {
    test('mengenali variasi izin, hadir, dan tidak hadir', () {
      expect(statusToKind('ON_LEAVE'), DayKind.leave);
      expect(statusToKind('on_leave'), DayKind.leave);
      expect(statusToKind('LEAVE'), DayKind.leave);
      expect(statusToKind('IZIN'), DayKind.leave);
      expect(statusToKind('SICK'), DayKind.leave);
      expect(statusToKind('PRESENT'), DayKind.present);
      expect(statusToKind('ABSENT'), DayKind.absent);
      expect(statusToKind('UNKNOWN_XYZ'), DayKind.unknown);
    });
  });
}
