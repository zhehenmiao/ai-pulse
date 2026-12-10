import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';
import '../services/live_activity_service.dart';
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
  final bool showIntroAnimation;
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

  // 5. BA 按键音效（合成电子玻璃音 + 本地自定义音频覆盖）
  final bool sfxEnabled;
  final double sfxVolume;
  final Map<String, String> customSfxPaths;

  // 6. 全机型实况胶囊 & 离线每日学习提醒
  final bool fluidCloudAutoRaid;
  final bool fluidCloudStudyPinned;
  final LiveCardStyle liveCardStyle;
  final bool hyperOsFocusEnabled;
  final bool eveningReminderEnabled;
  final int eveningReminderHour;
  final int eveningReminderMinute;
  final bool noonReminderEnabled;
  final int noonReminderHour;
  final int noonReminderMinute;

  const AppSettings({
    this.hapticIntensity = HapticIntensity.medium,
    this.hapticButtons = true,
    this.hapticPaging = true,
    this.hapticQuiz = true,
    this.reducedMotion = false,
    this.lock120Hz = true,
    this.animatedSky = true,
    this.showIntroAnimation = true,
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
    this.sfxEnabled = true,
    this.sfxVolume = 0.75,
    this.customSfxPaths = const {},
    this.fluidCloudAutoRaid = true,
    this.fluidCloudStudyPinned = false,
    this.liveCardStyle = LiveCardStyle.auto,
    this.hyperOsFocusEnabled = true,
    this.eveningReminderEnabled = false,
    this.eveningReminderHour = 20,
    this.eveningReminderMinute = 30,
    this.noonReminderEnabled = false,
    this.noonReminderHour = 12,
    this.noonReminderMinute = 30,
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
    bool? showIntroAnimation,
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
    bool? sfxEnabled,
    double? sfxVolume,
    Map<String, String>? customSfxPaths,
    bool? fluidCloudAutoRaid,
    bool? fluidCloudStudyPinned,
    LiveCardStyle? liveCardStyle,
    bool? hyperOsFocusEnabled,
    bool? eveningReminderEnabled,
    int? eveningReminderHour,
    int? eveningReminderMinute,
    bool? noonReminderEnabled,
    int? noonReminderHour,
    int? noonReminderMinute,
  }) =>
      AppSettings(
        hapticIntensity: hapticIntensity ?? this.hapticIntensity,
        hapticButtons: hapticButtons ?? this.hapticButtons,
        hapticPaging: hapticPaging ?? this.hapticPaging,
        hapticQuiz: hapticQuiz ?? this.hapticQuiz,
        reducedMotion: reducedMotion ?? this.reducedMotion,
        lock120Hz: lock120Hz ?? this.lock120Hz,
        animatedSky: animatedSky ?? this.animatedSky,
        showIntroAnimation: showIntroAnimation ?? this.showIntroAnimation,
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
        sfxEnabled: sfxEnabled ?? this.sfxEnabled,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        customSfxPaths: customSfxPaths ?? this.customSfxPaths,
        fluidCloudAutoRaid: fluidCloudAutoRaid ?? this.fluidCloudAutoRaid,
        fluidCloudStudyPinned:
            fluidCloudStudyPinned ?? this.fluidCloudStudyPinned,
        liveCardStyle: liveCardStyle ?? this.liveCardStyle,
        hyperOsFocusEnabled: hyperOsFocusEnabled ?? this.hyperOsFocusEnabled,
        eveningReminderEnabled:
            eveningReminderEnabled ?? this.eveningReminderEnabled,
        eveningReminderHour: eveningReminderHour ?? this.eveningReminderHour,
        eveningReminderMinute:
            eveningReminderMinute ?? this.eveningReminderMinute,
        noonReminderEnabled: noonReminderEnabled ?? this.noonReminderEnabled,
        noonReminderHour: noonReminderHour ?? this.noonReminderHour,
        noonReminderMinute: noonReminderMinute ?? this.noonReminderMinute,
      );

  Map<String, dynamic> toJson() => {
        'hapticIntensity': hapticIntensity.key,
        'hapticButtons': hapticButtons,
        'hapticPaging': hapticPaging,
        'hapticQuiz': hapticQuiz,
        'reducedMotion': reducedMotion,
        'lock120Hz': lock120Hz,
        'animatedSky': animatedSky,
        'showIntroAnimation': showIntroAnimation,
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
        'sfxEnabled': sfxEnabled,
        'sfxVolume': sfxVolume,
        'customSfxPaths': customSfxPaths,
        'fluidCloudAutoRaid': fluidCloudAutoRaid,
        'fluidCloudStudyPinned': fluidCloudStudyPinned,
        'liveCardStyle': liveCardStyle.key,
        'hyperOsFocusEnabled': hyperOsFocusEnabled,
        'eveningReminderEnabled': eveningReminderEnabled,
        'eveningReminderHour': eveningReminderHour,
        'eveningReminderMinute': eveningReminderMinute,
        'noonReminderEnabled': noonReminderEnabled,
        'noonReminderHour': noonReminderHour,
        'noonReminderMinute': noonReminderMinute,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawCount = (json['sprintCount'] as num?)?.toInt() ?? 8;
    final safeCount = (rawCount == 5 || rawCount == 8 || rawCount == 12) ? rawCount : 8;
    final rawName = (json['senseiName'] as String?)?.trim();
    final sfxMap = <String, String>{};
    if (json['customSfxPaths'] is Map) {
      (json['customSfxPaths'] as Map).forEach((k, v) {
        if (v is String && v.isNotEmpty) sfxMap[k.toString()] = v;
      });
    }
    return AppSettings(
      hapticIntensity: HapticIntensity.fromKey(json['hapticIntensity'] as String?),
      hapticButtons: json['hapticButtons'] as bool? ?? true,
      hapticPaging: json['hapticPaging'] as bool? ?? true,
      hapticQuiz: json['hapticQuiz'] as bool? ?? true,
      reducedMotion: json['reducedMotion'] as bool? ?? false,
      lock120Hz: json['lock120Hz'] as bool? ?? true,
      animatedSky: json['animatedSky'] as bool? ?? true,
      showIntroAnimation: json['showIntroAnimation'] as bool? ?? true,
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
      sfxEnabled: json['sfxEnabled'] as bool? ?? true,
      sfxVolume: ((json['sfxVolume'] as num?)?.toDouble() ?? 0.75).clamp(0.0, 1.0),
      customSfxPaths: sfxMap,
      fluidCloudAutoRaid: json['fluidCloudAutoRaid'] as bool? ?? true,
      fluidCloudStudyPinned: json['fluidCloudStudyPinned'] as bool? ?? false,
      liveCardStyle: LiveCardStyle.fromKey(json['liveCardStyle'] as String?),
      hyperOsFocusEnabled: json['hyperOsFocusEnabled'] as bool? ?? true,
      eveningReminderEnabled: json['eveningReminderEnabled'] as bool? ?? false,
      eveningReminderHour: (json['eveningReminderHour'] as num?)?.toInt() ?? 20,
      eveningReminderMinute: (json['eveningReminderMinute'] as num?)?.toInt() ?? 30,
      noonReminderEnabled: json['noonReminderEnabled'] as bool? ?? false,
      noonReminderHour: (json['noonReminderHour'] as num?)?.toInt() ?? 12,
      noonReminderMinute: (json['noonReminderMinute'] as num?)?.toInt() ?? 30,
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
    BaHaptics.applySfxConfig(enabled: s.sfxEnabled, volume: s.sfxVolume);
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

  Future<void> setShowIntroAnimation(bool value) async {
    await _commit(state.copyWith(showIntroAnimation: value));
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

  Future<void> setSfxEnabled(bool value) async {
    await _commit(state.copyWith(sfxEnabled: value));
    if (value) BaHaptics.playSfx('click', force: true);
  }

  Future<void> setSfxVolume(double value) async {
    await _commit(state.copyWith(sfxVolume: value.clamp(0.0, 1.0)));
  }

  Future<void> setCustomSfx(String slot, String? path) async {
    final nextMap = Map<String, String>.from(state.customSfxPaths);
    if (path == null) {
      nextMap.remove(slot);
      await BaHaptics.clearCustomSfx(slot);
    } else {
      nextMap[slot] = path;
    }
    await _commit(state.copyWith(customSfxPaths: nextMap));
    BaHaptics.playSfx(slot, force: true);
  }

  Future<void> applyCustomSfxMap(Map<String, String> nextMap) async {
    await _commit(state.copyWith(customSfxPaths: Map<String, String>.from(nextMap)));
    BaHaptics.playSfx('celebrate', force: true);
  }

  Future<void> clearAllCustomSfx() async {
    await BaHaptics.clearCustomSfx();
    await _commit(state.copyWith(customSfxPaths: const {}));
    BaHaptics.playSfx('click', force: true);
  }

  Future<void> setFluidCloudAutoRaid(bool value) async {
    await _commit(state.copyWith(fluidCloudAutoRaid: value));
    BaHaptics.selection();
  }

  Future<void> setFluidCloudStudyPinned(bool value) async {
    await _commit(state.copyWith(fluidCloudStudyPinned: value));
    if (!value) {
      await BaHaptics.stopFluidCloud();
    }
    BaHaptics.selection();
  }

  Future<void> setLiveCardStyle(LiveCardStyle style) async {
    await _commit(state.copyWith(liveCardStyle: style));
    BaHaptics.selection();
  }

  Future<void> setHyperOsFocusEnabled(bool value) async {
    await _commit(state.copyWith(hyperOsFocusEnabled: value));
    BaHaptics.selection();
  }

  Future<void> setEveningReminder({
    bool? enabled,
    int? hour,
    int? minute,
  }) async {
    final nextEn = enabled ?? state.eveningReminderEnabled;
    final nextH = hour ?? state.eveningReminderHour;
    final nextM = minute ?? state.eveningReminderMinute;
    await _commit(
      state.copyWith(
        eveningReminderEnabled: nextEn,
        eveningReminderHour: nextH,
        eveningReminderMinute: nextM,
      ),
    );
    if (nextEn) {
      await BaHaptics.requestNotifPermission();
      await BaHaptics.scheduleDailyReminder(
        slot: 'evening',
        hour: nextH,
        minute: nextM,
        title: 'SCHALE // ${state.senseiName}，今日夏莱执勤等你报到',
        body: '免费单抽与主线词条关卡尚未清空，3 分钟刷一关保住连胜并领全勤 +150 青辉石！',
      );
    } else {
      await BaHaptics.cancelDailyReminder('evening');
    }
  }

  Future<void> setNoonReminder({
    bool? enabled,
    int? hour,
    int? minute,
  }) async {
    final nextEn = enabled ?? state.noonReminderEnabled;
    final nextH = hour ?? state.noonReminderHour;
    final nextM = minute ?? state.noonReminderMinute;
    await _commit(
      state.copyWith(
        noonReminderEnabled: nextEn,
        noonReminderHour: nextH,
        noonReminderMinute: nextM,
      ),
    );
    if (nextEn) {
      await BaHaptics.requestNotifPermission();
      await BaHaptics.scheduleDailyReminder(
        slot: 'noon',
        hour: nextH,
        minute: nextM,
        title: 'MomoTalk // 午休 3 分钟 AI 词条闪记',
        body: '老师，午饭后顺手刷 1 关词条拿 ★★★ 三星，轻松积攒经验升级哦~',
      );
    } else {
      await BaHaptics.cancelDailyReminder('noon');
    }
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
