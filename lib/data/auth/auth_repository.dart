import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../sync/sync_tasks.dart';
import '../api/monev_api.dart';
import '../local/credentials_store.dart';
import '../local/read_store.dart';
import 'auto_login_policy.dart';

class AuthRepository {
  AuthRepository(this._api);

  final MonevApi _api;

  /// Login langsung lewat API (tanpa browser) memakai kredensial SIAPkerja.
  Future<bool> loginWithCredentials(String username, String password) async {
    final ok = await _api.loginWithCredentials(username, password);
    if (ok) {
      // Login manual berarti pengguna hadir, jadi status keluar sengaja dilepas
      // dan hitungan gagal auto login dimulai dari nol lagi.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(signedOutIntentionalKey, false);
      await prefs.setInt(autoLoginFailuresKey, 0);
    }
    return ok;
  }

  /// Login ulang otomatis memakai kredensial tersimpan.
  ///
  /// Dipakai saat sesi berakhir sendiri (token kedaluwarsa atau sesi dicabut),
  /// supaya pengguna tidak dilempar ke formulir masuk. Setelah keluar sengaja
  /// fitur ini tidak jalan, supaya pengguna tetap bisa ganti akun.
  Future<bool> autoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getBool(signedOutIntentionalKey) == true) return false;

    final saved = await CredentialsStore.instance.read();
    if (saved == null) return false;

    final now = DateTime.now();
    final lastAttempt =
        DateTime.tryParse(prefs.getString(autoLoginLastAttemptKey) ?? '');
    final failures = AutoLoginPolicy.failuresAfterGap(
      consecutiveFailures: prefs.getInt(autoLoginFailuresKey) ?? 0,
      lastAttempt: lastAttempt,
      now: now,
    );
    if (!AutoLoginPolicy.shouldAttempt(
      lastAttempt: lastAttempt,
      consecutiveFailures: failures,
      now: now,
    )) {
      return false;
    }

    await prefs.setString(autoLoginLastAttemptKey, now.toIso8601String());
    final ok = await _api.loginWithCredentials(saved.$1, saved.$2);
    if (ok) {
      await prefs.setInt(autoLoginFailuresKey, 0);
      await prefs.setString(
        autoLoginLastSuccessKey,
        DateTime.now().toIso8601String(),
      );
    } else {
      await prefs.setInt(autoLoginFailuresKey, failures + 1);
    }
    return ok;
  }

  /// Cadangan: alamat otorisasi untuk dibuka di WebView kalau jalur API gagal.
  Future<String> startLogin() => _api.loginUrl();

  Future<bool> completeLogin(String code, String state) async {
    final token = await _api.exchangeCode(code, state);
    return token != null;
  }

  Future<bool> restoreSession() async {
    try {
      return await _api.refresh();
    } catch (_) {
      return false;
    }
  }

  /// Keluar sepenuhnya: sesi API dihapus, cookie WebView dibersihkan supaya akun
  /// SIAPkerja tidak langsung masuk otomatis saat orang lain mau memakai aplikasi.
  /// Kredensial tersimpan juga dihapus.
  Future<void> logout() async {
    await _markSignedOut();
    await _api.logout();
    await WebViewCookieManager().clearCookies();
    await ReadStore.instance.clear();
    await CredentialsStore.instance.clear();
  }

  /// Keluar tanpa menghapus kredensial tersimpan, berguna untuk ganti akun.
  /// Tetap membersihkan sesi WebView.
  Future<void> logoutKeepCredentials() async {
    await _markSignedOut();
    await _api.logout();
    await WebViewCookieManager().clearCookies();
    await ReadStore.instance.clear();
  }

  Future<void> _markSignedOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(signedOutIntentionalKey, true);
    await prefs.setInt(autoLoginFailuresKey, 0);
  }
}
