import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// User-selectable rendering style for live study status cards.
enum LiveCardStyle {
  auto('auto', '自动适配（推荐）'),
  schaleCard('schale_card', '夏莱四色卡片');

  final String key;
  final String label;
  const LiveCardStyle(this.key, this.label);

  static LiveCardStyle fromKey(String? raw) => LiveCardStyle.values.firstWhere(
        (e) => e.key == raw,
        orElse: () => LiveCardStyle.auto,
      );
}

/// Platform-agnostic device capability & diagnostic snapshot for live capsules and reminders.
class DeviceLiveStatus {
  final bool notificationsEnabled;
  final bool canPostPromoted;
  final bool canScheduleExactAlarm;
  final bool ignoringBatteryOptimizations;
  final int sdkInt;
  final String manufacturer;
  final String romFamily;
  final String romDisplayName;
  final String liveFeatureName;
  final String activeEngineId;
  final String activeEngineLabel;
  final bool isCapsuleActive;

  const DeviceLiveStatus({
    this.notificationsEnabled = false,
    this.canPostPromoted = false,
    this.canScheduleExactAlarm = false,
    this.ignoringBatteryOptimizations = false,
    this.sdkInt = 0,
    this.manufacturer = 'Android',
    this.romFamily = 'aosp_other',
    this.romDisplayName = 'Android',
    this.liveFeatureName = '实况胶囊',
    this.activeEngineId = 'universal_schale_card',
    this.activeEngineLabel = '夏莱四色进度卡',
    this.isCapsuleActive = false,
  });

  bool get isHyperOs => romFamily == 'hyper_os';
  bool get isColorOs => romFamily == 'color_os';
  bool get supportsNativePromoted => sdkInt >= 36;
  String get deviceBadge => sdkInt > 0 ? '$romDisplayName · API $sdkInt' : romDisplayName;

  factory DeviceLiveStatus.fromMap(Map<Object?, Object?>? raw) {
    if (raw == null) return const DeviceLiveStatus();
    String str(String key, String fallback) {
      final v = raw[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      return fallback;
    }

    return DeviceLiveStatus(
      notificationsEnabled: raw['notificationsEnabled'] == true,
      canPostPromoted: raw['canPostPromoted'] == true,
      canScheduleExactAlarm: raw['canScheduleExactAlarm'] == true,
      ignoringBatteryOptimizations: raw['ignoringBatteryOptimizations'] == true,
      sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
      manufacturer: str('manufacturer', 'Android'),
      romFamily: str('romFamily', 'aosp_other'),
      romDisplayName: str('romDisplayName', 'Android'),
      liveFeatureName: str('liveFeatureName', '实况胶囊'),
      activeEngineId: str('activeEngineId', 'universal_schale_card'),
      activeEngineLabel: str('activeEngineLabel', '夏莱四色进度卡'),
      isCapsuleActive: raw['isCapsuleActive'] == true,
    );
  }
}

/// Platform-agnostic live study activity payload (ready for Android multi-OEM & future iOS ActivityKit).
class LiveStudySnapshot {
  final String title;
  final String body;
  final String shortChip;
  final String subText;
  final int progress;
  final int maxProgress;
  final String accentHex;
  final String mode; // 'duty' | 'raid' | 'focus'
  final int? countdownEndMillis;
  final LiveCardStyle preferredStyle;
  final bool hyperOsFocusEnabled;

  const LiveStudySnapshot({
    required this.title,
    required this.body,
    required this.shortChip,
    this.subText = 'SCHALE 蔚蓝智档',
    this.progress = 50,
    this.maxProgress = 100,
    this.accentHex = '#128AFA',
    this.mode = 'duty',
    this.countdownEndMillis,
    this.preferredStyle = LiveCardStyle.auto,
    this.hyperOsFocusEnabled = true,
  });

  Map<String, Object> toChannelArgs() {
    final safeMax = maxProgress < 1 ? 1 : maxProgress;
    final safeProg = progress.clamp(0, safeMax);
    final trimmedChip = shortChip.trim();
    final safeChip = trimmedChip.isEmpty
        ? '夏莱执勤'
        : (trimmedChip.length > 7 ? trimmedChip.substring(0, 7) : trimmedChip);

    return <String, Object>{
      'title': title,
      'body': body,
      'shortChip': safeChip,
      'subText': subText,
      'progress': safeProg,
      'maxProgress': safeMax,
      'accentHex': accentHex,
      'mode': mode,
      'preferredStyle': preferredStyle.key,
      'hyperOsFocusEnabled': hyperOsFocusEnabled,
      if (countdownEndMillis != null) 'countdownEndMillis': countdownEndMillis!,
    };
  }
}

/// Unified multi-OEM live capsule, Schale progress card, and offline reminder bridge.
class LiveActivityService {
  static const _channel = MethodChannel('ai_pulse/device');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<DeviceLiveStatus> getStatus({
    LiveCardStyle preferredStyle = LiveCardStyle.auto,
    bool hyperOsFocusEnabled = true,
  }) async {
    if (!_isAndroid) return const DeviceLiveStatus();
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'getNotifStatus',
        {
          'preferredStyle': preferredStyle.key,
          'hyperOsFocusEnabled': hyperOsFocusEnabled,
        },
      );
      return DeviceLiveStatus.fromMap(raw);
    } catch (_) {
      return const DeviceLiveStatus();
    }
  }

  static Future<DeviceLiveStatus> requestPermission({
    LiveCardStyle preferredStyle = LiveCardStyle.auto,
    bool hyperOsFocusEnabled = true,
  }) async {
    if (!_isAndroid) return const DeviceLiveStatus();
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'requestNotifPermission',
      );
      if (raw != null && raw.containsKey('romFamily')) {
        return DeviceLiveStatus.fromMap(raw);
      }
      return await getStatus(
        preferredStyle: preferredStyle,
        hyperOsFocusEnabled: hyperOsFocusEnabled,
      );
    } catch (_) {
      return const DeviceLiveStatus();
    }
  }

  static Future<bool> updateLiveActivity(LiveStudySnapshot snapshot) async {
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'startFluidCloud',
        snapshot.toChannelArgs(),
      );
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopLiveActivity() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stopFluidCloud');
    } catch (_) {}
  }

  static Future<bool> sendInstantNotification({
    required String title,
    required String body,
  }) async {
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('sendTestNotification', {
        'title': title,
        'body': body,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> scheduleDailyReminder({
    required String slot,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('scheduleReminder', {
        'slot': slot,
        'hour': hour,
        'minute': minute,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  static Future<void> cancelDailyReminder(String slot) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancelReminder', {'slot': slot});
    } catch (_) {}
  }

  static Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openNotifSettings');
    } catch (_) {}
  }

  static Future<void> openLiveUpdateSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openPromotedSettings');
    } catch (_) {}
  }

  static Future<void> openExactAlarmSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> openBatterySettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openBatterySettings');
    } catch (_) {}
  }
}
