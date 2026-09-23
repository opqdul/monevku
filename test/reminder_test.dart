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
    }) =>
        LogbookReminder.decide(
          nowHour: nowHour,
          reminderHour: reminderHour,
          alreadyRemindedToday: alreadyReminded,
          offDay: offDay,
          hasLogToday: hasLog,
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
  });
}
