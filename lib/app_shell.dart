import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/calc.dart' as calc;
import 'core/formatters.dart';
import 'providers.dart';
import 'sync/notification_service.dart';
import 'sync/sync_tasks.dart';
import 'ui/pages/beranda_page.dart';
import 'ui/pages/login_page.dart';
import 'ui/pages/other_pages.dart';
import 'ui/theme/app_colors.dart';
import 'ui/widgets/soft_card.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return session.when(
      loading: () => const _SplashPane(),
      error: (error, _) => _SessionErrorPane(
        onRetry: () => ref.invalidate(sessionProvider),
      ),
      data: (phase) => phase == SessionPhase.loggedIn
          ? const _MainTabs()
          : const LoginPage(),
    );
  }
}

class _SplashPane extends StatelessWidget {
  const _SplashPane();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.insights_rounded,
                size: 38,
                color: scheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionErrorPane extends StatelessWidget {
  const _SessionErrorPane({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: SoftCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TintedIcon(
                    icon: Icons.cloud_off_rounded,
                    color: context.status.danger,
                    size: 52,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tidak bisa menyambung ke MagangHub. Periksa koneksi lalu coba lagi.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onRetry,
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MainTabs extends ConsumerStatefulWidget {
  const _MainTabs();

  @override
  ConsumerState<_MainTabs> createState() => _MainTabsState();
}

class _MainTabsState extends ConsumerState<_MainTabs> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await NotificationService.instance.requestPermission();
      } catch (_) {
        // izin notifikasi opsional
      }
      await _catchUpReminder();
    });
  }

  /// Mengirim pengingat yang terlewat, misalnya ketika tugas latar ditunda
  /// sistem sehingga pengingat pada jamnya tidak pernah berjalan.
  Future<void> _catchUpReminder() async {
    try {
      final state = await ref.read(berandaProvider.future);
      final prefs = await SharedPreferences.getInstance();
      // Worker latar menulis catatan pengingat dari isolate lain, jadi cache
      // lokal harus disegarkan supaya pengingat tidak terkirim dua kali.
      await prefs.reload();
      // Data akun berhasil dimuat, artinya sesi sehat. Pesan "sesi berakhir"
      // yang ditinggalkan worker saat aplikasi belum sempat login jadi tidak
      // relevan lagi, dan menampilkannya hanya membingungkan pengguna.
      if ((prefs.getString(backgroundWorkerErrorKey) ?? '').isNotEmpty) {
        await prefs.setString(backgroundWorkerErrorKey, '');
      }
      final hour = prefs.getInt(reminderHourKey) ?? 19;
      final minute = prefs.getInt(reminderMinuteKey) ?? 0;
      final now = DateTime.now();
      final todayKey = calc.dateKey(now);
      final status = state.view.logbookStatus;

      if (status != LogbookStatus.empty) {
        await NotificationService.instance.cancelReminder();
        return;
      }

      final decision = calc.LogbookReminder.decide(
        nowMinutes: calc.LogbookReminder.minutesOf(now),
        reminderMinutes: hour * 60 + minute,
        alreadyRemindedToday: prefs.getString(lastReminderDateKey) == todayKey,
        offDay: status == LogbookStatus.offDay,
        hasLogToday: status != LogbookStatus.empty,
      );
      if (decision != calc.ReminderDecision.send) return;

      final midnight = DateTime(now.year, now.month, now.day + 1);
      await NotificationService.instance
          .showLogbookReminder(formatCountdown(midnight.difference(now)));
      await prefs.setString(lastReminderDateKey, todayKey);
    } catch (_) {
      // pengingat susulan bersifat pelengkap
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Widget menggambar ulang saat tema sistem berubah, supaya warna statusnya
  /// ikut menyesuaikan mode terang atau gelap.
  @override
  void didChangePlatformBrightness() {
    ref.read(berandaProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final beranda = ref.watch(berandaProvider);
    final berandaNotifier = ref.read(berandaProvider.notifier);

    final pages = <Widget>[
      beranda.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _LoadErrorPane(
          onRetry: () => berandaNotifier.refresh(),
        ),
        data: (state) => RefreshIndicator(
          onRefresh: berandaNotifier.refresh,
          child: BerandaPage(
            data: state.view,
            onOpenSettings: () => _openAkun(context, state),
            onSync: berandaNotifier.refresh,
            onOpenWebsite: _openOfficialSite,
            onOpenStipend: () => setState(() => _index = 2),
            onOpenAnnouncements: () => setState(() => _index = 3),
            onOpenAnnouncement: (id) => _openAnnouncement(context, state, id),
          ),
        ),
      ),
      RiwayatPage(state: beranda.value),
      UangSakuPage(state: beranda.value),
      PengumumanPage(
        state: beranda.value,
        onOpen: (id) => _openAnnouncement(context, beranda.value, id),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet_rounded),
            label: 'Uang saku',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign_rounded),
            label: 'Pengumuman',
          ),
        ],
      ),
    );
  }

  Future<void> _openOfficialSite() async {
    await launchUrl(
      Uri.parse('https://monev.maganghub.kemnaker.go.id/dashboard'),
      mode: LaunchMode.externalApplication,
    );
  }

  void _openAnnouncement(BuildContext context, BerandaState? state, int id) {
    if (state == null) return;
    final item = state.announcements.where((a) => a.id == id).firstOrNull;
    if (item == null) return;
    ref.read(berandaProvider.notifier).markAnnouncementRead(id);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AnnouncementDetailPage(item: item)),
    );
  }

  void _openAkun(BuildContext context, BerandaState state) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (routeContext) => AkunPage(
          state: state,
          onLogout: () async {
            await ref.read(sessionProvider.notifier).logout();
            if (routeContext.mounted) Navigator.of(routeContext).maybePop();
          },
          onLogoutKeepCredentials: () async {
            await ref.read(sessionProvider.notifier).logoutKeepingCredentials();
            if (routeContext.mounted) Navigator.of(routeContext).maybePop();
          },
        ),
      ),
    );
  }
}

class _LoadErrorPane extends StatelessWidget {
  const _LoadErrorPane({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SoftCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TintedIcon(
                icon: Icons.warning_amber_rounded,
                color: context.status.warning,
                size: 52,
              ),
              const SizedBox(height: 16),
              Text(
                'Gagal memuat data magang. Coba lagi sebentar.',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
