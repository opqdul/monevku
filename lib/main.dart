import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'sync/notification_service.dart';
import 'sync/sync_scheduler.dart';
import 'sync/sync_tasks.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await NotificationService.instance.init();
  final prefs = await SharedPreferences.getInstance();
  final error = await SyncScheduler.ensureScheduled(
    reminderHour: prefs.getInt(reminderHourKey) ?? 19,
    reminderMinute: prefs.getInt(reminderMinuteKey) ?? 0,
  );
  await prefs.setString(backgroundSyncErrorKey, error ?? '');
  if (error != null) {
    debugPrint('Penjadwalan latar gagal: $error');
  }
  runApp(const ProviderScope(child: MonevKuApp()));
}

class MonevKuApp extends StatelessWidget {
  const MonevKuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MonevKu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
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
