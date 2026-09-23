import 'package:home_widget/home_widget.dart';

/// Menulis data ke widget layar utama lalu memintanya menggambar ulang.
class HomeWidgetService {
  const HomeWidgetService._();

  static const _androidName = 'LogbookWidgetProvider';

  static Future<void> push(Map<String, String> data) async {
    try {
      for (final entry in data.entries) {
        await HomeWidget.saveWidgetData<String>(entry.key, entry.value);
      }
      await HomeWidget.updateWidget(androidName: _androidName);
    } catch (_) {
      // widget hanya pelengkap, kegagalan di sini tidak boleh mengganggu aplikasi
    }
  }
}
