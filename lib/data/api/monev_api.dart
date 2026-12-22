import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

const monevWebOrigin = 'https://monev.maganghub.kemnaker.go.id';
const monevApiBase = 'https://monev-api.maganghub.kemnaker.go.id/api/v1/';
const ssoBase = 'https://account.kemnaker.go.id';

const _skipAuthHeader = 'X-Skip-Auth';
const _retriedFlag = 'retried-after-refresh';

/// Penampung callback pemulihan sesi. Dipakai karena interceptor dipasang
/// sebelum objek MonevApi-nya ada.
class _SessionLostHandler {
  Future<bool> Function()? callback;

  Future<bool> call() async {
    final handler = callback;
    if (handler == null) return false;
    try {
      return await handler();
    } catch (_) {
      return false;
    }
  }
}

/// Menyatukan penyegaran token saat beberapa permintaan paralel menerima 401
/// secara bersamaan, mencegah badai refresh/auto-login.
class _RefreshCoordinator {
  Future<String?>? _inFlight;

  Future<String?> run(Future<String?> Function() action) {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = action().whenComplete(() => _inFlight = null);
    _inFlight = future;
    return future;
  }
}

// Beberapa layanan Kemnaker memeriksa User-Agent, jadi dipakai UA browser yang wajar.
const browserUserAgent =
    'Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/120.0.0.0 Mobile Safari/537.36';

bool isMonevCallbackUrl(String url) {
  final uri = Uri.tryParse(url);
  return uri != null &&
      uri.host == 'monev.maganghub.kemnaker.go.id' &&
      uri.path.startsWith('/sso/callback');
}

class TokenStore {
  String? token;
  int expiresAtMillis = 0;

  void set(String jwt) {
    token = jwt;
    expiresAtMillis = _expiryFromJwt(jwt);
  }

  void clear() {
    token = null;
    expiresAtMillis = 0;
  }

  static int _expiryFromJwt(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length < 2) return 0;
      final payload =
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final map = jsonDecode(payload) as Map<String, dynamic>;
      final exp = (map['exp'] as num?)?.toInt();
      if (exp != null && exp > 0) return exp * 1000;
      final ttl = (map['ttl'] as num?)?.toInt() ?? 0;
      if (ttl <= 0) return 0;
      return DateTime.now().millisecondsSinceEpoch + ttl * 1000;
    } catch (_) {
      return 0;
    }
  }
}

class MonevApi {
  MonevApi._(
    this._dio,
    this._refreshDio,
    this._ssoDio,
    this.tokenStore,
    this.cookieJar,
    this.ssoCookieJar,
    this._sessionLost,
    this._refreshCoordinator,
  );

  final Dio _dio;
  final Dio _refreshDio;
  final Dio _ssoDio;
  final TokenStore tokenStore;
  final PersistCookieJar cookieJar;
  final PersistCookieJar ssoCookieJar;
  final _SessionLostHandler _sessionLost;
  final _RefreshCoordinator _refreshCoordinator;

  /// Dipanggil saat token tidak bisa diperpanjang. Kalau berhasil memulihkan
  /// sesi (misalnya lewat login ulang memakai kredensial tersimpan), permintaan
  /// yang gagal akan dicoba lagi.
  set onSessionLost(Future<bool> Function()? handler) =>
      _sessionLost.callback = handler;

  static Future<MonevApi> create() async {
    final sessionLost = _SessionLostHandler();
    final coordinator = _RefreshCoordinator();
    final dir = await getApplicationSupportDirectory();
    final cookieJar =
        PersistCookieJar(storage: FileStorage('${dir.path}/cookies'));
    final ssoCookieJar =
        PersistCookieJar(storage: FileStorage('${dir.path}/cookies_sso'));
    final tokenStore = TokenStore();

    // Klien terpisah untuk perpanjang token, dibuat lebih dulu supaya bisa dipakai
    // oleh interceptor di klien utama tanpa risiko antrean yang mengunci diri sendiri.
    final refreshDio = Dio(_baseOptions());
    refreshDio.interceptors.add(CookieManager(cookieJar));

    // Klien untuk domain SSO, memakai cookie jar sendiri (sesi SIAPkerja).
    final ssoDio = Dio(
      BaseOptions(
        baseUrl: ssoBase,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'User-Agent': browserUserAgent,
          'Accept': 'application/json, text/html, */*',
        },
      ),
    );
    ssoDio.interceptors.add(CookieManager(ssoCookieJar));

    final dio = Dio(_baseOptions());
    dio.interceptors.add(CookieManager(cookieJar));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.headers.remove(_skipAuthHeader) != null) {
            options.headers.remove('Authorization');
          } else {
            final token = tokenStore.token;
            if (token != null) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final options = error.requestOptions;
          final alreadyRetried = options.extra[_retriedFlag] == true;
          if (error.response?.statusCode == 401 && !alreadyRetried) {
            final refreshed = await coordinator.run(() async {
              final next = await _refreshTokenWith(refreshDio, tokenStore);
              if (next != null) return next;
              return await sessionLost.call() ? tokenStore.token : null;
            });
            if (refreshed != null) {
              try {
                final retry = options;
                retry.extra[_retriedFlag] = true;
                retry.headers['Authorization'] = 'Bearer $refreshed';
                final response = await dio.fetch(retry);
                return handler.resolve(response);
              } catch (_) {
                // jatuh ke error asli
              }
            }
          }
          handler.next(error);
        },
      ),
    );

    return MonevApi._(
      dio,
      refreshDio,
      ssoDio,
      tokenStore,
      cookieJar,
      ssoCookieJar,
      sessionLost,
      coordinator,
    )..enableDebugLogging();
  }

  /// Mencatat permintaan dan balasan di mode debug. Isi balasan sensitif
  /// (login, callback, refresh) tidak pernah dicatat.
  static Interceptor debugLogger() => InterceptorsWrapper(
        onRequest: (options, handler) {
          debugPrint('[api] ${options.method} ${options.uri}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          final path = response.requestOptions.uri.path;
          final body =
              sensitivePath(path) ? '(disembunyikan)' : '${response.data}';
          debugPrint(
            '[api] ${response.statusCode} $path '
            '${body.length > 300 ? body.substring(0, 300) : body}',
          );
          handler.next(response);
        },
        onError: (error, handler) {
          final path = error.requestOptions.uri.path;
          final body = sensitivePath(path)
              ? '(disembunyikan)'
              : '${error.response?.data}';
          debugPrint(
            '[api] ${error.response?.statusCode ?? '-'} $path '
            '${error.message} ${body.length > 200 ? body.substring(0, 200) : body}',
          );
          handler.next(error);
        },
      );

  static bool sensitivePath(String path) =>
      path.contains('callback') ||
      path.contains('refresh') ||
      path.contains('login');

  void enableDebugLogging() {
    if (!kDebugMode) return;
    _dio.interceptors.add(debugLogger());
    _ssoDio.interceptors.add(debugLogger());
  }

  /// Login langsung lewat API, tanpa browser.
  Future<bool> loginWithCredentials(String username, String password) async {
    try {
      final loginRes = await _ssoDio.post<dynamic>(
        '/auth/login',
        data: {'username': username.trim(), 'password': password},
        options: Options(
          contentType: Headers.jsonContentType,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      final loginData = loginRes.data;
      final rejected = loginData is Map &&
          loginData['data'] is Map &&
          loginData['data']['authenticated'] == false;
      if (rejected) return false;

      final authUrl = await _authorizeUrl();
      if (authUrl == null) return false;

      final authorize = await _ssoDio.get<dynamic>(
        authUrl,
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
      final location = authorize.headers.value('location');
      if (location == null) return false;

      final callbackUri = Uri.tryParse(location);
      final code = callbackUri?.queryParameters['code'];
      final state = callbackUri?.queryParameters['state'];
      if (code == null || state == null) return false;

      return await exchangeCode(code, state) != null;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _authorizeUrl() async {
    final res = await _dio.get<String>(
      '/auth/login',
      options: Options(
        responseType: ResponseType.plain,
        headers: {_skipAuthHeader: 'true'},
      ),
    );
    final raw = (res.data ?? '').trim();
    final cleaned = raw.replaceAll('"', '');
    return cleaned.startsWith('https://') ? cleaned : null;
  }

  static BaseOptions _baseOptions() => BaseOptions(
        baseUrl: monevApiBase,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Origin': monevWebOrigin,
          'Referer': '$monevWebOrigin/',
          'User-Agent': browserUserAgent,
          'Accept': 'application/json, text/plain, */*',
        },
      );

  static String? _extractAccessToken(Map<String, dynamic>? data) {
    if (data == null) return null;
    final direct = data['access_token'];
    if (direct is String && direct.isNotEmpty) return direct;
    final nested = data['data'];
    if (nested is Map<String, dynamic>) {
      final inner = nested['access_token'];
      if (inner is String && inner.isNotEmpty) return inner;
    }
    return null;
  }

  static Future<String?> _refreshTokenWith(
    Dio refreshDio,
    TokenStore store,
  ) async {
    try {
      final res = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        options: Options(
          receiveTimeout: const Duration(seconds: 15),
          headers: {_skipAuthHeader: 'true'},
        ),
      );
      final token = _extractAccessToken(res.data);
      if (token != null) {
        store.set(token);
        return token;
      }
      store.clear();
    } catch (_) {
      store.clear();
    }
    return null;
  }

  Future<bool> refresh() async =>
      await _refreshCoordinator
          .run(() => _refreshTokenWith(_refreshDio, tokenStore)) !=
      null;

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } catch (_) {}
    tokenStore.clear();
    await cookieJar.deleteAll();
    // Bersihkan juga sesi SSO SIAPkerja agar ganti akun tidak otomatis masuk
    // kembali ke akun lama.
    await ssoCookieJar.deleteAll();
  }

  Future<String> loginUrl() async {
    final res = await _dio.get<String>(
      '/auth/login',
      options: Options(
        responseType: ResponseType.plain,
        headers: {_skipAuthHeader: 'true'},
      ),
    );
    final raw = (res.data ?? '').trim();
    return raw.replaceAll('"', '');
  }

  Future<String?> exchangeCode(String code, String state) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/auth/login/callback',
      queryParameters: {'code': code, 'state': state},
      options: Options(headers: {_skipAuthHeader: 'true'}),
    );
    final token = _extractAccessToken(res.data);
    if (token != null) {
      tokenStore.set(token);
      return token;
    }
    return null;
  }

  Future<Map<String, dynamic>> me() async {
    final res = await _dio.get<Map<String, dynamic>>('/users/me');
    return _data(res);
  }

  Future<Map<String, dynamic>> home() async {
    final res = await _dio.get<Map<String, dynamic>>('/users/me/home');
    return _data(res);
  }

  Future<DateTime> serverTime() async {
    final res = await _dio.get<Map<String, dynamic>>('/system/time');
    final raw = _data(res)['datetime'] as String?;
    return DateTime.tryParse(raw ?? '')?.toUtc() ?? DateTime.now().toUtc();
  }

  Future<List<Map<String, dynamic>>> attendances({
    required String participantId,
    required DateTime start,
    required DateTime end,
    int limit = 500,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/attendances',
      queryParameters: {
        'participant_id': participantId,
        'start_date': _dateString(start),
        'end_date': _dateString(end),
        'limit': limit,
      },
    );
    return _rawList(res);
  }

  Future<List<Map<String, dynamic>>> dailyLogs({
    required String participantId,
    required DateTime monthStart,
    int limit = 100,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/daily-logs',
      queryParameters: {
        'participant_id': participantId,
        'date': _dateString(monthStart),
        'limit': limit,
      },
    );
    return _rawList(res);
  }

  Future<List<Map<String, dynamic>>> announcements({int limit = 100}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/users/announcements',
      queryParameters: {'page': 1, 'limit': limit},
    );
    return _rawList(res);
  }

  /// Mengambil seluruh halaman `/holidays` (mis. >100 entri untuk 2026–2027)
  /// supaya hari libur akhir periode tidak terpotong di halaman 1.
  Future<List<Map<String, dynamic>>> holidays({int limit = 100}) async {
    final all = <Map<String, dynamic>>[];
    var page = 1;
    while (page <= 10) {
      final res = await _dio.get<Map<String, dynamic>>(
        '/holidays',
        queryParameters: {'page': page, 'limit': limit},
      );
      final batch = _rawList(res);
      all.addAll(batch);
      final total = (res.data?['total'] as num?)?.toInt();
      if (batch.length < limit) break;
      if (total != null && all.length >= total) break;
      page += 1;
    }
    return all;
  }

  /// Mengambil status pengajuan uang saku yang sudah pernah diajukan pada
  /// periode tertentu (Periode 1–6). Murni permintaan baca (GET).
  Future<List<Map<String, dynamic>>> paymentClaims({
    required DateTime periodStart,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/payment/claims',
        queryParameters: {'period_start': _dateString(periodStart)},
      );
      return _rawList(res);
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>?> claimsReadiness({
    required String participantId,
    required String scheduleId,
    required DateTime periodStart,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/payment/claims/readiness',
        queryParameters: {
          'participant_id': participantId,
          'schedule_id': scheduleId,
          'period_start': _dateString(periodStart),
        },
      );
      return _data(res);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _data(Response<Map<String, dynamic>> res) =>
      (res.data?['data'] as Map<String, dynamic>?) ?? const {};

  static List<Map<String, dynamic>> _rawList(
    Response<Map<String, dynamic>> res,
  ) {
    final items = res.data?['data'];
    if (items is! List) return const [];
    return items.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  static String _dateString(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
