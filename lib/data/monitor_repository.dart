import 'cache/cache_store.dart';
import 'api/monev_api.dart';
import 'models.dart';

class MonitorRepository {
  MonitorRepository(this._api, this._cache);

  final MonevApi _api;
  final CacheStore _cache;

  static const _ttlShort = Duration(minutes: 10);
  static const _ttlMedium = Duration(minutes: 30);
  static const _ttlProfile = Duration(hours: 12);
  static const _ttlLong = Duration(hours: 24);

  Future<Profile> profile({bool force = false}) async {
    final raw = await _cachedMap('profile', _ttlProfile, force, _api.me);
    return Profile.fromJson(raw);
  }

  Future<HomeStatus?> home({bool force = false}) async {
    try {
      final raw = await _cachedMap('home', _ttlShort, force, _api.home);
      return HomeStatus.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  Future<DateTime> serverTime() => _api.serverTime();

  Future<List<Attendance>> attendance({
    required String participantId,
    required DateTime start,
    required DateTime end,
    bool force = false,
  }) async {
    final key = 'attendance_${_key(start)}_${_key(end)}';
    final raw = await _cachedList(
      key,
      _ttlShort,
      force,
      () => _api.attendances(participantId: participantId, start: start, end: end),
    );
    return raw.map(Attendance.fromJson).toList(growable: false);
  }

  Future<List<DailyLog>> dailyLogs({
    required String participantId,
    required DateTime month,
    bool force = false,
  }) async {
    final key = 'logs_${month.year}-${month.month.toString().padLeft(2, '0')}';
    final raw = await _cachedList(
      key,
      _ttlShort,
      force,
      () => _api.dailyLogs(
        participantId: participantId,
        monthStart: DateTime(month.year, month.month),
      ),
    );
    return raw.map(DailyLog.fromJson).toList(growable: false);
  }

  Future<List<Announcement>> announcements({bool force = false}) async {
    final raw = await _cachedList('announcements', _ttlShort, force, _api.announcements);
    return raw.map(Announcement.fromJson).toList(growable: false);
  }

  Future<List<Holiday>> holidays({bool force = false}) async {
    final raw = await _cachedList('holidays', _ttlLong, force, _api.holidays);
    return raw.map(Holiday.fromJson).toList(growable: false);
  }

  Future<ClaimsReadiness?> claimsReadiness({
    required String participantId,
    required String scheduleId,
    required DateTime periodStart,
    bool force = false,
  }) async {
    try {
      final raw = await _cachedMap(
        'readiness_${_key(periodStart)}',
        _ttlMedium,
        force,
        () => _api.claimsReadiness(
          participantId: participantId,
          scheduleId: scheduleId,
          periodStart: periodStart,
        ).then((value) => value ?? const <String, dynamic>{}),
      );
      if (raw.isEmpty) return null;
      return ClaimsReadiness.fromJson(raw);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _cachedList(
    String key,
    Duration ttl,
    bool force,
    Future<List<Map<String, dynamic>>> Function() fetch,
  ) async {
    final entry = await _cache.read(key);
    if (!force && entry != null && entry.isFresh(ttl) && entry.data is List) {
      return (entry.data as List).whereType<Map<String, dynamic>>().toList();
    }
    try {
      final fresh = await fetch();
      await _cache.write(key, fresh);
      return fresh;
    } catch (error) {
      if (entry?.data is List) {
        return (entry!.data as List).whereType<Map<String, dynamic>>().toList();
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _cachedMap(
    String key,
    Duration ttl,
    bool force,
    Future<Map<String, dynamic>> Function() fetch,
  ) async {
    final entry = await _cache.read(key);
    if (!force && entry != null && entry.isFresh(ttl) && entry.data is Map) {
      return Map<String, dynamic>.from(entry.data as Map);
    }
    try {
      final fresh = await fetch();
      await _cache.write(key, fresh);
      return fresh;
    } catch (error) {
      if (entry?.data is Map) {
        return Map<String, dynamic>.from(entry!.data as Map);
      }
      rethrow;
    }
  }

  static String _key(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
