import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Penjaga sifat "hanya membaca" untuk akun MagangHub.
///
/// Aplikasi tidak boleh mengubah data apa pun di server. Satu-satunya permintaan
/// selain GET adalah tiga endpoint autentikasi: login SSO, penyegaran token, dan keluar.
/// Kalau ada yang menambah permintaan tulis baru, pengujian ini gagal.
void main() {
  const allowedPaths = ['/auth/login', '/auth/refresh', '/auth/logout'];
  const allowedHosts = [
    'monev.maganghub.kemnaker.go.id',
    'monev-api.maganghub.kemnaker.go.id',
    'account.kemnaker.go.id',
  ];

  final methodPattern = RegExp(r'\.(post|put|patch|delete)\s*[<(]');

  List<File> dartFiles() => Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((item) => item.path.endsWith('.dart'))
      .toList();

  test('hanya endpoint autentikasi yang menerima permintaan tulis', () {
    final offenders = <String>[];
    var authCalls = 0;
    var localCalls = 0;

    for (final file in dartFiles()) {
      final content = file.readAsStringSync();
      for (final match in methodPattern.allMatches(content)) {
        final start = match.start - 40 < 0 ? 0 : match.start - 40;
        final end =
            match.end + 200 > content.length ? content.length : match.end + 200;
        final window = content.substring(start, end);

        if (window.contains('_storage.') || window.contains('_dir.')) {
          localCalls++;
          continue;
        }
        if (allowedPaths.any(window.contains)) {
          authCalls++;
          continue;
        }
        offenders.add('${file.path}:${_lineNumber(content, match.start)}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason: 'Ada permintaan tulis di luar endpoint autentikasi: $offenders',
    );
    expect(authCalls, 3, reason: 'Harus tepat tiga permintaan autentikasi');
    expect(localCalls, greaterThanOrEqualTo(4),
        reason: 'Penghapusan data lokal tetap diizinkan');
  });

  test('semua alamat jaringan memakai host resmi', () {
    final hosts = <String>{};
    for (final file in dartFiles()) {
      final content = file.readAsStringSync();
      for (final match
          in RegExp(r'https?://([a-zA-Z0-9.\-]+)').allMatches(content)) {
        hosts.add(match.group(1)!);
      }
    }

    expect(hosts, isNotEmpty, reason: 'Alamat API harus terdefinisi');
    for (final host in hosts) {
      expect(
        allowedHosts.contains(host),
        isTrue,
        reason: 'Alamat $host bukan host resmi Kemnaker',
      );
    }
  });
}

int _lineNumber(String content, int index) =>
    '\n'.allMatches(content.substring(0, index)).length + 1;
