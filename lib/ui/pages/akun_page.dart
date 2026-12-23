import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/calc.dart' as calc;
import '../../core/formatters.dart';
import '../../core/umk_data.dart';
import '../../data/local/app_settings.dart';
import '../../providers.dart';
import '../../sync/native_bridge.dart';
import '../../sync/notification_service.dart';
import '../../sync/sync_scheduler.dart';
import '../../sync/sync_tasks.dart';
import '../../update/app_updater.dart';
import '../theme/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';
import '../widgets/update_sheet.dart';
import 'beranda_page.dart' show LogbookStatus;
import 'uang_saku_page.dart' show showUmkEditDialog;

class AkunPage extends ConsumerWidget {
  const AkunPage({
    super.key,
    this.state,
    this.onLogout,
    this.onLogoutKeepCredentials,
  });

  final BerandaState? state;
  final Future<void> Function()? onLogout;
  final Future<void> Function()? onLogoutKeepCredentials;

  Future<void> _confirmLogout(
    BuildContext context, {
    required bool wipeCredentials,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          wipeCredentials
              ? 'Keluar dan hapus kredensial?'
              : 'Keluar dari akun ini?',
        ),
        content: Text(
          wipeCredentials
              ? 'Sesi MagangHub akan ditutup dan nomor HP/email beserta password yang tersimpan akan dihapus dari perangkat ini.'
              : 'Sesi MagangHub akan ditutup agar kamu bisa masuk memakai akun lain. Kredensial tersimpan tetap aman di perangkat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: wipeCredentials
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(dialogContext).colorScheme.error,
                    foregroundColor: Theme.of(dialogContext).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(wipeCredentials ? 'Keluar & hapus' : 'Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (wipeCredentials) {
      await onLogout?.call();
    } else {
      await onLogoutKeepCredentials?.call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(berandaProvider).value ?? state;
    final profile = live?.profile;
    final view = live?.view;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;

    final offDaysLabel = (profile?.offDays.isEmpty ?? true)
        ? 'Sabtu, Minggu'
        : profile!.offDays.map(_indoDay).join(', ');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akun & Pengaturan'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Kembali',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.sm,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            children: [
              SoftCard(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Row(
                  children: [
                    UserAvatar(
                      name: profile?.name ?? '-',
                      photoUrl: profile?.photoUrl,
                      size: 52,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile?.name ?? '-',
                            style: text.titleMedium,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (profile != null && profile.unitLabel.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              profile.unitLabel,
                              style: text.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            profile?.email ?? profile?.phoneNumber ?? '-',
                            style: text.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Data magang'),
              GroupCard(
                children: [
                  GroupRow(
                    label: 'Mentor',
                    value: profile?.mentorName ?? '-',
                    showDivider: true,
                  ),
                  GroupRow(
                    label: 'Periode aktif',
                    value: view == null
                        ? '-'
                        : 'Periode ${view.periodIndex} dari ${view.totalPeriods}',
                    showDivider: true,
                  ),
                  GroupRow(
                    label: 'Batch',
                    value: profile?.batchName ?? '-',
                    showDivider: true,
                  ),
                  GroupRow(
                    label: 'Lokasi penempatan',
                    value: profile?.regencyName ?? '-',
                    showDivider: true,
                  ),
                  GroupRow(
                    label: 'Masa magang',
                    value: profile?.startDate == null
                        ? '-'
                        : '${formatDate(profile?.startDate)} – ${formatDate(profile?.endDate)}',
                    showDivider: true,
                  ),
                  GroupRow(
                    label: 'Jadwal libur posisi',
                    value: offDaysLabel,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Perhitungan uang saku'),
              UmkSettingsCard(
                regencyCode: profile?.regencyCode,
                provinceCode: profile?.provinceCode,
                regencyName: profile?.regencyName,
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Pengingat & alarm logbook'),
              ReminderSettingsCard(state: live),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Tampilan'),
              const _ThemeSettingsCard(),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Pembaruan aplikasi'),
              const _AppUpdateCard(),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Keluar'),
              SoftCard(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Keluar biasa menutup sesi SIAPkerja supaya bisa ganti akun tanpa menghapus kredensial tersimpan.',
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton.icon(
                      onPressed: onLogoutKeepCredentials == null
                          ? null
                          : () => _confirmLogout(context, wipeCredentials: false),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Keluar (simpan kredensial)'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton.icon(
                      onPressed: onLogout == null
                          ? null
                          : () => _confirmLogout(context, wipeCredentials: true),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: s.danger,
                      ),
                      label: Text(
                        'Keluar & hapus kredensial dari perangkat',
                        style: TextStyle(color: s.danger),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              const SectionHeader(title: 'Tentang MonevKu'),
              SoftCard(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Text(
                  'MonevKu adalah aplikasi tidak resmi buatan peserta magang untuk memantau akun MagangHub sendiri. '
                  'Tidak berafiliasi dengan Kemnaker maupun MagangHub. Aplikasi ini hanya membaca data akun; pengisian '
                  'logbook, pengajuan izin, dan pengajuan uang saku tetap dilakukan di situs resmi.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _indoDay(String raw) => switch (raw.trim().toUpperCase()) {
        'MONDAY' => 'Senin',
        'TUESDAY' => 'Selasa',
        'WEDNESDAY' => 'Rabu',
        'THURSDAY' => 'Kamis',
        'FRIDAY' => 'Jumat',
        'SATURDAY' => 'Sabtu',
        'SUNDAY' => 'Minggu',
        _ => raw,
      };
}

class UmkSettingsCard extends ConsumerStatefulWidget {
  const UmkSettingsCard({
    super.key,
    this.regencyCode,
    this.provinceCode,
    this.regencyName,
  });

  final String? regencyCode;
  final String? provinceCode;
  final String? regencyName;

  @override
  ConsumerState<UmkSettingsCard> createState() => _UmkSettingsCardState();
}

class _UmkSettingsCardState extends ConsumerState<UmkSettingsCard> {
  int? _manual;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final manual = await AppSettings.umkOverride();
    if (!mounted) return;
    setState(() => _manual = manual);
  }

  Future<void> _edit(int? effective) async {
    final picked = await showUmkEditDialog(
      context,
      effectiveUmk: effective,
      hasManualOverride: _manual != null,
    );
    if (picked == null) return;

    setState(() => _busy = true);
    await AppSettings.setUmkOverride(picked > 0 ? picked : null);
    await ref.read(berandaProvider.notifier).refresh();
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          picked > 0
              ? 'UMK acuan disetel ke ${formatRupiah(picked)}'
              : 'UMK acuan kembali ke bawaan wilayah',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;
    final effective = ref.watch(berandaProvider).value?.umk;
    final source = calc.UmkDefaults.sourceLabel(
          manual: _manual,
          code: widget.regencyCode,
          provinceCode: widget.provinceCode,
          regencyName: widget.regencyName,
        ) ??
        'Belum ada acuan untuk wilayah ini';

    return GroupCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        AppSpacing.xs,
        AppSpacing.cardPadding,
        AppSpacing.cardPadding,
      ),
      children: [
        GroupRow(
          label: 'UMK acuan',
          value: effective == null ? 'Belum diatur' : formatRupiah(effective),
          onTap: _busy ? null : () => _edit(effective),
          showDivider: true,
        ),
        GroupRow(label: 'Sumber acuan', value: source, showDivider: true),
        GroupRow(
          label: 'Wilayah terdeteksi',
          value: widget.regencyName ?? '-',
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          effective == null
              ? 'Hitungan hari kerja tetap berjalan. Angka uang saku muncul setelah UMK diisi manual.'
              : 'Acuan bawaan memakai UMK/UMP $umkDataYear dan hanya tersimpan di perangkat ini. '
                  'Ketuk "UMK acuan" di atas bila nominal wilayahmu berbeda.',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (calc.UmkDefaults.isStale(DateTime.now())) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: s.warningTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: s.warningBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: s.warning),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Tabel bawaan masih tahun $umkDataYear, sedangkan sekarang ${DateTime.now().year}. '
                    'Pastikan nominal UMK tahun berjalan lalu ubah manual bila berbeda.',
                    style: text.bodySmall?.copyWith(color: s.warning),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class ReminderSettingsCard extends StatefulWidget {
  const ReminderSettingsCard({super.key, this.state});

  final BerandaState? state;

  @override
  State<ReminderSettingsCard> createState() => _ReminderSettingsCardState();
}

class _ReminderSettingsCardState extends State<ReminderSettingsCard>
    with WidgetsBindingObserver {
  int _hour = 19;
  int _minute = 0;
  bool _fullScreenAlarm = false;
  bool _canFullScreenIntent = true;
  bool? _ignoringBattery;
  bool? _permission;
  bool _busy = false;
  String? _syncError;
  String? _workerError;
  DateTime? _lastBackgroundSync;
  DateTime? _lastReminder;
  DateTime? _lastAutoLogin;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final hour = prefs.getInt(reminderHourKey) ?? 19;
    final minute = prefs.getInt(reminderMinuteKey) ?? 0;
    final fullScreen = await AppSettings.fullScreenAlarmEnabled();
    final canFullScreen = await NativeBridge.canUseFullScreenIntent();
    final ignoringBattery = await NativeBridge.isIgnoringBatteryOptimizations();
    final stored = prefs.getString(backgroundSyncErrorKey) ?? '';
    final lastSync =
        DateTime.tryParse(prefs.getString(lastBackgroundSyncKey) ?? '');
    final lastReminder =
        DateTime.tryParse(prefs.getString(lastReminderDateKey) ?? '');
    final lastAutoLogin =
        DateTime.tryParse(prefs.getString(autoLoginLastSuccessKey) ?? '');
    final workerError = prefs.getString(backgroundWorkerErrorKey) ?? '';
    bool? granted;
    try {
      granted = await NotificationService.instance.permissionGranted();
    } catch (_) {
      granted = null;
    }
    if (!mounted) return;
    setState(() {
      _hour = hour;
      _minute = minute;
      _fullScreenAlarm = fullScreen;
      _canFullScreenIntent = canFullScreen;
      _ignoringBattery = ignoringBattery;
      _permission = granted;
      _syncError = stored.isEmpty ? null : stored;
      _workerError = workerError.isEmpty ? null : workerError;
      _lastBackgroundSync = lastSync?.toLocal();
      _lastReminder = lastReminder;
      _lastAutoLogin = lastAutoLogin?.toLocal();
    });
  }

  Future<void> _applySchedule({
    required int hour,
    required int minute,
    required bool fullScreen,
  }) async {
    final live = widget.state;
    final offWeekdays = live == null
        ? const {DateTime.saturday, DateTime.sunday}
        : calc.WorkdayCalendar.parseOffDays(live.profile.offDays);
    final holidayDates = live == null
        ? const <DateTime>{}
        : live.holidays
            .map((h) => DateTime(h.date.year, h.date.month, h.date.day))
            .toSet();
    final todayDoneOrOff = live != null &&
        live.view.logbookStatus != LogbookStatus.empty &&
        live.view.logbookStatus != LogbookStatus.needAction;

    final error = await SyncScheduler.ensureScheduled(
      reminderHour: hour,
      reminderMinute: minute,
      forceReplace: true,
      fullScreenAlarm: fullScreen,
      skipToday: todayDoneOrOff,
      offWeekdays: offWeekdays,
      holidays: holidayDates,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(backgroundSyncErrorKey, error ?? '');
    if (!mounted) return;
    setState(() => _syncError = error);
  }

  Future<void> _pickHour() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
      helpText: 'Jam pengingat logbook (WIB)',
    );
    if (picked == null) return;
    setState(() => _busy = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(reminderHourKey, picked.hour);
    await prefs.setInt(reminderMinuteKey, picked.minute);
    await _applySchedule(
      hour: picked.hour,
      minute: picked.minute,
      fullScreen: _fullScreenAlarm,
    );
    if (!mounted) return;
    setState(() {
      _hour = picked.hour;
      _minute = picked.minute;
      _busy = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Pengingat diperbarui ke ${picked.hour.toString().padLeft(2, '0')}:'
          '${picked.minute.toString().padLeft(2, '0')} WIB',
        ),
      ),
    );
  }

  Future<void> _toggleFullScreenAlarm(bool enabled) async {
    setState(() => _busy = true);
    if (enabled) {
      await NotificationService.instance.requestNotificationPermission();
      await NotificationService.instance.requestExactAlarmPermission();
    }
    await AppSettings.setFullScreenAlarmEnabled(enabled);
    await _applySchedule(
      hour: _hour,
      minute: _minute,
      fullScreen: enabled,
    );
    final canFs = await NativeBridge.canUseFullScreenIntent();
    if (!mounted) return;
    setState(() {
      _fullScreenAlarm = enabled;
      _canFullScreenIntent = canFs;
      _busy = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enabled
              ? 'Mode alarm layar penuh aktif untuk hari kerja yang belum diisi'
              : 'Kembali ke notifikasi pengingat biasa',
        ),
      ),
    );
  }

  Future<void> _sendTest() async {
    setState(() => _busy = true);
    try {
      await NotificationService.instance.init();
      await NotificationService.instance.requestNotificationPermission();
      await NotificationService.instance.sendTestNotifications();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tiga notifikasi uji dikirim')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;
    final granted = _permission;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        AppSpacing.xs,
        AppSpacing.cardPadding,
        AppSpacing.cardPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GroupRow(
            label: 'Jam pengingat',
            value: '${_hour.toString().padLeft(2, '0')}:'
                '${_minute.toString().padLeft(2, '0')} WIB',
            onTap: _busy ? null : _pickHour,
            showDivider: true,
          ),
          SwitchListTile(
            value: _fullScreenAlarm,
            onChanged: _busy ? null : _toggleFullScreenAlarm,
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
            title: Text(
              'Alarm layar penuh (seperti jam beker)',
              style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Menyalakan layar kunci dengan nada alarm & tombol tunda 15 menit. Hanya berbunyi pada hari kerja jika logbook belum diisi.',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          if (_fullScreenAlarm && !_canFullScreenIntent) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: s.warningTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: s.warningBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Izin notifikasi layar penuh belum aktif di Android.',
                    style: text.labelMedium?.copyWith(color: s.warning),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await NativeBridge.openFullScreenIntentSettings();
                      await Future<void>.delayed(const Duration(seconds: 1));
                      await _load();
                    },
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: const Text('Buka izin layar penuh Android'),
                  ),
                ],
              ),
            ),
          ],
          if (_fullScreenAlarm) ...[
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => NativeBridge.triggerTestFullScreenAlarm(),
                icon: const Icon(Icons.alarm_rounded, size: 18),
                label: const Text('Uji alarm layar penuh'),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Izin notifikasi',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              if (granted == null)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                InkWell(
                  onTap: granted
                      ? null
                      : () async {
                          await NotificationService.instance
                              .requestNotificationPermission();
                          await _load();
                        },
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: StatusChip(
                        label: granted ? 'Diizinkan' : 'Belum diizinkan · Ketuk',
                        icon: granted
                            ? Icons.check_rounded
                            : Icons.notifications_off_outlined,
                        color: granted ? s.success : s.danger,
                        background: granted ? s.successTint : s.dangerTint,
                        borderColor: granted ? s.successBorder : s.dangerBorder,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Latar tanpa pembatasan',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              if (_ignoringBattery == null)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                InkWell(
                  onTap: () async {
                    await NativeBridge.openBatteryOptimizationSettings();
                    await Future<void>.delayed(const Duration(seconds: 1));
                    await _load();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: StatusChip(
                        label: _ignoringBattery! ? 'Aktif' : 'Dibatasi · Atur',
                        icon: _ignoringBattery!
                            ? Icons.check_rounded
                            : Icons.battery_saver_rounded,
                        color: _ignoringBattery! ? s.success : s.warning,
                        background:
                            _ignoringBattery! ? s.successTint : s.warningTint,
                        borderColor: _ignoringBattery!
                            ? s.successBorder
                            : s.warningBorder,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Pengingat memakai alarm tepat waktu Android dan otomatis melewati hari libur nasional, akhir pekan, atau hari yang logbook-nya sudah diisi. '
            'Pada ponsel dengan penghemat baterai agresif (Xiaomi, Oppo, Vivo, Tecno), izinkan latar tanpa pembatasan agar widget dan pengingat tetap tepat waktu.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(top: 6),
              title: Text(
                'Diagnostik latar & pengujian',
                style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
              ),
              children: [
                GroupRow(
                  label: 'Sinkron latar terakhir',
                  value: _lastBackgroundSync == null
                      ? 'Belum pernah'
                      : formatDateTimeWib(_lastBackgroundSync),
                  showDivider: true,
                ),
                GroupRow(
                  label: 'Pengingat terakhir dikirim',
                  value: _lastReminder == null
                      ? 'Belum pernah'
                      : formatDate(_lastReminder),
                  showDivider: true,
                ),
                GroupRow(
                  label: 'Pemulihan sesi otomatis',
                  value: _lastAutoLogin == null
                      ? 'Belum pernah'
                      : formatDateTimeWib(_lastAutoLogin),
                ),
                if (_syncError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Catatan penjadwalan: $_syncError',
                      style: text.bodySmall?.copyWith(color: s.danger),
                    ),
                  ),
                if (_workerError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Catatan sinkron terakhir: ${_friendlyWorkerError(_workerError!)}',
                      style: text.bodySmall?.copyWith(color: s.danger),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _sendTest,
                    icon: const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                    ),
                    label: const Text('Kirim notifikasi uji'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _friendlyWorkerError(String raw) {
    if (raw.toLowerCase().contains('sesi berakhir')) return raw;
    if (raw.toLowerCase().contains('socket') ||
        raw.toLowerCase().contains('connection') ||
        raw.toLowerCase().contains('timeout')) {
      return 'Koneksi internet tidak stabil saat sinkron latar terakhir.';
    }
    return 'Sinkron latar sempat terkendala dan akan dicoba ulang otomatis.';
  }
}

class _ThemeSettingsCard extends ConsumerWidget {
  const _ThemeSettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return SoftCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Tema tampilan',
            style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            'Pilih terang, gelap, atau ikuti pengaturan perangkat.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_rounded, size: 16),
                label: Text('Sistem'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_rounded, size: 16),
                label: Text('Terang'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_rounded, size: 16),
                label: Text('Gelap'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) {
              if (selection.isEmpty) return;
              ref.read(themeModeProvider.notifier).setMode(selection.first);
            },
          ),
        ],
      ),
    );
  }
}

class _AppUpdateCard extends StatefulWidget {
  const _AppUpdateCard();

  @override
  State<_AppUpdateCard> createState() => _AppUpdateCardState();
}

class _AppUpdateCardState extends State<_AppUpdateCard> {
  String _version = '0.2.2';
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final v = await NativeBridge.appVersion();
    if (!mounted) return;
    setState(() => _version = v);
  }

  Future<void> _checkNow() async {
    if (_checking) return;
    setState(() => _checking = true);
    final result = await AppUpdater.instance.check(manual: true);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _version = result.currentVersion;
    });

    if (result.available != null) {
      await showAppUpdateSheet(
        context,
        release: result.available!,
        currentVersion: result.currentVersion,
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.error ?? 'MonevKu v${result.currentVersion} sudah versi terbaru.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GroupCard(
      children: [
        GroupRow(
          label: 'Versi terpasang',
          value: 'v$_version',
          showDivider: true,
        ),
        GroupRow(
          label: _checking ? 'Memeriksa rilis GitHub...' : 'Periksa pembaruan',
          subtitle: 'Unduh APK rilis resmi langsung di dalam aplikasi',
          icon: Icons.system_update_outlined,
          trailing: _checking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: _checking ? null : _checkNow,
        ),
      ],
    );
  }
}
