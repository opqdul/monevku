import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:monevku/data/models.dart';
import 'package:monevku/sync/change_tracker.dart';
import 'package:monevku/widget/widget_payload.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('StatusChangeTracker', () {
    test('membangun snapshot gabungan dari kehadiran (termasuk izin) dan logbook',
        () {
      final snapshot = StatusChangeTracker.buildSnapshot(
        attendance: [
          Attendance(
            id: 1,
            date: DateTime(2026, 12, 21),
            status: 'PRESENT',
            approvalStatus: 'APPROVED',
          ),
          Attendance(
            id: 2,
            date: DateTime(2026, 12, 22),
            status: 'ON_LEAVE',
            approvalStatus: 'APPROVED',
          ),
          Attendance(
            id: 3,
            date: DateTime(2026, 12, 23),
            status: 'PRESENT',
            approvalStatus: 'PENDING',
          ),
        ],
        logs: [
          DailyLog(
            id: 1,
            date: DateTime(2026, 12, 21),
            state: 'APPROVED',
          ),
          DailyLog(
            id: 2,
            date: DateTime(2026, 12, 23),
            state: 'SUBMITTED',
          ),
        ],
      );

      expect(snapshot['2026-12-21'], DayStatusToken.approvedPresent);
      expect(snapshot['2026-12-22'], DayStatusToken.approvedLeave);
      expect(snapshot['2026-12-23'], DayStatusToken.pendingPresent);
    });

    test('baseline kosong tidak memicu notifikasi palsu', () {
      final changes = StatusChangeTracker.diff(
        const {},
        const {'2026-12-22': DayStatusToken.approvedPresent},
      );
      expect(changes, isEmpty);
    });

    test('persetujuan izin tanpa logbook tetap terdeteksi', () {
      final changes = StatusChangeTracker.diff(
        const {'2026-12-22': DayStatusToken.pendingLeave},
        const {'2026-12-22': DayStatusToken.approvedLeave},
      );
      final batch = StatusChangeTracker.summarize(changes);

      expect(changes, hasLength(1));
      expect(batch.urgentMessage, isNull);
      expect(batch.approvedMessage, contains('Izin 22 Des disetujui mentor'));
    });

    test('persetujuan massal dikelompokkan rapi tanpa saling menimpa', () {
      final changes = StatusChangeTracker.diff(
        const {
          '2026-12-21': DayStatusToken.pendingPresent,
          '2026-12-22': DayStatusToken.pendingPresent,
          '2026-12-23': DayStatusToken.pendingPresent,
        },
        const {
          '2026-12-21': DayStatusToken.approvedPresent,
          '2026-12-22': DayStatusToken.approvedPresent,
          '2026-12-23': DayStatusToken.approvedPresent,
        },
      );
      final batch = StatusChangeTracker.summarize(changes);

      expect(batch.approvedMessage, contains('3 kehadiran disetujui mentor'));
      expect(batch.approvedMessage, contains('21 Des'));
      expect(batch.approvedMessage, contains('23 Des'));
    });

    test('status perlu tindakan / ditolak dipisah sebagai notifikasi mendesak',
        () {
      final changes = StatusChangeTracker.diff(
        const {
          '2026-12-21': DayStatusToken.pendingPresent,
          '2026-12-22': DayStatusToken.pendingPresent,
        },
        const {
          '2026-12-21': DayStatusToken.approvedPresent,
          '2026-12-22': DayStatusToken.needAction,
        },
      );
      final batch = StatusChangeTracker.summarize(changes);

      expect(batch.urgentMessage, contains('22 Des'));
      expect(batch.urgentMessage, contains('perlu diperbaiki'));
      expect(batch.approvedMessage, contains('21 Des'));
    });
  });

  group('ClaimWindowNotice', () {
    test('tidak muncul jika periode sudah diajukan secara resmi', () {
      final notice = ClaimWindowNotice.evaluate(
        periodIndex: 3,
        claim: const ClaimSummary(
          id: 99,
          totalWorkingDays: 20,
          presentDays: 19,
          paidLeaveDays: 0,
          unpaidLeaveDays: 0,
          absentDays: 0,
          rejectedDays: 0,
          missingDays: 1,
          payableDays: 19,
        ),
        readiness: ClaimsReadiness(
          ready: true,
          windowOpensAt: DateTime.utc(2026, 12, 20, 9),
          windowClosesAt: DateTime.utc(2026, 12, 22, 16, 59),
          blockers: const [],
        ),
        nowUtc: DateTime.utc(2026, 12, 21, 5),
      );
      expect(notice, isNull);
    });

    test('muncul sebagai siap diajukan ketika jendela buka dan tanpa hambatan',
        () {
      final notice = ClaimWindowNotice.evaluate(
        periodIndex: 4,
        claim: null,
        readiness: ClaimsReadiness(
          ready: true,
          windowOpensAt: DateTime.utc(2027, 1, 20, 9),
          windowClosesAt: DateTime.utc(2027, 1, 22, 16, 59),
          blockers: const [],
        ),
        nowUtc: DateTime.utc(2027, 1, 20, 10),
      );

      expect(notice, isNotNull);
      expect(notice!.isWindowOpen, isTrue);
      expect(notice.isReady, isTrue);
      expect(notice.windowKey, 'p4_2027-01-20');
    });

    test('muncul peringatan persiapan 48 jam sebelum buka bila evaluasi belum selesai',
        () {
      final notice = ClaimWindowNotice.evaluate(
        periodIndex: 4,
        claim: null,
        readiness: ClaimsReadiness(
          ready: false,
          windowOpensAt: DateTime.utc(2027, 1, 20, 9),
          windowClosesAt: DateTime.utc(2027, 1, 22, 16, 59),
          blockers: const [
            'Pengajuan hanya dapat dikirim dalam periode pengajuan.',
            'Evaluasi bulanan untuk periode ini belum diselesaikan.',
          ],
        ),
        nowUtc: DateTime.utc(2027, 1, 19, 9),
      );

      expect(notice, isNotNull);
      expect(notice!.isWindowOpen, isFalse);
      expect(notice.subtitle, contains('Evaluasi bulanan'));
    });

    test('tidak muncul bila jendela masih lebih dari 48 jam ke depan', () {
      final notice = ClaimWindowNotice.evaluate(
        periodIndex: 4,
        claim: null,
        readiness: ClaimsReadiness(
          ready: false,
          windowOpensAt: DateTime.utc(2027, 1, 20, 9),
          windowClosesAt: DateTime.utc(2027, 1, 22, 16, 59),
          blockers: const [
            'Evaluasi bulanan untuk periode ini belum diselesaikan.',
          ],
        ),
        nowUtc: DateTime.utc(2026, 12, 23, 4),
      );

      expect(notice, isNull);
    });
  });

  group('WidgetPayload dateKey WIB', () {
    test('menyertakan dateKey YYYY-MM-DD WIB untuk deteksi pergantian hari', () {
      final profile = Profile(
        id: 'p1',
        name: 'Peserta Uji',
        startDate: DateTime(2026, 9, 21),
        endDate: DateTime(2027, 3, 20),
        regencyCode: '3271',
        provinceCode: '32',
        regencyName: 'KOTA BOGOR',
        offDays: const ['SATURDAY', 'SUNDAY'],
      );
      // 2026-12-22 18:00 UTC = 2026-12-23 01:00 WIB
      final payload = WidgetPayload.build(
        profile: profile,
        home: null,
        logs: const [],
        attendance: const [],
        holidays: const [],
        now: DateTime.utc(2026, 12, 22, 18, 0),
      );

      expect(payload.dateKey, '2026-12-23');
      expect(payload.toMap()['dateKey'], '2026-12-23');
    });
  });
}
