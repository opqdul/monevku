import 'package:flutter/services.dart';

/// Jembatan ke fitur native Android: alarm layar penuh (`setAlarmClock` +
/// `USE_FULL_SCREEN_INTENT`), cek ABI perangkat, versi terpasang, dan pemasang
/// APK rilis lewat `FileProvider`.
class NativeBridge {
  const NativeBridge._();

  static const _channel = MethodChannel('com.adul.monevku/native');

  static Future<bool> canUseFullScreenIntent() async {
    try {
      return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ??
          true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openFullScreenIntentSettings() async {
    try {
      await _channel.invokeMethod<void>('openFullScreenIntentSettings');
    } catch (_) {}
  }

  static Future<bool> scheduleFullScreenAlarm({
    required int triggerAtMillis,
    required int deadlineMillis,
    required String title,
    required String subtitle,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('scheduleFullScreenAlarm', {
            'triggerAtMillis': triggerAtMillis,
            'deadlineMillis': deadlineMillis,
            'title': title,
            'subtitle': subtitle,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelFullScreenAlarm() async {
    try {
      await _channel.invokeMethod<void>('cancelFullScreenAlarm');
    } catch (_) {}
  }

  static Future<bool> triggerTestFullScreenAlarm() async {
    try {
      return await _channel.invokeMethod<bool>('triggerTestFullScreenAlarm') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<String>> supportedAbis() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('supportedAbis');
      return raw?.map((e) => '$e').toList(growable: false) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  static Future<String?> tryAppVersion() async {
    try {
      final v = await _channel.invokeMethod<String>('appVersion');
      return v != null && v.trim().isNotEmpty ? v.trim() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<String> appVersion() async {
    return await tryAppVersion() ?? '0.2.2';
  }

  static Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _channel
              .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openBatteryOptimizationSettings() async {
    try {
      await _channel.invokeMethod<void>('openBatteryOptimizationSettings');
    } catch (_) {}
  }

  static Future<bool> canRequestPackageInstalls() async {
    try {
      return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openUnknownSourcesSettings() async {
    try {
      await _channel.invokeMethod<void>('openUnknownSourcesSettings');
    } catch (_) {}
  }

  static Future<bool> installApk(String filePath) async {
    try {
      return await _channel.invokeMethod<bool>('installApk', {
            'filePath': filePath,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
