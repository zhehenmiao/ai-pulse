import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';
import '../utils/ba_haptics.dart';

class AppSettings {
  // 1. 触感与震动反馈
  final HapticIntensity hapticIntensity;
  final bool hapticButtons;
  final bool hapticPaging;
  final bool hapticQuiz;

  // 2. 动效与显示
  final bool reducedMotion;
  final bool lock120Hz;
  final bool animatedSky;
  final FontScalePreset fontScale;

  // 3. 刷题与学习偏好
  final int sprintCount; // 5 | 8 | 12
  final TutorPersona defaultPersona;
  final bool autoNextOnCorrect;

  // 4. 夏莱大厅视觉 & 本地相册立绘插槽
  final bool pureTerminalMode;
  final String senseiName;
  final String? customLobbyImagePath;
  final String? customCampaignImagePath;
  final String? customGachaImagePath;
  final String? customAvatarImagePath;

  const AppSettings({
    this.hapticIntensity = HapticIntensity.medium,
    this.hapticButtons = true,
    this.hapticPaging = true,
    this.hapticQuiz = true,
    this.reducedMotion = false,
    this.lock120Hz = true,
    this.animatedSky = true,
    this.fontScale = FontScalePreset.standard,
    this.sprintCount = 8,
    this.defaultPersona = TutorPersona.tutor,
    this.autoNextOnCorrect = false,
    this.pureTerminalMode = false,
    this.senseiName = 'Sensei',
    this.customLobbyImagePath,
    this.customCampaignImagePath,
    this.customGachaImagePath,
    this.customAvatarImagePath,
  });

  double get readingTextScale => fontScale.factor;

  AppSettings copyWith({
    HapticIntensity? hapticIntensity,
    bool? hapticButtons,
    bool? hapticPaging,
    bool? hapticQuiz,
    bool? reducedMotion,
    bool? lock120Hz,
    bool? animatedSky,
    FontScalePreset? fontScale,
    int? sprintCount,
    TutorPersona? defaultPersona,
    bool? autoNextOnCorrect,
    bool? pureTerminalMode,
    String? senseiName,
    String? customLobbyImagePath,
    bool clearCustomLobby = false,
    String? customCampaignImagePath,
    bool clearCustomCampaign = false,
    String? customGachaImagePath,
    bool clearCustomGacha = false,
    String? customAvatarImagePath,
    bool clearCustomAvatar = false,
  }) =>
      AppSettings(
        hapticIntensity: hapticIntensity ?? this.hapticIntensity,
        hapticButtons: hapticButtons ?? this.hapticButtons,
        hapticPaging: hapticPaging ?? this.hapticPaging,
        hapticQuiz: hapticQuiz ?? this.hapticQuiz,
        reducedMotion: reducedMotion ?? this.reducedMotion,
        lock120Hz: lock120Hz ?? this.lock120Hz,
        animatedSky: animatedSky ?? this.animatedSky,
        fontScale: fontScale ?? this.fontScale,
        sprintCount: sprintCount ?? this.sprintCount,
        defaultPersona: defaultPersona ?? this.defaultPersona,
        autoNextOnCorrect: autoNextOnCorrect ?? this.autoNextOnCorrect,
        pureTerminalMode: pureTerminalMode ?? this.pureTerminalMode,
        senseiName: senseiName ?? this.senseiName,
        customLobbyImagePath: clearCustomLobby
            ? null
            : (customLobbyImagePath ?? this.customLobbyImagePath),
        customCampaignImagePath: clearCustomCampaign
            ? null
            : (customCampaignImagePath ?? this.customCampaignImagePath),
        customGachaImagePath: clearCustomGacha
            ? null
            : (customGachaImagePath ?? this.customGachaImagePath),
        customAvatarImagePath: clearCustomAvatar
            ? null
            : (customAvatarImagePath ?? this.customAvatarImagePath),
      );

  Map<String, dynamic> toJson() => {
        'hapticIntensity': hapticIntensity.key,
        'hapticButtons': hapticButtons,
        'hapticPaging': hapticPaging,
        'hapticQuiz': hapticQuiz,
        'reducedMotion': reducedMotion,
        'lock120Hz': lock120Hz,
        'animatedSky': animatedSky,
        'fontScale': fontScale.key,
        'sprintCount': sprintCount,
        'defaultPersona': defaultPersona.name,
        'autoNextOnCorrect': autoNextOnCorrect,
        'pureTerminalMode': pureTerminalMode,
        'senseiName': senseiName,
        'customLobbyImagePath': customLobbyImagePath,
        'customCampaignImagePath': customCampaignImagePath,
        'customGachaImagePath': customGachaImagePath,
        'customAvatarImagePath': customAvatarImagePath,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawCount = (json['sprintCount'] as num?)?.toInt() ?? 8;
    final safeCount = (rawCount == 5 || rawCount == 8 || rawCount == 12) ? rawCount : 8;
    final rawName = (json['senseiName'] as String?)?.trim();
    return AppSettings(
      hapticIntensity: HapticIntensity.fromKey(json['hapticIntensity'] as String?),
      hapticButtons: json['hapticButtons'] as bool? ?? true,
      hapticPaging: json['hapticPaging'] as bool? ?? true,
      hapticQuiz: json['hapticQuiz'] as bool? ?? true,
      reducedMotion: json['reducedMotion'] as bool? ?? false,
      lock120Hz: json['lock120Hz'] as bool? ?? true,
      animatedSky: json['animatedSky'] as bool? ?? true,
      fontScale: FontScalePreset.fromKey(json['fontScale'] as String?),
      sprintCount: safeCount,
      defaultPersona: json['defaultPersona'] == 'interviewer'
          ? TutorPersona.interviewer
          : TutorPersona.tutor,
      autoNextOnCorrect: json['autoNextOnCorrect'] as bool? ?? false,
      pureTerminalMode: json['pureTerminalMode'] as bool? ?? false,
      senseiName: (rawName == null || rawName.isEmpty) ? 'Sensei' : rawName,
      customLobbyImagePath: json['customLobbyImagePath'] as String?,
      customCampaignImagePath: json['customCampaignImagePath'] as String?,
      customGachaImagePath: json['customGachaImagePath'] as String?,
      customAvatarImagePath: json['customAvatarImagePath'] as String?,
    );
  }
}

class SettingsController extends StateNotifier<AppSettings> {
  static const _storageKey = 'ai_pulse_settings_v1';

  SettingsController() : super(const AppSettings()) {
    _syncRuntime(state);
    _load();
  }

  void _syncRuntime(AppSettings s) {
    BaHaptics.intensity = s.hapticIntensity;
    BaHaptics.enableButtons = s.hapticButtons;
    BaHaptics.enablePaging = s.hapticPaging;
    BaHaptics.enableQuiz = s.hapticQuiz;
    BaHaptics.reducedMotion = s.reducedMotion;
    BaHaptics.applyHighRefreshRate(s.lock120Hz);
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final parsed = AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        state = parsed;
        _syncRuntime(parsed);
      }
    } catch (_) {
      // Keep default settings if storage is unavailable
    }
  }

  Future<void> _commit(AppSettings next) async {
    state = next;
    _syncRuntime(next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Ignore persistence errors
    }
  }

  Future<void> setHapticIntensity(HapticIntensity value) async {
    await _commit(state.copyWith(hapticIntensity: value));
    BaHaptics.previewIntensity(value);
  }

  Future<void> setHapticButtons(bool value) async {
    await _commit(state.copyWith(hapticButtons: value));
    if (value) BaHaptics.selection();
  }

  Future<void> setHapticPaging(bool value) async {
    await _commit(state.copyWith(hapticPaging: value));
    if (value) BaHaptics.paging();
  }

  Future<void> setHapticQuiz(bool value) async {
    await _commit(state.copyWith(hapticQuiz: value));
    if (value) BaHaptics.quizCorrect();
  }

  Future<void> setReducedMotion(bool value) async {
    await _commit(state.copyWith(reducedMotion: value));
    BaHaptics.selection();
  }

  Future<void> setLock120Hz(bool value) async {
    await _commit(state.copyWith(lock120Hz: value));
    BaHaptics.selection();
  }

  Future<void> setAnimatedSky(bool value) async {
    await _commit(state.copyWith(animatedSky: value));
    BaHaptics.selection();
  }

  Future<void> setFontScale(FontScalePreset value) async {
    await _commit(state.copyWith(fontScale: value));
    BaHaptics.selection();
  }

  Future<void> setSprintCount(int value) async {
    await _commit(state.copyWith(sprintCount: value));
    BaHaptics.selection();
  }

  Future<void> setDefaultPersona(TutorPersona value) async {
    await _commit(state.copyWith(defaultPersona: value));
    BaHaptics.selection();
  }

  Future<void> setAutoNextOnCorrect(bool value) async {
    await _commit(state.copyWith(autoNextOnCorrect: value));
    BaHaptics.selection();
  }

  Future<void> setPureTerminalMode(bool value) async {
    await _commit(state.copyWith(pureTerminalMode: value));
    BaHaptics.selection();
  }

  Future<void> setSenseiName(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    await _commit(state.copyWith(senseiName: trimmed));
    BaHaptics.selection();
  }

  Future<void> setCustomImage(String slot, String? path) async {
    final next = switch (slot) {
      'lobby' => path == null
          ? state.copyWith(clearCustomLobby: true)
          : state.copyWith(customLobbyImagePath: path, pureTerminalMode: false),
      'campaign' => path == null
          ? state.copyWith(clearCustomCampaign: true)
          : state.copyWith(customCampaignImagePath: path, pureTerminalMode: false),
      'gacha' => path == null
          ? state.copyWith(clearCustomGacha: true)
          : state.copyWith(customGachaImagePath: path, pureTerminalMode: false),
      'avatar' => path == null
          ? state.copyWith(clearCustomAvatar: true)
          : state.copyWith(customAvatarImagePath: path),
      _ => state,
    };
    await _commit(next);
    BaHaptics.celebrate();
  }

  Future<void> clearAllCustomImages() async {
    await _commit(
      state.copyWith(
        clearCustomLobby: true,
        clearCustomCampaign: true,
        clearCustomGacha: true,
        clearCustomAvatar: true,
      ),
    );
    BaHaptics.button();
  }

  Future<void> resetDefaults() async {
    const defaults = AppSettings();
    await _commit(defaults);
    BaHaptics.button();
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsController, AppSettings>((ref) {
  return SettingsController();
});
