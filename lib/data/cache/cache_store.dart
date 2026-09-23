import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class CacheStore {
  CacheStore._(this._dir);

  final Directory _dir;

  static Future<CacheStore> create() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return CacheStore._(dir);
  }

  Future<CacheEntry?> read(String key) async {
    final file = File('${_dir.path}/$key.json');
    if (!await file.exists()) return null;
    try {
      final raw = await file.readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return CacheEntry(
        data: map['data'],
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['updated_at'] as num?)?.toInt() ?? 0,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, Object? data) async {
    final file = File('${_dir.path}/$key.json');
    final payload = jsonEncode({
      'data': data,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
    await file.writeAsString(payload);
  }

  Future<void> clear() async {
    if (await _dir.exists()) {
      await _dir.delete(recursive: true);
      await _dir.create(recursive: true);
    }
  }
}

class CacheEntry {
  const CacheEntry({required this.data, required this.updatedAt});

  final Object? data;
  final DateTime updatedAt;

  bool isFresh(Duration ttl) =>
      DateTime.now().difference(updatedAt) < ttl;
}
