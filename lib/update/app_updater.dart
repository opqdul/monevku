import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../data/local/app_settings.dart';
import '../sync/native_bridge.dart';

/// Repositori rilis resmi GitHub untuk pembaruan dalam aplikasi (hanya GET,
/// terpisah total dari klien & cookie Kemnaker).
const githubReleasesLatestApi =
    'https://api.github.com/repos/opqdul/monevku/releases/latest';
const githubReleasesWebUrl = 'https://github.com/opqdul/monevku/releases';

class AppRelease {
  const AppRelease({
    required this.version,
    required this.tagName,
    required this.title,
    required this.notes,
    required this.htmlUrl,
    required this.assetName,
    required this.downloadUrl,
    required this.sizeBytes,
    this.publishedAt,
  });

  final String version;
  final String tagName;
  final String title;
  final String notes;
  final String htmlUrl;
  final String assetName;
  final String downloadUrl;
  final int sizeBytes;
  final DateTime? publishedAt;

  String get sizeLabel {
    if (sizeBytes <= 0) return '';
    final mb = sizeBytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    this.available,
    this.error,
  });

  final String currentVersion;
  final AppRelease? available;
  final String? error;

  bool get hasUpdate => available != null;
}

/// Pemeriksa & pengunduh pembaruan dalam aplikasi bergaya Morphe:
/// - Memeriksa rilis terbaru dari GitHub Actions / GitHub Releases (GET saja).
/// - Memilih APK sesuai arsitektur perangkat (`arm64-v8a` atau `universal`).
/// - Mengunduh ke cache aplikasi lalu memanggil pemasang APK resmi Android.
class AppUpdater {
  AppUpdater._();

  static final AppUpdater instance = AppUpdater._();

  static const _autoCheckInterval = Duration(hours: 3);

  /// Klien terpisah tanpa cookie/token Kemnaker agar data sesi tidak pernah
  /// keluar ke domain lain.
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'MonevKu-Android-Updater',
      },
    ),
  );

  /// Membandingkan dua versi semantik (`0.2.0` vs `0.1.5`).
  /// Mengembalikan >0 bila [latest] lebih baru dari [current].
  static int compareVersions(String latest, String current) {
    List<int> parse(String raw) {
      final clean = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
      return clean
          .split('.')
          .map((part) => int.tryParse(part) ?? 0)
          .toList(growable: false);
    }

    final a = parse(latest);
    final b = parse(current);
    final len = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < len; i++) {
      final av = i < a.length ? a[i] : 0;
      final bv = i < b.length ? b[i] : 0;
      if (av != bv) return av.compareTo(bv);
    }
    return 0;
  }

  /// Memilih berkas APK terbaik berdasarkan daftar ABI perangkat.
  static Map<String, dynamic>? selectBestAsset(
    List<Map<String, dynamic>> assets,
    List<String> supportedAbis,
  ) {
    final apks = assets
        .where(
          (item) =>
              (item['name'] as String? ?? '').toLowerCase().endsWith('.apk') &&
              (item['browser_download_url'] as String? ?? '')
                  .startsWith('https://'),
        )
        .toList(growable: false);
    if (apks.isEmpty) return null;

    final prefersArm64 = supportedAbis.any((abi) => abi.contains('arm64'));
    if (prefersArm64) {
      for (final asset in apks) {
        if ((asset['name'] as String).toLowerCase().contains('arm64')) {
          return asset;
        }
      }
    }
    for (final asset in apks) {
      if ((asset['name'] as String).toLowerCase().contains('universal')) {
        return asset;
      }
    }
    return apks.first;
  }

  /// Memeriksa pembaruan terbaru. Jika [manual] false, dibatasi maks 1x/3 jam
  /// dan menghormati versi yang sudah dilewati pengguna.
  Future<UpdateCheckResult> check({bool manual = false}) async {
    final nativeVersion = await NativeBridge.tryAppVersion();
    if (nativeVersion != null) {
      await AppSettings.setCachedAppVersion(nativeVersion);
    }
    final cachedVersion = nativeVersion ?? await AppSettings.cachedAppVersion();
    if (!manual && cachedVersion == null) {
      // Di isolate latar sebelum aplikasi pernah terbuka di foreground, hindari
      // perbandingan versi agar tidak memicu notifikasi palsu.
      return const UpdateCheckResult(currentVersion: '');
    }
    final current = cachedVersion ?? await NativeBridge.appVersion();
    if (!manual) {
      final last = await AppSettings.lastUpdateCheckAt();
      if (last != null &&
          DateTime.now().difference(last) < _autoCheckInterval) {
        return UpdateCheckResult(currentVersion: current);
      }
    }

    try {
      final res = await _dio.get<Map<String, dynamic>>(githubReleasesLatestApi);
      await AppSettings.setLastUpdateCheckAt(DateTime.now());
      final data = res.data;
      if (data == null) {
        return UpdateCheckResult(currentVersion: current);
      }
      final tag = (data['tag_name'] as String? ?? '').trim();
      final latestVersion = tag.replaceFirst(RegExp(r'^[vV]'), '');
      if (latestVersion.isEmpty || compareVersions(latestVersion, current) <= 0) {
        return UpdateCheckResult(currentVersion: current);
      }

      if (!manual) {
        final skipped = await AppSettings.skippedUpdateVersion();
        if (skipped == latestVersion) {
          return UpdateCheckResult(currentVersion: current);
        }
      }

      final rawAssets = (data['assets'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .toList(growable: false) ??
          const <Map<String, dynamic>>[];
      final abis = await NativeBridge.supportedAbis();
      final picked = selectBestAsset(rawAssets, abis);
      if (picked == null) {
        return UpdateCheckResult(currentVersion: current);
      }

      final release = AppRelease(
        version: latestVersion,
        tagName: tag,
        title: (data['name'] as String? ?? tag).trim(),
        notes: (data['body'] as String? ?? '').trim(),
        htmlUrl: (data['html_url'] as String? ?? githubReleasesWebUrl).trim(),
        assetName: picked['name'] as String,
        downloadUrl: picked['browser_download_url'] as String,
        sizeBytes: (picked['size'] as num?)?.toInt() ?? 0,
        publishedAt: DateTime.tryParse(data['published_at'] as String? ?? ''),
      );
      return UpdateCheckResult(currentVersion: current, available: release);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 404) {
        return UpdateCheckResult(
          currentVersion: current,
          error: 'Rilis belum tersedia atau repositori masih privat.',
        );
      }
      return UpdateCheckResult(
        currentVersion: current,
        error: 'Gagal memeriksa pembaruan. Periksa koneksi internet.',
      );
    } catch (_) {
      return UpdateCheckResult(
        currentVersion: current,
        error: 'Gagal memeriksa pembaruan.',
      );
    }
  }

  /// Mengunduh APK rilis ke direktori sementara aplikasi dan memicu pemasang.
  Future<String> downloadApk(
    AppRelease release, {
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final temp = await getTemporaryDirectory();
    final updateDir = Directory('${temp.path}/updates');
    if (!await updateDir.exists()) {
      await updateDir.create(recursive: true);
    }
    final safeName = release.assetName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final filePath = '${updateDir.path}/$safeName';
    await _dio.download(
      release.downloadUrl,
      filePath,
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
      options: Options(
        receiveTimeout: const Duration(minutes: 5),
        headers: const {'Accept': 'application/octet-stream'},
      ),
    );
    final downloaded = File(filePath);
    if (!await downloaded.exists() || await downloaded.length() <= 0) {
      throw const FileSystemException('Berkas APK kosong setelah diunduh');
    }
    return filePath;
  }

  Future<void> skipVersion(String version) =>
      AppSettings.setSkippedUpdateVersion(version);
}
