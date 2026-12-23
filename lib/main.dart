import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'data/local/app_settings.dart';
import 'providers.dart';
import 'sync/notification_service.dart';
import 'sync/sync_scheduler.dart';
import 'sync/sync_tasks.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  runApp(const ProviderScope(child: MonevKuApp()));

  // Inisialisasi notifikasi dan penjadwal latar dijalankan setelah frame pertama
  // agar peluncuran aplikasi tetap cepat.
  unawaited(_initBackgroundServices());
}

Future<void> _initBackgroundServices() async {
  try {
    await NotificationService.instance.init();
    final prefs = await SharedPreferences.getInstance();
    final fullScreen = await AppSettings.fullScreenAlarmEnabled();
    final error = await SyncScheduler.ensureScheduled(
      reminderHour: prefs.getInt(reminderHourKey) ?? 19,
      reminderMinute: prefs.getInt(reminderMinuteKey) ?? 0,
      fullScreenAlarm: fullScreen,
    );
    await prefs.setString(backgroundSyncErrorKey, error ?? '');
    if (error != null) {
      debugPrint('Penjadwalan latar gagal: $error');
    }
  } catch (error) {
    debugPrint('Inisialisasi layanan latar gagal: $error');
  }
}

class MonevKuApp extends ConsumerWidget {
  const MonevKuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'MonevKu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AppShell(),
    );
  }
}
