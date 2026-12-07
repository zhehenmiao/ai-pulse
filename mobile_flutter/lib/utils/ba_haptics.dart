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

  /// 抽卡拆封出彩 / 蓝转粉逆转大爆发震动
  static void gachaSsrBurst() {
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

  /// 答题判分正确（清脆双脉冲上升感）
  static void quizCorrect() {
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

  /// 答题判分错误（明显双振提醒）
  static void quizWrong() {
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
