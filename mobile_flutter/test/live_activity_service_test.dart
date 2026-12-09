import 'package:ai_pulse/providers/settings_provider.dart';
import 'package:ai_pulse/services/live_activity_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DeviceLiveStatus.fromMap', () {
    test('parses ColorOS Android 16 native live updates profile', () {
      final st = DeviceLiveStatus.fromMap({
        'notificationsEnabled': true,
        'canPostPromoted': true,
        'canScheduleExactAlarm': true,
        'ignoringBatteryOptimizations': true,
        'sdkInt': 36,
        'manufacturer': 'OnePlus',
        'romFamily': 'color_os',
        'romDisplayName': 'ColorOS 17',
        'liveFeatureName': '流体云',
        'activeEngineId': 'android16_live_updates',
        'activeEngineLabel': 'Android 16 原生实况',
        'isCapsuleActive': true,
      });

      expect(st.notificationsEnabled, isTrue);
      expect(st.canPostPromoted, isTrue);
      expect(st.isColorOs, isTrue);
      expect(st.isHyperOs, isFalse);
      expect(st.supportsNativePromoted, isTrue);
      expect(st.deviceBadge, 'ColorOS 17 · API 36');
      expect(st.liveFeatureName, '流体云');
      expect(st.activeEngineLabel, 'Android 16 原生实况');
    });

    test('parses Xiaomi HyperOS Android 15 profile', () {
      final st = DeviceLiveStatus.fromMap({
        'notificationsEnabled': true,
        'canPostPromoted': false,
        'canScheduleExactAlarm': false,
        'ignoringBatteryOptimizations': false,
        'sdkInt': 35,
        'manufacturer': 'Xiaomi',
        'romFamily': 'hyper_os',
        'romDisplayName': 'HyperOS 2',
        'liveFeatureName': '焦点通知',
        'activeEngineId': 'hyperos_focus',
        'activeEngineLabel': 'HyperOS 焦点通知',
        'isCapsuleActive': false,
      });

      expect(st.isHyperOs, isTrue);
      expect(st.supportsNativePromoted, isFalse);
      expect(st.canScheduleExactAlarm, isFalse);
      expect(st.liveFeatureName, '焦点通知');
      expect(st.deviceBadge, 'HyperOS 2 · API 35');
    });

    test('handles null or malformed map safely with clean defaults', () {
      final empty = DeviceLiveStatus.fromMap(null);
      expect(empty.notificationsEnabled, isFalse);
      expect(empty.romFamily, 'aosp_other');
      expect(empty.liveFeatureName, '实况胶囊');
      expect(empty.activeEngineId, 'universal_schale_card');

      final partial = DeviceLiveStatus.fromMap({
        'sdkInt': 34,
        'romDisplayName': '   ',
      });
      expect(partial.sdkInt, 34);
      expect(partial.romDisplayName, 'Android');
      expect(partial.deviceBadge, 'Android · API 34');
    });
  });

  group('LiveStudySnapshot.toChannelArgs', () {
    test('clamps progress, maxProgress, and shortChip length safely', () {
      const snap = LiveStudySnapshot(
        title: 'Lv.3 Sensei · 夏莱执勤 3/4',
        body: 'EXP 65/150 · 青辉石 550',
        shortChip: '  Lv12 99/100 溢出截断  ',
        progress: 180,
        maxProgress: 0,
        mode: 'raid',
        preferredStyle: LiveCardStyle.schaleCard,
        hyperOsFocusEnabled: false,
        countdownEndMillis: 1234567890,
      );

      final args = snap.toChannelArgs();
      expect(args['maxProgress'], 1);
      expect(args['progress'], 1);
      expect((args['shortChip'] as String).length, lessThanOrEqualTo(7));
      expect(args['mode'], 'raid');
      expect(args['preferredStyle'], 'schale_card');
      expect(args['hyperOsFocusEnabled'], isFalse);
      expect(args['countdownEndMillis'], 1234567890);
    });

    test('uses default chip when empty', () {
      const snap = LiveStudySnapshot(
        title: 'T',
        body: 'B',
        shortChip: '   ',
        progress: -10,
        maxProgress: 100,
      );
      final args = snap.toChannelArgs();
      expect(args['shortChip'], '夏莱执勤');
      expect(args['progress'], 0);
      expect(args.containsKey('countdownEndMillis'), isFalse);
    });
  });

  group('AppSettings live card serialization', () {
    test('persists and restores liveCardStyle and hyperOsFocusEnabled', () {
      const original = AppSettings(
        liveCardStyle: LiveCardStyle.schaleCard,
        hyperOsFocusEnabled: false,
      );
      final decoded = AppSettings.fromJson(original.toJson());
      expect(decoded.liveCardStyle, LiveCardStyle.schaleCard);
      expect(decoded.hyperOsFocusEnabled, isFalse);
    });

    test('defaults gracefully for legacy saved settings JSON', () {
      final decoded = AppSettings.fromJson({
        'senseiName': 'Sensei',
        'fluidCloudAutoRaid': true,
      });
      expect(decoded.liveCardStyle, LiveCardStyle.auto);
      expect(decoded.hyperOsFocusEnabled, isTrue);
    });
  });
}
