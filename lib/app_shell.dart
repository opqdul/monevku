import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/calc.dart' as calc;
import 'core/formatters.dart';
import 'providers.dart';
import 'sync/native_bridge.dart';
import 'sync/notification_service.dart';
import 'sync/sync_tasks.dart';
import 'ui/pages/akun_page.dart';
import 'ui/pages/beranda_page.dart';
import 'ui/pages/login_page.dart';
import 'ui/pages/pengumuman_page.dart';
import 'ui/pages/riwayat_page.dart';
import 'ui/pages/uang_saku_page.dart';
import 'ui/widgets/app_widgets.dart';
import 'ui/widgets/update_sheet.dart';
import 'update/app_updater.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    );

    final session = ref.watch(sessionProvider);
    final child = session.when(
      loading: () => const _SplashPane(),
      error: (_, _) => Scaffold(
        body: SafeArea(
          child: ErrorPane(
            title: 'Tidak bisa menyambung',
            message:
                'Gagal menyambung ke MagangHub. Periksa koneksi internet lalu coba lagi.',
            onRetry: () => ref.invalidate(sessionProvider),
          ),
        ),
      ),
      data: (phase) => phase == SessionPhase.loggedIn
          ? const _MainTabs()
          : const LoginPage(),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(value: overlay, child: child);
  }
}

class _SplashPane extends StatelessWidget {
  const _SplashPane();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBrandMark(size: 64),
            SizedBox(height: 22),
            SizedBox(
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

class _MainTabs extends ConsumerStatefulWidget {
  const _MainTabs();

  @override
  ConsumerState<_MainTabs> createState() => _MainTabsState();
}

class _MainTabsState extends ConsumerState<_MainTabs>
    with WidgetsBindingObserver {
  int _index = 0;
  bool _updateSheetShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        // Hanya meminta izin notifikasi biasa saat pertama masuk (tidak melempar
        // pengguna ke Pengaturan Android untuk izin alarm).
        await NotificationService.instance.requestNotificationPermission();
      } catch (_) {}
      await _catchUpReminder();
      await _checkUpdateOnLaunch();
    });
  }

  Future<void> _checkUpdateOnLaunch() async {
    if (_updateSheetShown || !mounted) return;
    try {
      final release = await ref.read(appUpdateProvider.future);
      if (release == null || !mounted || _updateSheetShown) return;
      _updateSheetShown = true;
      final currentVersion = await NativeBridge.appVersion();
      if (!mounted) return;
      await showAppUpdateSheet(
        context,
        release: release,
        currentVersion: currentVersion,
      );
    } catch (_) {}
  }

  Future<void> _catchUpReminder() async {
    try {
      final state = await ref.read(berandaProvider.future);
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if ((prefs.getString(backgroundWorkerErrorKey) ?? '').isNotEmpty) {
        await prefs.setString(backgroundWorkerErrorKey, '');
      }
      final hour = prefs.getInt(reminderHourKey) ?? 19;
      final minute = prefs.getInt(reminderMinuteKey) ?? 0;
      final nowWib = toWibWallClock(DateTime.now());
      final todayKey = calc.dateKey(nowWib);
      final status = state.view.logbookStatus;

      if (status != LogbookStatus.empty && status != LogbookStatus.needAction) {
        await NotificationService.instance.cancelReminder();
        return;
      }

      final decision = calc.LogbookReminder.decide(
        nowMinutes: calc.LogbookReminder.minutesOf(nowWib),
        reminderMinutes: hour * 60 + minute,
        alreadyRemindedToday: prefs.getString(lastReminderDateKey) == todayKey,
        offDay: false,
        hasLogToday: false,
      );
      if (decision != calc.ReminderDecision.send) return;

      final remaining = wibMidnightAfter(nowWib).difference(nowWib);
      await NotificationService.instance
          .showLogbookReminder(formatCountdown(remaining));
      await prefs.setString(lastReminderDateKey, todayKey);
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    // Perbarui warna widget secara lokal tanpa memicu muat ulang jaringan.
    ref.read(berandaProvider.notifier).pushWidgetOnly();
  }

  Future<void> _handleRefresh() async {
    final err = await ref.read(berandaProvider.notifier).refresh();
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final beranda = ref.watch(berandaProvider);
    final updateRelease = ref.watch(appUpdateProvider).value;
    final state = beranda.value;
    final unreadCount = state?.view.unreadAnnouncements ?? 0;

    final pages = <Widget>[
      beranda.when(
        loading: () => const LoadingSkeleton(),
        error: (_, _) => ErrorPane(
          message: 'Gagal memuat data magang. Periksa koneksi lalu coba lagi.',
          onRetry: _handleRefresh,
        ),
        data: (loaded) => RefreshIndicator(
          onRefresh: _handleRefresh,
          child: BerandaPage(
            data: loaded.view,
            isRefreshing: loaded.isRefreshing,
            availableUpdate: updateRelease,
            onOpenUpdate: updateRelease == null
                ? null
                : () => _openUpdateSheet(updateRelease),
            onOpenSettings: () => _openAkun(context, loaded),
            onSync: _handleRefresh,
            onOpenWebsite: _openOfficialSite,
            onOpenHistory: () => setState(() => _index = 1),
            onOpenStipend: () => setState(() => _index = 2),
            onOpenAnnouncements: () => setState(() => _index = 3),
            onOpenAnnouncement: (id) => _openAnnouncement(context, loaded, id),
          ),
        ),
      ),
      beranda.isLoading && state == null
          ? const LoadingSkeleton()
          : RiwayatPage(
              state: state,
              onRefresh: _handleRefresh,
              onOpenSettings:
                  state == null ? null : () => _openAkun(context, state),
            ),
      beranda.isLoading && state == null
          ? const LoadingSkeleton()
          : UangSakuPage(
              state: state,
              onRefresh: _handleRefresh,
              onOpenSettings:
                  state == null ? null : () => _openAkun(context, state),
            ),
      beranda.isLoading && state == null
          ? const LoadingSkeleton()
          : PengumumanPage(
              state: state,
              onOpen: (id) => _openAnnouncement(context, state, id),
              onMarkAllRead: () =>
                  ref.read(berandaProvider.notifier).markAllAnnouncementsRead(),
              onRefresh: _handleRefresh,
              onOpenSettings:
                  state == null ? null : () => _openAkun(context, state),
            ),
    ];

    Widget announcementIcon(bool selected) => Badge(
          isLabelVisible: unreadCount > 0,
          label: Text('$unreadCount'),
          child: Icon(
            selected ? Icons.campaign_rounded : Icons.campaign_outlined,
          ),
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final expanded = constraints.maxWidth >= 600;

        if (expanded) {
          return Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: (v) => setState(() => _index = v),
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      const NavigationRailDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home_rounded),
                        label: Text('Beranda'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.calendar_month_outlined),
                        selectedIcon: Icon(Icons.calendar_month_rounded),
                        label: Text('Riwayat'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.account_balance_wallet_outlined),
                        selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                        label: Text('Uang saku'),
                      ),
                      NavigationRailDestination(
                        icon: announcementIcon(false),
                        selectedIcon: announcementIcon(true),
                        label: const Text('Info'),
                      ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: IndexedStack(index: _index, children: pages),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(index: _index, children: pages),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (value) => setState(() => _index = value),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Beranda',
              ),
              const NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Riwayat',
              ),
              const NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'Uang saku',
              ),
              NavigationDestination(
                icon: announcementIcon(false),
                selectedIcon: announcementIcon(true),
                label: 'Info',
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openOfficialSite() async {
    await launchUrl(
      Uri.parse('https://monev.maganghub.kemnaker.go.id/dashboard'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _openUpdateSheet(AppRelease release) async {
    final version = await NativeBridge.appVersion();
    if (!mounted) return;
    await showAppUpdateSheet(
      context,
      release: release,
      currentVersion: version,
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
