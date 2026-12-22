import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Penjaga sifat "hanya membaca" untuk akun MagangHub.
///
/// Aplikasi tidak boleh mengubah data apa pun di server MagangHub. Satu-satunya
/// permintaan selain GET adalah tiga endpoint autentikasi Kemnaker: login SSO,
/// penyegaran token, dan keluar. Pembaruan aplikasi hanya diizinkan memakai GET
/// ke rilis resmi GitHub secara terpisah tanpa cookie/token Kemnaker.
void main() {
  const allowedPaths = ['/auth/login', '/auth/refresh', '/auth/logout'];
  const kemnakerHosts = [
    'monev.maganghub.kemnaker.go.id',
    'monev-api.maganghub.kemnaker.go.id',
    'account.kemnaker.go.id',
  ];
  const updaterHosts = [
    'api.github.com',
    'github.com',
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
    expect(
      localCalls,
      greaterThanOrEqualTo(4),
      reason: 'Penghapusan data lokal tetap diizinkan',
    );
  });

  test('semua alamat jaringan hanya memakai host resmi Kemnaker atau updater GitHub', () {
    final kemnakerFound = <String>{};
    for (final file in dartFiles()) {
      final normalizedPath = file.path.replaceAll('\\', '/');
      final isUpdaterFile = normalizedPath.contains('/update/');
      final content = file.readAsStringSync();
      for (final match
          in RegExp(r'https?://([a-zA-Z0-9.\-]+)').allMatches(content)) {
        final host = match.group(1)!;
        if (kemnakerHosts.contains(host)) {
          kemnakerFound.add(host);
          continue;
        }
        if (isUpdaterFile && updaterHosts.contains(host)) {
          continue;
        }
        fail('Alamat $host pada $normalizedPath bukan host yang diizinkan');
      }
    }

    expect(kemnakerFound, isNotEmpty, reason: 'Alamat API harus terdefinisi');
  });
}

int _lineNumber(String content, int index) =>
    '\n'.allMatches(content.substring(0, index)).length + 1;
