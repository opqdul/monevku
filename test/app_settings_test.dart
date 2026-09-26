import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/data/local/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pengaturan UMK manual', () {
    test('belum diatur menghasilkan null', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await AppSettings.umkOverride(), isNull);
    });

    test('nilai yang disimpan bisa dibaca kembali', () async {
      SharedPreferences.setMockInitialValues({});
      await AppSettings.setUmkOverride(3500000);
      expect(await AppSettings.umkOverride(), 3500000);
    });

    test('nilai nol atau kosong menghapus pengaturan', () async {
      SharedPreferences.setMockInitialValues({AppSettings.umkOverrideKey: 3500000});
      await AppSettings.setUmkOverride(0);
      expect(await AppSettings.umkOverride(), isNull);

      await AppSettings.setUmkOverride(3000000);
      await AppSettings.setUmkOverride(null);
      expect(await AppSettings.umkOverride(), isNull);
    });
  });
}
