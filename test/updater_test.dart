import 'package:flutter_test/flutter_test.dart';
import 'package:monevku/update/app_updater.dart';

void main() {
  group('AppUpdater.compareVersions', () {
    test('membandingkan versi semantik dengan benar', () {
      expect(AppUpdater.compareVersions('0.2.0', '0.1.5'), greaterThan(0));
      expect(AppUpdater.compareVersions('v0.10.0', '0.2.0'), greaterThan(0));
      expect(AppUpdater.compareVersions('0.2.0', 'v0.2.0+7'), 0);
      expect(AppUpdater.compareVersions('0.1.5', '0.2.0'), lessThan(0));
    });
  });

  group('AppUpdater.selectBestAsset', () {
    const assets = [
      {
        'name': 'MonevKu-0.2.0-universal.apk',
        'browser_download_url':
            'https://github.com/opqdul/monevku/releases/download/v0.2.0/MonevKu-0.2.0-universal.apk',
        'size': 25000000,
      },
      {
        'name': 'MonevKu-0.2.0-arm64-v8a.apk',
        'browser_download_url':
            'https://github.com/opqdul/monevku/releases/download/v0.2.0/MonevKu-0.2.0-arm64-v8a.apk',
        'size': 18000000,
      },
    ];

    test('memilih arm64-v8a untuk ponsel 64-bit seperti Pixel 7a', () {
      final picked =
          AppUpdater.selectBestAsset(assets, const ['arm64-v8a', 'armeabi-v7a']);
      expect(picked?['name'], 'MonevKu-0.2.0-arm64-v8a.apk');
    });

    test('jatuh ke universal pada perangkat non-arm64', () {
      final picked = AppUpdater.selectBestAsset(assets, const ['armeabi-v7a']);
      expect(picked?['name'], 'MonevKu-0.2.0-universal.apk');
    });
  });
}
