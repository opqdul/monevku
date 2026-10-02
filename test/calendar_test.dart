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

  group('8 Status Kehadiran Resmi MagangHub (PresenceStatus)', () {
    PresenceStatus resolve({
      DayKind? kind,
      String? approvalStatus,
      String? logState,
      bool hasLog = false,
      bool isHoliday = false,
      bool isWeekend = false,
      bool isPast = true,
    }) =>
        CalendarDay.resolvePresence(
          kind: kind,
          approvalStatus: approvalStatus,
          logState: logState,
          hasLog: hasLog,
          isHoliday: isHoliday,
          isWeekend: isWeekend,
          isPast: isPast,
        );

    test('1. Hadir disetujui (✔)', () {
      final status = resolve(kind: DayKind.present, approvalStatus: 'APPROVED');
      expect(status, PresenceStatus.hadirDisetujui);
      expect(status.symbol, '✔');
      expect(status.label, 'Hadir disetujui');
    });

    test('2. Izin disetujui (—)', () {
      final status = resolve(kind: DayKind.leave, approvalStatus: 'APPROVED');
      expect(status, PresenceStatus.izinDisetujui);
      expect(status.symbol, '—');
      expect(status.label, 'Izin disetujui');
    });

    test('3. Tidak Hadir (●)', () {
      final explicitAbsent = resolve(kind: DayKind.absent);
      expect(explicitAbsent, PresenceStatus.tidakHadir);
      expect(explicitAbsent.symbol, '●');
      expect(explicitAbsent.label, 'Tidak Hadir');

      final pastUnfilled = resolve(kind: null, hasLog: false, isPast: true);
      expect(pastUnfilled, PresenceStatus.tidakHadir);
    });

    test('3b. Hari yang masih berjalan belum disebut Tidak Hadir', () {
      // Inti perbaikan: hari ini tidak boleh dianggap hari yang sudah lewat.
      expect(
        resolve(kind: DayKind.absent, isPast: false),
        PresenceStatus.belumDiisi,
        reason: 'hari ini masih bisa diisi sampai 23:59 WIB',
      );
      expect(
        resolve(kind: null, hasLog: false, isPast: false),
        PresenceStatus.belumDiisi,
      );
      // Setelah harinya benar-benar lewat, barulah menjadi tidak hadir.
      expect(resolve(kind: DayKind.absent, isPast: true), PresenceStatus.tidakHadir);
      expect(
        resolve(kind: null, hasLog: false, isPast: true),
        PresenceStatus.tidakHadir,
      );
    });

    test('4. Kehadiran Ditolak (✖)', () {
      final rejectedAttendance =
          resolve(kind: DayKind.present, approvalStatus: 'REJECTED');
      expect(rejectedAttendance, PresenceStatus.kehadiranDitolak);
      expect(rejectedAttendance.symbol, '✖');
      expect(rejectedAttendance.label, 'Kehadiran Ditolak');

      final rejectedLog = resolve(hasLog: true, logState: 'REJECTED');
      expect(rejectedLog, PresenceStatus.kehadiranDitolak);
    });

    test('5. Perlu Tindakan Anda (▲)', () {
      final revisionAttendance =
          resolve(kind: DayKind.present, approvalStatus: 'REVISION');
      expect(revisionAttendance, PresenceStatus.perluTindakanAnda);
      expect(revisionAttendance.symbol, '▲');
      expect(revisionAttendance.label, 'Perlu Tindakan Anda');

      final needActionLog = resolve(hasLog: true, logState: 'NEED_ACTION');
      expect(needActionLog, PresenceStatus.perluTindakanAnda);
    });

    test('6. Menunggu Tindakan Mentor (◆)', () {
      final pendingAttendance =
          resolve(kind: DayKind.present, approvalStatus: 'PENDING');
      expect(pendingAttendance, PresenceStatus.menungguMentor);
      expect(pendingAttendance.symbol, '◆');
      expect(pendingAttendance.label, 'Menunggu Tindakan Mentor');

      final submittedLog = resolve(hasLog: true, logState: 'SUBMITTED');
      expect(submittedLog, PresenceStatus.menungguMentor);
    });

    test('7. Belum Diisi (○)', () {
      final futureWorkday = resolve(kind: null, hasLog: false, isPast: false);
      expect(futureWorkday, PresenceStatus.belumDiisi);
      expect(futureWorkday.symbol, '○');
      expect(futureWorkday.label, 'Belum Diisi');
    });

    test('8. Hari Libur (■)', () {
      final holiday = resolve(isHoliday: true);
      expect(holiday, PresenceStatus.hariLibur);
      expect(holiday.symbol, '■');
      expect(holiday.label, 'Hari Libur');

      final weekend = resolve(isWeekend: true);
      expect(weekend, PresenceStatus.hariLibur);
    });
  });
}
