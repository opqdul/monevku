import 'package:shared_preferences/shared_preferences.dart';

/// Pengaturan yang disimpan di perangkat.
class AppSettings {
  const AppSettings._();

  static const umkOverrideKey = 'umk_override';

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
}
