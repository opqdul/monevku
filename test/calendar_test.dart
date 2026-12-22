import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

void main() {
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

    test('3. Tidak Hadir (●) hanya untuk catatan eksplisit ABSENT', () {
      final explicitAbsent = resolve(kind: DayKind.absent, isPast: true);
      expect(explicitAbsent, PresenceStatus.tidakHadir);
      expect(explicitAbsent.symbol, '●');
      expect(explicitAbsent.label, 'Tidak Hadir');

      final explicitAbsentToday = resolve(kind: DayKind.absent, isPast: false);
      expect(explicitAbsentToday, PresenceStatus.tidakHadir);
    });

    test('3b. Hari kerja lalu tanpa catatan tetap Belum Diisi (○), bukan Tidak Hadir', () {
      // Sesuai situs resmi MagangHub (mis. 3 Nov & 30 Nov): hari kerja yang
      // tidak diisi tampil sebagai Belum Diisi (○) di kalender, bukan ●.
      expect(
        resolve(kind: null, hasLog: false, isPast: true),
        PresenceStatus.belumDiisi,
      );
      expect(
        resolve(kind: null, hasLog: false, isPast: false),
        PresenceStatus.belumDiisi,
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
