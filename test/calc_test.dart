import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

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

    test('hari libur dikeluarkan dari hari kerja', () {
      final holiday = DateTime(2026, 9, 24);
      final days = WorkdayCalendar.workdays(
        start: start,
        end: DateTime(2026, 10, 20),
        offWeekdays: offDays,
        holidays: {holiday},
      );
      expect(days.length, 21);
      expect(days.contains(holiday), isFalse);
    });

    test('masuk penuh seperiode menghasilkan tepat UMK', () {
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
        today: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
        attendance: days
            .map((day) => AttendanceDay(date: day, kind: DayKind.present))
            .toList(),
      );
      expect(breakdown.workdaysInPeriod, 22);
      expect(breakdown.presentDays, 22);
      expect(breakdown.realized, umk);
      expect(breakdown.projection, umk);
    });

    test('realisasi proporsional untuk hari yang sudah berjalan', () {
      final (periodStart, periodEnd) =
          PeriodCalculator.currentPeriod(start, end, start);
      final days = WorkdayCalendar.workdays(
        start: periodStart,
        end: periodEnd,
        offWeekdays: offDays,
        holidays: const {},
      );
      final today = days[4];
      final elapsed = days.where((day) => !day.isAfter(today));
      final breakdown = StipendCalculator.compute(
        umk: umk,
        periodStart: periodStart,
        periodEnd: periodEnd,
        today: today,
        offWeekdays: offDays,
        holidays: const {},
        attendance: elapsed
            .map((day) => AttendanceDay(date: day, kind: DayKind.present))
            .toList(),
      );
      expect(breakdown.workdaysElapsed, 5);
      expect(breakdown.presentDays, 5);
      expect(breakdown.realized, umk * 5 ~/ 22);
      expect(breakdown.projection, umk);
    });

    test('izin dalam kuota dibayar, selebihnya tidak', () {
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
    });

    test('tanpa keterangan tidak pernah dibayar', () {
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
    });
  });

  group('UMK', () {
    test('acuan bawaan tersedia untuk wilayah yang dikenal', () {
      expect(UmkDefaults.lookup(code: '3271')?.amount, 5437203);
      expect(UmkDefaults.lookup(code: '3171')?.amount, 5729876);
    });

    test('wilayah asing tidak ditebak', () {
      expect(UmkDefaults.lookup(code: '9999'), isNull);
    });
  });

  group('statusToKind', () {
    test('mengenali variasi izin dan on_leave', () {
      expect(statusToKind('ON_LEAVE'), DayKind.leave);
      expect(statusToKind('on_leave'), DayKind.leave);
      expect(statusToKind('LEAVE'), DayKind.leave);
      expect(statusToKind('IZIN'), DayKind.leave);
      expect(statusToKind('PERMISSION'), DayKind.leave);
      expect(statusToKind('SICK'), DayKind.leave);
      expect(statusToKind('SAKIT'), DayKind.leave);
      expect(statusToKind('CUTI'), DayKind.leave);
    });

    test('mengenali hadir dan tidak hadir', () {
      expect(statusToKind('PRESENT'), DayKind.present);
      expect(statusToKind('HADIR'), DayKind.present);
      expect(statusToKind('ABSENT'), DayKind.absent);
      expect(statusToKind('ALPA'), DayKind.absent);
      expect(statusToKind('TIDAK_HADIR'), DayKind.absent);
      expect(statusToKind('UNKNOWN_XYZ'), DayKind.unknown);
    });
  });
}
