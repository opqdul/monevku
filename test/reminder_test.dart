import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

void main() {
  group('keputusan pengingat logbook', () {
    ReminderDecision decide({
      int nowHour = 19,
      int reminderHour = 19,
      bool alreadyReminded = false,
      bool offDay = false,
      bool hasLog = false,
      bool lateAllowed = false,
    }) =>
        LogbookReminder.decide(
          nowHour: nowHour,
          reminderHour: reminderHour,
          alreadyRemindedToday: alreadyReminded,
          offDay: offDay,
          hasLogToday: hasLog,
          lateAllowed: lateAllowed,
        );

    test('dikirim saat jam cocok dan logbook belum diisi', () {
      expect(decide(), ReminderDecision.send);
    });

    test('tidak dikirim di luar jam pengingat', () {
      expect(decide(nowHour: 18), ReminderDecision.wrongHour);
      expect(decide(nowHour: 20), ReminderDecision.wrongHour);
    });

    test('tidak dikirim dua kali di hari yang sama', () {
      expect(decide(alreadyReminded: true), ReminderDecision.alreadyReminded);
    });

    test('tidak dikirim saat logbook sudah diisi', () {
      expect(decide(hasLog: true), ReminderDecision.alreadyFilled);
    });

    test('tidak dikirim pada hari libur', () {
      expect(decide(offDay: true), ReminderDecision.offDay);
    });

    test('sudah diisi lebih kuat daripada sudah diingatkan', () {
      expect(
        decide(alreadyReminded: true, hasLog: true),
        ReminderDecision.alreadyReminded,
      );
    });

    test('jam pengingat kustom tetap dihormati', () {
      expect(decide(nowHour: 7, reminderHour: 7), ReminderDecision.send);
      expect(decide(nowHour: 7, reminderHour: 19), ReminderDecision.wrongHour);
    });

    test('pengingat susulan boleh dikirim setelah jamnya lewat', () {
      expect(
        decide(nowHour: 22, lateAllowed: true),
        ReminderDecision.send,
        reason: 'tugas latar sering ditunda, jadi pengingat harus bisa menyusul',
      );
    });

    test('pengingat susulan tidak dikirim sebelum jamnya', () {
      expect(
        decide(nowHour: 7, reminderHour: 19, lateAllowed: true),
        ReminderDecision.wrongHour,
      );
    });

    test('pengingat susulan tetap menahan kalau sudah diingatkan', () {
      expect(
        decide(nowHour: 22, lateAllowed: true, alreadyReminded: true),
        ReminderDecision.alreadyReminded,
      );
    });

    test('pengingat susulan tetap menahan kalau logbook sudah diisi', () {
      expect(
        decide(nowHour: 22, lateAllowed: true, hasLog: true),
        ReminderDecision.alreadyFilled,
      );
    });

    test('kunci tanggal selalu dua digit', () {
      expect(dateKey(DateTime(2026, 9, 4)), '2026-09-04');
      expect(dateKey(DateTime(2026, 12, 31)), '2026-12-31');
    });
  });

  group('pemberitahuan sesi berakhir', () {
    test('dikirim kalau hari ini belum pernah diberitahu', () {
      expect(
        shouldNotifySessionExpired(lastNoticeDate: null, todayKey: '2026-09-26'),
        isTrue,
      );
      expect(
        shouldNotifySessionExpired(lastNoticeDate: '2026-09-25', todayKey: '2026-09-26'),
        isTrue,
      );
    });

    test('tidak diulang di hari yang sama', () {
      expect(
        shouldNotifySessionExpired(lastNoticeDate: '2026-09-26', todayKey: '2026-09-26'),
        isFalse,
      );
    });
  });
}
