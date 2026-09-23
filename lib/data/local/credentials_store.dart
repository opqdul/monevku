import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Menyimpan kredensial SIAPkerja di penyimpanan terenkripsi Android Keystore.
/// Hanya dipakai untuk mengisi otomatis formulir login resmi, tidak pernah dikirim
/// ke API mana pun oleh aplikasi ini.
class CredentialsStore {
  CredentialsStore._();

  static final CredentialsStore instance = CredentialsStore._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static const _keyUsername = 'sso_username';
  static const _keyPassword = 'sso_password';
  static const _keyRemember = 'sso_remember';

  Future<bool> isRememberEnabled() async =>
      await _storage.read(key: _keyRemember) == 'true';

  Future<(String, String)?> read() async {
    final username = await _storage.read(key: _keyUsername);
    final password = await _storage.read(key: _keyPassword);
    if (username == null || password == null || username.isEmpty) return null;
    return (username, password);
  }

  Future<void> save(String username, String password) async {
    await _storage.write(key: _keyUsername, value: username);
    await _storage.write(key: _keyPassword, value: password);
    await _storage.write(key: _keyRemember, value: 'true');
  }

  Future<void> clear() async {
    await _storage.delete(key: _keyUsername);
    await _storage.delete(key: _keyPassword);
    await _storage.delete(key: _keyRemember);
  }
}
