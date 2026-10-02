import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

void main() {
  ReminderPlan plan({
    required int nowMinutes,
    int reminderMinutes = 19 * 60,
    bool hasLog = false,
    bool offDay = false,
    bool alreadyNotified = false,
  }) =>
      ReminderPlan.decide(
        nowMinutes: nowMinutes,
        reminderMinutes: reminderMinutes,
        hasLog: hasLog,
        offDay: offDay,
        alreadyNotified: alreadyNotified,
      );

  group('rencana pengingat', () {
    test('sebelum jam pengingat: tidak dikirim, alarm tetap terpasang', () {
      final result = plan(nowMinutes: 10 * 60);
      expect(result.notify, isFalse);
      expect(result.cancelToday, isFalse);
      expect(result.reschedule, isTrue);
    });

    test('setelah jam pengingat dan logbook belum diisi: kirim sekali', () {
      final result = plan(nowMinutes: 20 * 60);
      expect(result.notify, isTrue);
      expect(result.cancelToday, isFalse);
      expect(result.reschedule, isTrue);
    });

    test('sudah diingatkan hari ini: tidak dikirim ulang', () {
      // Ini yang mencegah notifikasi berbunyi setiap kali sinkronisasi berkala
      // berjalan (tiap 30 menit) setelah jam pengingat.
      final result = plan(nowMinutes: 21 * 60, alreadyNotified: true);
      expect(result.notify, isFalse);
      expect(result.reschedule, isTrue);
    });

    test('logbook sudah diisi sebelum jam pengingat: batalkan, tanpa alarm', () {
      final result = plan(nowMinutes: 10 * 60, hasLog: true);
      expect(result.notify, isFalse);
      expect(result.cancelToday, isTrue);
      expect(
        result.reschedule,
        isFalse,
        reason: 'alarm hari ini tidak perlu dipasang kalau sudah diisi',
      );
    });

    test('logbook diisi setelah jam pengingat: alarm besok dipasang lagi', () {
      final result = plan(nowMinutes: 20 * 60, hasLog: true);
      expect(result.cancelToday, isTrue);
      expect(
        result.reschedule,
        isTrue,
        reason: 'tanpa ini pengingat hilang untuk seterusnya',
      );
    });

    test('hari libur diperlakukan seperti logbook sudah diisi', () {
      final result = plan(nowMinutes: 20 * 60, offDay: true);
      expect(result.notify, isFalse);
      expect(result.cancelToday, isTrue);
      expect(result.reschedule, isTrue);
    });

    test('pengingat tidak berbunyi dua kali pada hari yang sama', () {
      final first = plan(nowMinutes: 19 * 60 + 5);
      expect(first.notify, isTrue);

      final later = plan(nowMinutes: 19 * 60 + 35, alreadyNotified: true);
      expect(later.notify, isFalse);
    });
  });
}
