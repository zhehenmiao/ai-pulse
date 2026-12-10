import 'package:ai_pulse/services/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUpdateService.compareSemver', () {
    test('compares major, minor, patch numerically with v prefix and build metadata', () {
      expect(AppUpdateService.compareSemver('2.1.0', '2.2.0'), lessThan(0));
      expect(AppUpdateService.compareSemver('v2.2.0', '2.2.0+3'), equals(0));
      expect(AppUpdateService.compareSemver('2.2.0', '2.10.0'), lessThan(0));
      expect(AppUpdateService.compareSemver('2.3.1', '2.3.0'), greaterThan(0));
      expect(AppUpdateService.compareSemver('v3.0.0-beta.1', '2.9.9'), greaterThan(0));
    });
  });

  group('AppUpdateService release parsing & asset selection', () {
    test('prefers arm64 apk over universal apk and ignores non-apk assets', () {
      final best = AppUpdateService.selectBestApkAsset([
        {'name': 'checksums.txt', 'browser_download_url': 'https://example.com/c.txt'},
        {'name': 'BluePulse-v2.3.0-universal.apk', 'browser_download_url': 'https://example.com/u.apk', 'size': 53000000},
        {'name': 'BluePulse-v2.3.0-android-arm64.apk', 'browser_download_url': 'https://example.com/a.apk', 'size': 19500000},
      ]);
      expect(best?['name'], 'BluePulse-v2.3.0-android-arm64.apk');
      expect(best?['size'], 19500000);
    });

    test('falls back to generic apk when no arm64 asset exists', () {
      final best = AppUpdateService.selectBestApkAsset([
        {'name': 'BluePulse-v2.3.0.apk', 'browser_download_url': 'https://example.com/app.apk'},
      ]);
      expect(best?['name'], 'BluePulse-v2.3.0.apk');
    });

    test('extracts SHA-256 digest from release notes', () {
      const notes = '## v2.2.0\nSHA-256: `8bd34bc2393f346918cfa89ff3d1d569a6471cd56d6beab82800b02e30e8ac82`';
      expect(
        AppUpdateService.extractSha256FromReleaseNotes(notes),
        '8BD34BC2393F346918CFA89FF3D1D569A6471CD56D6BEAB82800B02E30E8AC82',
      );
      expect(AppUpdateService.extractSha256FromReleaseNotes('No hash here'), isNull);
    });

    test('builds China mirror URL cleanly without double prefixing', () {
      const raw = 'https://github.com/zhehenmiao/blue-pulse/releases/download/v2.2.0/BluePulse.apk';
      final mirrored = AppUpdateService.buildDownloadUrl(raw, useChinaMirror: true);
      expect(mirrored, 'https://gh-proxy.com/$raw');
      expect(AppUpdateService.buildDownloadUrl(mirrored, useChinaMirror: true), mirrored);
      expect(AppUpdateService.buildDownloadUrl(raw, useChinaMirror: false), raw);
    });
  });
}
