/// Pembatas percobaan auto login.
///
/// Sesi bisa berakhir kapan saja (token kedaluwarsa atau sesi dicabut dari
/// perangkat lain). Supaya pemakaian terasa mulus tanpa mengganggu server,
/// percobaan dibatasi: beri jeda antar percobaan, dan setelah beberapa kali
/// gagal berhenti dulu agak lama supaya tidak mengunci akun.
class AutoLoginPolicy {
  const AutoLoginPolicy._();

  static const minGap = Duration(minutes: 2);
  static const maxFailures = 3;
  static const cooldown = Duration(minutes: 30);

  static bool shouldAttempt({
    required DateTime? lastAttempt,
    required int consecutiveFailures,
    required DateTime now,
  }) {
    if (lastAttempt == null) return true;
    final gap = now.difference(lastAttempt);
    if (consecutiveFailures >= maxFailures) return gap >= cooldown;
    return gap >= minGap;
  }

  /// Setelah jeda panjang, hitungan kegagalan dimulai dari nol lagi supaya
  /// percobaan berikutnya tidak langsung terkunci.
  static int failuresAfterGap({
    required int consecutiveFailures,
    required DateTime? lastAttempt,
    required DateTime now,
  }) {
    if (lastAttempt == null) return consecutiveFailures;
    return now.difference(lastAttempt) >= cooldown ? 0 : consecutiveFailures;
  }
}
