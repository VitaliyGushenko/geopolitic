import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/services/update/update_models.dart';

void main() {
  group('compareVersions', () {
    test('сравнивает числа, а не строки', () {
      expect(compareVersions('1.10', '1.9'), 1);
      expect(compareVersions('0.1.0', '0.1.1'), -1);
      expect(compareVersions('0.1.1', '0.1.1'), 0);
    });

    test('дополняет недостающие части нулями', () {
      expect(compareVersions('1.0', '1.0.0'), 0);
      expect(compareVersions('1', '1.0.1'), -1);
    });
  });

  group('versionCodeFromName', () {
    test('считает код по схеме major/minor/patch', () {
      expect(versionCodeFromName('0.1.0'), 100);
      expect(versionCodeFromName('0.1.1'), 101);
      expect(versionCodeFromName('1.2.3'), 10203);
    });
  });

  group('UpdateInfo', () {
    test('разбирает update.json и сравнивает версии', () {
      const manifest = '''
      {
        "versionCode": 101,
        "versionName": "0.1.1",
        "channel": "stable",
        "apkAsset": "geopolitica-0.1.1.apk",
        "apkUrl": "https://example.com/geopolitica-0.1.1.apk",
        "sha256": "abc123",
        "sizeBytes": 12345,
        "minSupportedVersionCode": 100,
        "force": false,
        "rolloutPercent": 100,
        "changelog": "Проверка обновления"
      }
      ''';

      final info = UpdateInfo.tryParse(
        manifest,
        fallbackApkUrl: 'https://example.com/fallback.apk',
      );

      expect(info, isNotNull);
      expect(info!.versionName, '0.1.1');
      expect(info.versionCode, 101);
      expect(info.sha256, 'abc123');
      expect(info.apkUrl, endsWith('geopolitica-0.1.1.apk'));
      expect(
        info.isNewerThan(const AppVersion(name: '0.1.0', code: 100)),
        isTrue,
      );
      expect(
        info.isNewerThan(const AppVersion(name: '0.1.1', code: 101)),
        isFalse,
      );
      expect(
        info.isForcedFor(const AppVersion(name: '0.1.0', code: 100)),
        isFalse,
      );
    });

    test('понимает обязательное обновление', () {
      final info = UpdateInfo.tryParse(
        '{"versionName":"0.2.0","versionCode":200,'
        '"minSupportedVersionCode":101,"force":false,'
        '"apkUrl":"https://example.com/app.apk"}',
        fallbackApkUrl: 'https://example.com/fallback.apk',
      );

      expect(info, isNotNull);
      expect(
        info!.isForcedFor(const AppVersion(name: '0.1.0', code: 100)),
        isTrue,
      );
    });
  });
}
