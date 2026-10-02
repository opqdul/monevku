import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const channelReminder = 'pengingat';
  static const channelStatus = 'status';
  static const channelAnnouncement = 'pengumuman';

  static const int idReminder = 1001;
  static const int idStatus = 1002;
  static const int idAnnouncement = 1003;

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
        importance: Importance.max,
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
    // Izin alarm presisi dipisah dari izin notifikasi: kalau pengguna menolak
    // alarm presisi, notifikasi biasa tetap boleh jalan dan jangan sampai
    // dilaporkan sebagai "notifikasi mati".
    await android?.requestExactAlarmsPermission();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Status izin notifikasi saat ini, tanpa meminta ulang.
  Future<bool> permissionGranted() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// Menjadwalkan pengingat jam tertentu secara presisi (Exact Alarm) memakai
  /// AlarmManager Android (zonedSchedule), sehingga tidak mudah ditunda Doze.
  ///
  /// Alarm ini sekali jalan, bukan berulang harian. Alasannya: pembatalan saat
  /// logbook sudah diisi tidak ikut menghapus jadwal hari-hari berikutnya, dan
  /// alarm tidak pernah menembak pada hari libur. Worker latar yang memasangnya
  /// lagi untuk hari berikutnya.
  Future<void> scheduleExactLogbookReminder({
    required int hour,
    required int minute,
  }) async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      if (pending.any((request) => request.id == idReminder)) return;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      final midnight = tz.TZDateTime(
        tz.local,
        scheduledDate.year,
        scheduledDate.month,
        scheduledDate.day,
        23,
        59,
      );
      final remainingDuration = midnight.difference(scheduledDate);
      final hoursRemaining = remainingDuration.inHours;
      final minutesRemaining = remainingDuration.inMinutes % 60;
      final remainingStr = hoursRemaining > 0
          ? '$hoursRemaining jam $minutesRemaining menit'
          : '$minutesRemaining menit';

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelReminder,
          'Pengingat logbook',
          channelDescription:
              'Pengingat mengisi laporan harian sebelum batas 23:59 WIB',
          importance: Importance.max,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(
            'Sisa waktu sampai 23:59 WIB: $remainingStr. Ketuk untuk mengisi logbook sekarang.',
          ),
        ),
      );

      await _plugin.zonedSchedule(
        id: idReminder,
        title: 'Logbook hari ini belum diisi',
        body: 'Sisa waktu sampai 23:59 WIB: $remainingStr',
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {
      // Alarm presisi opsional jika perangkat membatasi
    }
  }

  /// Batalkan notifikasi pengingat jika logbook sudah diisi atau hari libur.
  Future<void> cancelReminder() async {
    try {
      await _plugin.cancel(id: idReminder);
    } catch (_) {}
  }

  /// Mengirim satu contoh untuk tiap kanal, dipakai tombol uji di halaman Akun.
  Future<void> sendTestNotifications() async {
    await showLogbookReminder('5 jam 12 menit');
    await showStatusChange('Laporan 22 Sep 2026 sekarang disetujui');
    await showNewAnnouncement('Contoh pengumuman MagangHub', 1);
  }

  Future<void> showLogbookReminder(String remaining) => _show(
        id: idReminder,
        channel: channelReminder,
        title: 'Logbook hari ini belum diisi',
        body: 'Sisa waktu sampai 23:59 WIB: $remaining',
        importance: Importance.max,
        priority: Priority.high,
      );

  Future<void> showStatusChange(String message) => _show(
        id: idStatus,
        channel: channelStatus,
        title: 'Status logbook berubah',
        body: message,
      );

  Future<void> showNewAnnouncement(String title, int count) => _show(
        id: idAnnouncement,
        channel: channelAnnouncement,
        title: 'Pengumuman baru',
        body: count > 1 ? '$count pengumuman baru' : title,
      );

  Future<void> _show({
    required int id,
    required String channel,
    required String title,
    required String body,
    Importance importance = Importance.defaultImportance,
    Priority priority = Priority.defaultPriority,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channel,
        importance: importance,
        priority: priority,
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
