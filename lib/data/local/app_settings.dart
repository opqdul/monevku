import 'package:shared_preferences/shared_preferences.dart';

/// Pengaturan yang disimpan di perangkat.
class AppSettings {
  const AppSettings._();

  static const umkOverrideKey = 'umk_override';
  static const fullScreenAlarmKey = 'full_screen_alarm';
  static const skippedUpdateVersionKey = 'skipped_update_version';
  static const lastUpdateCheckKey = 'last_update_check_at';

  /// Acuan upah minimum yang diisi manual pengguna, null kalau belum diatur.
  static Future<int?> umkOverride() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final value = prefs.getInt(umkOverrideKey);
    return value != null && value > 0 ? value : null;
  }

  static Future<void> setUmkOverride(int? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null || value <= 0) {
      await prefs.remove(umkOverrideKey);
    } else {
      await prefs.setInt(umkOverrideKey, value);
    }
  }

  /// Apakah mode alarm layar penuh (seperti jam beker) diaktifkan.
  static Future<bool> fullScreenAlarmEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getBool(fullScreenAlarmKey) ?? false;
  }

  static Future<void> setFullScreenAlarmEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(fullScreenAlarmKey, enabled);
  }

  static Future<String?> skippedUpdateVersion() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(skippedUpdateVersionKey);
    return value == null || value.isEmpty ? null : value;
  }

  static Future<void> setSkippedUpdateVersion(String? version) async {
    final prefs = await SharedPreferences.getInstance();
    if (version == null || version.isEmpty) {
      await prefs.remove(skippedUpdateVersionKey);
    } else {
      await prefs.setString(skippedUpdateVersionKey, version);
    }
  }

  static Future<DateTime?> lastUpdateCheckAt() async {
    final prefs = await SharedPreferences.getInstance();
    return DateTime.tryParse(prefs.getString(lastUpdateCheckKey) ?? '');
  }

  static Future<void> setLastUpdateCheckAt(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(lastUpdateCheckKey, time.toIso8601String());
  }
}
