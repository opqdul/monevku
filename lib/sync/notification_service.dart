import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';

import '../core/calc.dart';
import '../core/formatters.dart';
import 'native_bridge.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const channelReminder = 'pengingat';
  static const channelStatus = 'status';
  static const channelAnnouncement = 'pengumuman';
  static const channelSession = 'sesi';
  static const channelClaim = 'pengajuan';
  static const channelUpdate = 'pembaruan';

  static const int idReminder = 1001;
  static const int idStatus = 1002;
  static const int idAnnouncement = 1003;
  static const int idSession = 1004;
  static const int idStatusUrgent = 1005;
  static const int idClaim = 1006;
  static const int idUpdate = 1007;

  static const _payloadOpenSite = 'open_site';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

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
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelSession,
        'Status sesi',
        description: 'Pemberitahuan saat sesi login perlu diperbarui',
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelClaim,
        'Pengajuan uang saku',
        description: 'Pemberitahuan saat jendela pengajuan uang saku dibuka',
        importance: Importance.high,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelUpdate,
        'Pembaruan aplikasi',
        description: 'Pemberitahuan saat versi baru MonevKu dirilis di GitHub',
      ),
    );
    _initialized = true;
  }

  static void _onNotificationTap(NotificationResponse response) {
    if (response.payload == _payloadOpenSite) {
      launchUrl(
        Uri.parse('https://monev.maganghub.kemnaker.go.id/dashboard'),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  /// Hanya meminta izin notifikasi biasa (tidak melempar pengguna ke Pengaturan
  /// Android secara mendadak saat baru masuk).
  Future<bool> requestNotificationPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Meminta izin alarm presisi secara eksplisit dari halaman Akun.
  Future<void> requestExactAlarmPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestExactAlarmsPermission();
  }

  /// Status izin notifikasi saat ini, tanpa meminta ulang.
  Future<bool> permissionGranted() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// Menjadwalkan pengingat pada hari kerja berikutnya (WIB).
  ///
  /// Bila [forceReplace] bernilai true (misalnya saat pengguna mengganti jam
  /// pengingat), alarm lama dibatalkan terlebih dahulu agar jadwal baru benar-
  /// benar menggantikan jadwal sebelumnya.
  Future<void> scheduleExactLogbookReminder({
    required int hour,
    required int minute,
    bool forceReplace = false,
    bool fullScreenAlarm = false,
    bool skipToday = false,
    Set<int> offWeekdays = const {DateTime.saturday, DateTime.sunday},
    Set<DateTime> holidays = const {},
  }) async {
    try {
      await init();
      final now = tz.TZDateTime.now(tz.local);
      final todayDate = DateTime(now.year, now.month, now.day);
      final todaySlot = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      final startFromToday = !skipToday && todaySlot.isAfter(now);
      final targetDay = WorkdayCalendar.nextWorkday(
        from: todayDate,
        offWeekdays: offWeekdays,
        holidays: holidays,
        includeFrom: startFromToday,
      );
      final scheduledDate = tz.TZDateTime(
        tz.local,
        targetDay.year,
        targetDay.month,
        targetDay.day,
        hour,
        minute,
      );
      final midnight = tz.TZDateTime(
        tz.local,
        targetDay.year,
        targetDay.month,
        targetDay.day,
        23,
        59,
      );
      final remaining = midnight.difference(scheduledDate);
      final remainingStr = formatCountdown(remaining);

      if (fullScreenAlarm) {
        // Batalkan notifikasi biasa agar tidak ganda, lalu pasang alarm penuh
        // memakai AlarmManager.setAlarmClock di sisi Android native.
        await _plugin.cancel(id: idReminder);
        await NativeBridge.scheduleFullScreenAlarm(
          triggerAtMillis: scheduledDate.millisecondsSinceEpoch,
          deadlineMillis: midnight.millisecondsSinceEpoch,
          title: 'Logbook hari ini belum diisi',
          subtitle: 'Sisa $remainingStr sampai 23:59 WIB',
        );
        return;
      }

      // Mode notifikasi biasa: pastikan alarm layar penuh native dimatikan.
      await NativeBridge.cancelFullScreenAlarm();

      if (forceReplace) {
        await _plugin.cancel(id: idReminder);
      } else {
        final pending = await _plugin.pendingNotificationRequests();
        if (pending.any((request) => request.id == idReminder)) return;
      }

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelReminder,
          'Pengingat logbook',
          channelDescription:
              'Pengingat mengisi laporan harian sebelum batas 23:59 WIB',
          importance: Importance.max,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(
            'Sisa waktu sampai 23:59 WIB: $remainingStr. Ketuk untuk membuka situs MagangHub.',
          ),
        ),
      );

      await _plugin.zonedSchedule(
        id: idReminder,
        title: 'Logbook hari ini belum diisi',
        body: 'Sisa $remainingStr sampai 23:59 WIB',
        scheduledDate: scheduledDate,
        notificationDetails: details,
        payload: _payloadOpenSite,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {
      // Alarm presisi opsional jika perangkat membatasi
    }
  }

  /// Batalkan pengingat hari ini jika logbook sudah diisi atau hari libur.
  Future<void> cancelReminder() async {
    try {
      await _plugin.cancel(id: idReminder);
      await NativeBridge.cancelFullScreenAlarm();
    } catch (_) {}
  }

  /// Mengirim satu contoh untuk kanal pengingat, status, dan pengumuman.
  Future<void> sendTestNotifications() async {
    await init();
    await showLogbookReminder('4j 15m');
    await showStatusChange('Laporan 21 Des sekarang disetujui');
    await showNewAnnouncement('Contoh pengumuman MagangHub', 1);
  }

  Future<void> showLogbookReminder(String remaining) => _show(
        id: idReminder,
        channelId: channelReminder,
        channelName: 'Pengingat logbook',
        title: 'Logbook hari ini belum diisi',
        body: 'Sisa $remaining sampai 23:59 WIB. Ketuk untuk membuka MagangHub.',
        importance: Importance.max,
        priority: Priority.high,
        payload: _payloadOpenSite,
      );

  Future<void> showStatusChange(String message) => _show(
        id: idStatus,
        channelId: channelStatus,
        channelName: 'Perubahan status',
        title: 'Status kehadiran diperbarui',
        body: message,
      );

  Future<void> showUrgentStatusChange(String message) => _show(
        id: idStatusUrgent,
        channelId: channelReminder,
        channelName: 'Pengingat logbook',
        title: 'Perlu tindakan pada logbook',
        body: message,
        importance: Importance.high,
        priority: Priority.high,
        payload: _payloadOpenSite,
      );

  Future<void> showClaimWindowOpen({
    required String title,
    required String body,
  }) =>
      _show(
        id: idClaim,
        channelId: channelClaim,
        channelName: 'Pengajuan uang saku',
        title: title,
        body: body,
        importance: Importance.high,
        priority: Priority.high,
        payload: _payloadOpenSite,
      );

  Future<void> showAppUpdateAvailable(String version) => _show(
        id: idUpdate,
        channelId: channelUpdate,
        channelName: 'Pembaruan aplikasi',
        title: 'MonevKu v$version tersedia',
        body: 'Buka aplikasi untuk mengunduh dan memasang pembaruan terbaru.',
      );

  Future<void> showNewAnnouncement(String title, int count) => _show(
        id: idAnnouncement,
        channelId: channelAnnouncement,
        channelName: 'Pengumuman',
        title: 'Pengumuman baru',
        body: count > 1 ? '$count pengumuman baru' : title,
      );

  Future<void> showSessionExpired(String message) => _show(
        id: idSession,
        channelId: channelSession,
        channelName: 'Status sesi',
        title: 'Sesi MagangHub berakhir',
        body: message,
      );

  Future<void> _show({
    required int id,
    required String channelId,
    required String channelName,
    required String title,
    required String body,
    Importance importance = Importance.defaultImportance,
    Priority priority = Priority.defaultPriority,
    String? payload,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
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
        payload: payload,
      );
    } catch (_) {
      // notifikasi bersifat pelengkap
    }
  }
}
