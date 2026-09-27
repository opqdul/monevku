import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/core/calc.dart';

void main() {
  group('keputusan pengingat logbook', () {
    ReminderDecision decide({
      int nowHour = 19,
      int nowMinute = 0,
      int reminderHour = 19,
      int reminderMinute = 0,
      bool alreadyReminded = false,
      bool offDay = false,
      bool hasLog = false,
    }) =>
        LogbookReminder.decide(
          nowMinutes: nowHour * 60 + nowMinute,
          reminderMinutes: reminderHour * 60 + reminderMinute,
          alreadyRemindedToday: alreadyReminded,
          offDay: offDay,
          hasLogToday: hasLog,
        );

    test('dikirim saat tepat waktu dan logbook belum diisi', () {
      expect(decide(), ReminderDecision.send);
    });

    test('menit pengingat dihormati, bukan dibulatkan ke jam', () {
      // Kasus yang dilaporkan: pengingat 08:40 tidak boleh menjadi 08:00.
      expect(
        decide(nowHour: 8, nowMinute: 0, reminderHour: 8, reminderMinute: 40),
        ReminderDecision.tooEarly,
      );
      expect(
        decide(nowHour: 8, nowMinute: 39, reminderHour: 8, reminderMinute: 40),
        ReminderDecision.tooEarly,
      );
      expect(
        decide(nowHour: 8, nowMinute: 40, reminderHour: 8, reminderMinute: 40),
        ReminderDecision.send,
      );
    });

    test('tugas latar yang tertunda tetap boleh mengirim pengingat', () {
      expect(
        decide(nowHour: 8, nowMinute: 55, reminderHour: 8, reminderMinute: 40),
        ReminderDecision.send,
        reason: 'tugas latar sering ditunda beberapa menit',
      );
      expect(decide(nowHour: 22, reminderMinute: 0), ReminderDecision.send);
    });

    test('belum waktunya tidak dikirim', () {
      expect(
        decide(nowHour: 18, nowMinute: 30, reminderHour: 19),
        ReminderDecision.tooEarly,
      );
      expect(
        decide(nowHour: 7, nowMinute: 0, reminderHour: 19),
        ReminderDecision.tooEarly,
      );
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

    test('waktu dihitung dalam menit sejak tengah malam', () {
      expect(LogbookReminder.minutesOf(DateTime(2026, 9, 26, 8, 40)), 520);
      expect(LogbookReminder.minutesOf(DateTime(2026, 9, 26, 0, 0)), 0);
      expect(LogbookReminder.minutesOf(DateTime(2026, 9, 26, 23, 59)), 1439);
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
