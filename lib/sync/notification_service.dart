import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const channelReminder = 'pengingat';
  static const channelStatus = 'status';
  static const channelAnnouncement = 'pengumuman';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelReminder,
        'Pengingat logbook',
        description: 'Pengingat mengisi laporan harian sebelum batas 23:59 WIB',
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelStatus,
        'Perubahan status',
        description: 'Hasil review logbook dari mentor',
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelAnnouncement,
        'Pengumuman',
        description: 'Pengumuman baru dari MagangHub',
      ),
    );
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? false;
  }

  /// Status izin notifikasi saat ini, tanpa meminta ulang.
  Future<bool> permissionGranted() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// Mengirim satu contoh untuk tiap kanal, dipakai tombol uji di halaman Akun.
  Future<void> sendTestNotifications() async {
    await showLogbookReminder('5 jam 12 menit');
    await showStatusChange('Laporan 22 Sep 2026 sekarang disetujui');
    await showNewAnnouncement('Contoh pengumuman MagangHub', 1);
  }

  Future<void> showLogbookReminder(String remaining) => _show(
        id: 1001,
        channel: channelReminder,
        title: 'Logbook hari ini belum diisi',
        body: 'Sisa waktu sampai 23:59 WIB: $remaining',
      );

  Future<void> showStatusChange(String message) => _show(
        id: 1002,
        channel: channelStatus,
        title: 'Status logbook berubah',
        body: message,
      );

  Future<void> showNewAnnouncement(String title, int count) => _show(
        id: 1003,
        channel: channelAnnouncement,
        title: 'Pengumuman baru',
        body: count > 1 ? '$count pengumuman baru' : title,
      );

  Future<void> _show({
    required int id,
    required String channel,
    required String title,
    required String body,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channel,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (_) {
      // notifikasi bersifat pelengkap
    }
  }
}
