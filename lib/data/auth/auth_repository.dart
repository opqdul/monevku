import 'package:webview_flutter/webview_flutter.dart';

import '../api/monev_api.dart';
import '../local/credentials_store.dart';
import '../local/read_store.dart';

class AuthRepository {
  AuthRepository(this._api);

  final MonevApi _api;

  /// Login langsung lewat API (tanpa browser) memakai kredensial SIAPkerja.
  Future<bool> loginWithCredentials(String username, String password) =>
      _api.loginWithCredentials(username, password);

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
    await _api.logout();
    await WebViewCookieManager().clearCookies();
    await ReadStore.instance.clear();
    await CredentialsStore.instance.clear();
  }

  /// Keluar tanpa menghapus kredensial tersimpan, berguna untuk ganti tampilan
  /// tanpa mengetik ulang. Tetap membersihkan sesi WebView.
  Future<void> logoutKeepCredentials() async {
    await _api.logout();
    await WebViewCookieManager().clearCookies();
    await ReadStore.instance.clear();
  }
}
