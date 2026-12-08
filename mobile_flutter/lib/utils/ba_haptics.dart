import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum HapticIntensity {
  off('off', '关闭'),
  soft('soft', '轻柔'),
  medium('medium', '标准'),
  strong('strong', '强劲');

  final String key;
  final String label;
  const HapticIntensity(this.key, this.label);

  static HapticIntensity fromKey(String? raw) => HapticIntensity.values
      .firstWhere((e) => e.key == raw, orElse: () => HapticIntensity.medium);
}

enum FontScalePreset {
  compact('compact', '紧凑', 0.92),
  standard('standard', '标准', 1.0),
  large('large', '舒适大字', 1.12);

  final String key;
  final String label;
  final double factor;
  const FontScalePreset(this.key, this.label, this.factor);

  static FontScalePreset fromKey(String? raw) => FontScalePreset.values
      .firstWhere((e) => e.key == raw, orElse: () => FontScalePreset.standard);
}

enum HapticScene { buttons, paging, quiz }

/// 全局触感与动效运行时同步配置（由 SettingsController 自动同步）
class BaHaptics {
  static const _channel = MethodChannel('ai_pulse/device');

  static HapticIntensity intensity = HapticIntensity.medium;
  static bool enableButtons = true;
  static bool enablePaging = true;
  static bool enableQuiz = true;
  static bool reducedMotion = false;
  static bool sfxEnabled = true;
  static double sfxVolume = 0.75;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> applyHighRefreshRate(bool enabled) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setHighRefreshRate', {'enabled': enabled});
    } catch (_) {
      // Ignore in unit tests or unsupported shells
    }
  }

  static Future<String?> pickLocalImage(String slot) async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('pickLocalImage', {'slot': slot});
    } catch (_) {
      return null;
    }
  }

  // ---------- BA 风格按键音效（原生 SoundPool，<5ms 零延迟） ----------

  static Future<void> applySfxConfig({
    required bool enabled,
    required double volume,
  }) async {
    sfxEnabled = enabled;
    sfxVolume = volume.clamp(0.0, 1.0);
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setSfxConfig', {
        'enabled': sfxEnabled,
        'volume': sfxVolume,
      });
    } catch (_) {}
  }

  static void playSfx(String key, {bool force = false}) {
    if (!_isAndroid) return;
    if (!force && (!sfxEnabled || sfxVolume <= 0.01)) return;
    try {
      _channel.invokeMethod<bool>('playSfx', {'key': key});
    } catch (_) {}
  }

  static Future<String?> pickCustomSfx(String slot) async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('pickCustomSfx', {'slot': slot});
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearCustomSfx([String? slot]) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('clearCustomSfx', {'slot': slot ?? ''});
    } catch (_) {}
  }

  // ---------- 一加 ColorOS 17 流体云（Android 16+ Live Updates）& 通知系统 ----------

  static Future<({bool notificationsEnabled, bool canPostPromoted, int sdkInt, bool isCapsuleActive})>
      getNotifStatus() async {
    if (!_isAndroid) {
      return (
        notificationsEnabled: false,
        canPostPromoted: false,
        sdkInt: 0,
        isCapsuleActive: false,
      );
    }
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('getNotifStatus');
      return (
        notificationsEnabled: raw?['notificationsEnabled'] == true,
        canPostPromoted: raw?['canPostPromoted'] == true,
        sdkInt: (raw?['sdkInt'] as num?)?.toInt() ?? 0,
        isCapsuleActive: raw?['isCapsuleActive'] == true,
      );
    } catch (_) {
      return (
        notificationsEnabled: false,
        canPostPromoted: false,
        sdkInt: 0,
        isCapsuleActive: false,
      );
    }
  }

  static Future<({bool notificationsEnabled, bool canPostPromoted, int sdkInt, bool isCapsuleActive})>
      requestNotifPermission() async {
    if (!_isAndroid) return getNotifStatus();
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>('requestNotifPermission');
      return (
        notificationsEnabled: raw?['notificationsEnabled'] == true,
        canPostPromoted: raw?['canPostPromoted'] == true,
        sdkInt: (raw?['sdkInt'] as num?)?.toInt() ?? 0,
        isCapsuleActive: raw?['isCapsuleActive'] == true,
      );
    } catch (_) {
      return getNotifStatus();
    }
  }

  static Future<void> openNotifSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openNotifSettings');
    } catch (_) {}
  }

  static Future<void> openPromotedSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openPromotedSettings');
    } catch (_) {}
  }

  /// 点亮 / 更新一加 ColorOS 17 流体云挖孔胶囊（支持携带 Lv 等级、进度条与倒计时）
  static Future<bool> updateFluidCloud({
    required String title,
    required String body,
    required String shortChip,
    String subText = 'SCHALE',
    int progress = 50,
    int maxProgress = 100,
    String accentHex = '#128AFA',
    int? countdownEndMillis,
  }) async {
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('startFluidCloud', {
        'title': title,
        'body': body,
        'shortChip': shortChip,
        'subText': subText,
        'progress': progress,
        'maxProgress': maxProgress,
        'accentHex': accentHex,
        if (countdownEndMillis != null)
          'countdownEndMillis': countdownEndMillis,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopFluidCloud() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stopFluidCloud');
    } catch (_) {}
  }

  static Future<bool> sendTestNotification({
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

  /// 抽卡签字划动时的细腻脉冲触感
  static void gachaSignTick() {
    if (!_shouldTrigger(HapticScene.paging)) return;
    _nativeOrFallback(
      softMs: 6,
      softAmp: 42,
      medMs: 8,
      medAmp: 88,
      strongMs: 11,
      strongAmp: 155,
    );
  }

  /// 抽卡拆封出彩 / 蓝转粉逆转大爆发震动 + 粉彩升调音效
  static void gachaSsrBurst() {
    playSfx('gacha_ssr');
    if (intensity == HapticIntensity.off) return;
    _nativeOrFallback(
      softMs: 18,
      softAmp: 100,
      medMs: 24,
      medAmp: 195,
      strongMs: 32,
      strongAmp: 255,
      pattern: 'gachaBurst',
    );
  }

  static bool _shouldTrigger(HapticScene scene) {
    if (intensity == HapticIntensity.off) return false;
    return switch (scene) {
      HapticScene.buttons => enableButtons,
      HapticScene.paging => enablePaging,
      HapticScene.quiz => enableQuiz,
    };
  }

  static Future<void> _nativeOrFallback({
    required int softMs,
    required int softAmp,
    required int medMs,
    required int medAmp,
    required int strongMs,
    required int strongAmp,
    String pattern = 'oneShot',
    HapticIntensity? overrideIntensity,
  }) async {
    final level = overrideIntensity ?? intensity;
    if (level == HapticIntensity.off) return;

    final (ms, amp) = switch (level) {
      HapticIntensity.off => (0, 0),
      HapticIntensity.soft => (softMs, softAmp),
      HapticIntensity.medium => (medMs, medAmp),
      HapticIntensity.strong => (strongMs, strongAmp),
    };

    if (_isAndroid) {
      try {
        await _channel.invokeMethod<bool>('vibrate', {
          'durationMs': ms,
          'amplitude': amp,
          'pattern': pattern,
        });
        return;
      } catch (_) {
        // Fall through to standard Flutter haptic fallback
      }
    }

    switch (level) {
      case HapticIntensity.off:
        break;
      case HapticIntensity.soft:
        HapticFeedback.selectionClick();
      case HapticIntensity.medium:
        HapticFeedback.lightImpact();
      case HapticIntensity.strong:
        HapticFeedback.mediumImpact();
    }
  }

  /// 轻点筛选胶囊、开关、Tab 切换
  static void selection() {
    playSfx('select');
    if (!_shouldTrigger(HapticScene.buttons)) return;
    _nativeOrFallback(
      softMs: 8,
      softAmp: 46,
      medMs: 11,
      medAmp: 105,
      strongMs: 15,
      strongAmp: 185,
    );
  }

  /// 主按钮、卡片点击、发送消息
  static void button() {
    playSfx('click');
    if (!_shouldTrigger(HapticScene.buttons)) return;
    _nativeOrFallback(
      softMs: 10,
      softAmp: 62,
      medMs: 15,
      medAmp: 132,
      strongMs: 20,
      strongAmp: 215,
    );
  }

  /// 3D 翻卡、微课左右翻页
  static void paging() {
    playSfx('page');
    if (!_shouldTrigger(HapticScene.paging)) return;
    _nativeOrFallback(
      softMs: 9,
      softAmp: 58,
      medMs: 14,
      medAmp: 125,
      strongMs: 19,
      strongAmp: 205,
    );
  }

  /// 答题判分正确（清脆双脉冲上升感 + 星光和弦）
  static void quizCorrect() {
    playSfx('correct');
    if (!_shouldTrigger(HapticScene.quiz)) return;
    _nativeOrFallback(
      softMs: 10,
      softAmp: 75,
      medMs: 14,
      medAmp: 150,
      strongMs: 18,
      strongAmp: 230,
      pattern: 'doubleSuccess',
    );
  }

  /// 答题判分错误（明显双振提醒 + 柔和提示音）
  static void quizWrong() {
    playSfx('wrong');
    if (!_shouldTrigger(HapticScene.quiz)) return;
    _nativeOrFallback(
      softMs: 14,
      softAmp: 95,
      medMs: 20,
      medAmp: 180,
      strongMs: 26,
      strongAmp: 255,
      pattern: 'doubleError',
    );
  }

  /// 通关/连接成功提示
  static void celebrate() {
    playSfx('celebrate');
    if (!_shouldTrigger(HapticScene.quiz)) return;
    _nativeOrFallback(
      softMs: 12,
      softAmp: 85,
      medMs: 17,
      medAmp: 165,
      strongMs: 22,
      strongAmp: 245,
      pattern: 'doubleSuccess',
    );
  }

  /// 设置页切换强度档位时的即时试震预览（不受分场景关闭影响）
  static void previewIntensity(HapticIntensity level) {
    if (level == HapticIntensity.off) return;
    _nativeOrFallback(
      softMs: 11,
      softAmp: 68,
      medMs: 16,
      medAmp: 145,
      strongMs: 22,
      strongAmp: 235,
      overrideIntensity: level,
    );
  }
}
