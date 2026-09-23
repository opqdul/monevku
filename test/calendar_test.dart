import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

void main() {
  CalendarTone tone({
    DayKind? kind,
    bool approved = false,
    bool rejected = false,
    bool hasLog = false,
    bool holiday = false,
    bool weekend = false,
    bool past = true,
  }) =>
      CalendarDay.tone(
        kind: kind,
        approvalApproved: approved,
        approvalRejected: rejected,
        hasLog: hasLog,
        isHoliday: holiday,
        isWeekend: weekend,
        isPast: past,
      );

  group('warna sel kalender', () {
    test('hadir dan sudah disetujui berwarna hijau', () {
      expect(tone(kind: DayKind.present, approved: true), CalendarTone.approved);
    });

    test('hadir tapi belum direview berwarna kuning, bukan hijau', () {
      expect(tone(kind: DayKind.present), CalendarTone.pending);
    });

    test('hadir tapi ditolak mentor berwarna merah', () {
      expect(tone(kind: DayKind.present, rejected: true), CalendarTone.missed);
    });

    test('izin berwarna kuning muda', () {
      expect(tone(kind: DayKind.leave), CalendarTone.leave);
    });

    test('tidak hadir berwarna merah', () {
      expect(tone(kind: DayKind.absent), CalendarTone.missed);
    });

    test('sudah ada laporan tapi kehadiran belum jelas berwarna kuning', () {
      expect(tone(kind: DayKind.unknown, hasLog: true), CalendarTone.pending);
      expect(tone(hasLog: true), CalendarTone.pending);
    });

    test('hari kerja terlewat tanpa data berwarna merah', () {
      expect(tone(past: true), CalendarTone.missed);
    });

    test('hari yang belum berjalan tidak diberi warna', () {
      expect(tone(past: false), CalendarTone.upcoming);
    });

    test('akhir pekan berwarna abu', () {
      expect(tone(weekend: true), CalendarTone.off);
    });

    test('tanggal merah libur berwarna abu', () {
      expect(tone(holiday: true), CalendarTone.off);
    });

    test('libur di masa depan tetap abu, bukan merah', () {
      expect(tone(holiday: true, past: false), CalendarTone.off);
    });

    test('akhir pekan yang tetap masuk kerja mengikuti status kehadiran', () {
      expect(
        tone(kind: DayKind.present, approved: true, weekend: true),
        CalendarTone.approved,
      );
      expect(tone(kind: DayKind.present, weekend: true), CalendarTone.pending);
    });
  });
}
