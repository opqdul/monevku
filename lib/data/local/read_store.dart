import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan id pengumuman yang sudah dibaca, karena server tidak menyediakan
/// penanda baca.
class ReadStore {
  ReadStore._();

  static final ReadStore instance = ReadStore._();

  static const _keyAnnouncements = 'read_announcements';

  Future<Set<int>> announcementIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyAnnouncements) ?? const [];
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  Future<Set<int>> markRead(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyAnnouncements)?.toSet() ?? <String>{};
    raw.add(id.toString());
    await prefs.setStringList(_keyAnnouncements, raw.toList());
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  Future<Set<int>> markAllRead(Iterable<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_keyAnnouncements)?.toSet() ?? <String>{};
    for (final id in ids) {
      raw.add(id.toString());
    }
    await prefs.setStringList(_keyAnnouncements, raw.toList());
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAnnouncements);
  }
}
