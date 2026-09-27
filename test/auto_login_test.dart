import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/data/auth/auto_login_policy.dart';

void main() {
  final now = DateTime(2026, 9, 26, 21, 0);

  group('pembatas auto login', () {
    test('percobaan pertama selalu diizinkan', () {
      expect(
        AutoLoginPolicy.shouldAttempt(
          lastAttempt: null,
          consecutiveFailures: 0,
          now: now,
        ),
        isTrue,
      );
    });

    test('percobaan beruntun diberi jeda', () {
      expect(
        AutoLoginPolicy.shouldAttempt(
          lastAttempt: now.subtract(const Duration(seconds: 30)),
          consecutiveFailures: 0,
          now: now,
        ),
        isFalse,
      );
      expect(
        AutoLoginPolicy.shouldAttempt(
          lastAttempt: now.subtract(const Duration(minutes: 5)),
          consecutiveFailures: 0,
          now: now,
        ),
        isTrue,
      );
    });

    test('setelah beberapa kali gagal, percobaan berhenti agak lama', () {
      final lastAttempt = now.subtract(const Duration(minutes: 5));
      expect(
        AutoLoginPolicy.shouldAttempt(
          lastAttempt: lastAttempt,
          consecutiveFailures: AutoLoginPolicy.maxFailures,
          now: now,
        ),
        isFalse,
        reason: 'belum lewat masa jeda panjang',
      );
      expect(
        AutoLoginPolicy.shouldAttempt(
          lastAttempt: now.subtract(const Duration(minutes: 45)),
          consecutiveFailures: AutoLoginPolicy.maxFailures,
          now: now,
        ),
        isTrue,
      );
    });

    test('hitungan gagal dimulai ulang setelah jeda panjang', () {
      expect(
        AutoLoginPolicy.failuresAfterGap(
          consecutiveFailures: 3,
          lastAttempt: now.subtract(const Duration(minutes: 45)),
          now: now,
        ),
        0,
      );
      expect(
        AutoLoginPolicy.failuresAfterGap(
          consecutiveFailures: 3,
          lastAttempt: now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        3,
      );
    });
  });
}
