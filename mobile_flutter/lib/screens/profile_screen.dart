import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/direct_llm_client.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/tts_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_motion.dart';
import 'settings_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late ApiMode _modeDraft;
  late TextEditingController _urlCtrl;
  bool _testing = false;
  bool _saving = false;
  ({bool ok, String text})? _status;

  // 前端直连大模型（DeepSeek / OpenAI 兼容）配置草稿
  late bool _llmEnabledDraft;
  late TextEditingController _llmUrlCtrl;
  late TextEditingController _llmKeyCtrl;
  late TextEditingController _llmModelCtrl;
  bool _obscureKey = true;
  bool _testingLlm = false;
  bool _savingLlm = false;
  ({bool ok, String text})? _llmStatus;
  bool _hydratedFromStore = false;

  // TTS 语音合成 API 配置草稿（支持 Breeze Blue / 硅基流动 / OpenAI / 同步云端）
  late bool _ttsEnabledDraft;
  late TextEditingController _ttsUrlCtrl;
  late TextEditingController _ttsKeyCtrl;
  late TextEditingController _ttsModelCtrl;
  late TextEditingController _ttsVoiceCtrl;
  double _ttsSpeedDraft = 1.0;
  bool _ttsAutoMomoDraft = false;
  bool _ttsSysFallbackDraft = true;
  bool _obscureTtsKey = true;
  bool _testingTts = false;
  bool _savingTts = false;
  ({bool ok, String text})? _ttsStatus;
  bool _ttsHydrated = false;

  @override
  void initState() {
    super.initState();
    final app = ref.read(appControllerProvider);
    _modeDraft = app.config.mode;
    _urlCtrl = TextEditingController(text: app.config.baseUrl);
    _llmEnabledDraft = app.directLlm.enabled;
    _llmUrlCtrl = TextEditingController(text: app.directLlm.baseUrl);
    _llmKeyCtrl = TextEditingController(text: app.directLlm.apiKey);
    _llmModelCtrl = TextEditingController(text: app.directLlm.model);

    final ttsCfg = ref.read(ttsProvider).config;
    _ttsEnabledDraft = ttsCfg.enabled;
    _ttsUrlCtrl = TextEditingController(text: ttsCfg.baseUrl);
    _ttsKeyCtrl = TextEditingController(text: ttsCfg.apiKey);
    _ttsModelCtrl = TextEditingController(text: ttsCfg.model);
    _ttsVoiceCtrl = TextEditingController(text: ttsCfg.voice);
    _ttsSpeedDraft = ttsCfg.speed;
    _ttsAutoMomoDraft = ttsCfg.autoPlayMomo;
    _ttsSysFallbackDraft = ttsCfg.systemFallback;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _llmUrlCtrl.dispose();
    _llmKeyCtrl.dispose();
    _llmModelCtrl.dispose();
    _ttsUrlCtrl.dispose();
    _ttsKeyCtrl.dispose();
    _ttsModelCtrl.dispose();
    _ttsVoiceCtrl.dispose();
    super.dispose();
  }

  TtsConfig get _ttsDraft => TtsConfig(
        enabled: _ttsEnabledDraft,
        baseUrl: _ttsUrlCtrl.text.trim(),
        apiKey: _ttsKeyCtrl.text.trim(),
        model: _ttsModelCtrl.text.trim(),
        voice: _ttsVoiceCtrl.text.trim(),
        speed: _ttsSpeedDraft,
        autoPlayMomo: _ttsAutoMomoDraft,
        systemFallback: _ttsSysFallbackDraft,
      );

  Future<void> _testTts() async {
    setState(() {
      _testingTts = true;
      _ttsStatus = null;
    });
    try {
      final msg = await ref.read(ttsProvider.notifier).testCurrentConfig(_ttsDraft);
      if (!mounted) return;
      BaHaptics.celebrate();
      setState(() => _ttsStatus = (ok: true, text: msg));
    } catch (e) {
      if (!mounted) return;
      BaHaptics.quizWrong();
      setState(() {
        _ttsStatus = (
          ok: false,
          text: e.toString().replaceFirst('Exception: ', ''),
        );
      });
    } finally {
      if (mounted) setState(() => _testingTts = false);
    }
  }

  Future<void> _saveTts() async {
    setState(() => _savingTts = true);
    try {
      final next = _ttsDraft;
      await ref.read(ttsProvider.notifier).saveConfig(next);

      String msg = next.hasApiKey
          ? '已保存 TTS 语音配置（${next.model} / ${next.voice}）！'
          : '已保存语音偏好（未填 Key 时将使用手机自带中文系统语音）';
      bool ok = true;
      if (ref.read(appControllerProvider).config.mode == ApiMode.live &&
          next.hasApiKey) {
        final sync = await ref.read(apiRepositoryProvider).syncTtsConfigToServer(
              baseUrl: next.baseUrl,
              apiKey: next.apiKey,
              model: next.model,
              voice: next.voice,
              speed: next.speed,
            );
        ok = sync.ok;
        msg = sync.message;
      }
      if (!mounted) return;
      if (ok) {
        BaHaptics.celebrate();
      } else {
        BaHaptics.selection();
      }
      setState(() => _ttsStatus = (ok: ok, text: msg));
    } finally {
      if (mounted) setState(() => _savingTts = false);
    }
  }

  DirectLlmConfig get _llmDraft => DirectLlmConfig(
        enabled: _llmEnabledDraft,
        baseUrl: _llmUrlCtrl.text.trim(),
        apiKey: _llmKeyCtrl.text.trim(),
        model: _llmModelCtrl.text.trim(),
      );

  Future<void> _testDirectLlm() async {
    setState(() {
      _testingLlm = true;
      _llmStatus = null;
    });
    try {
      final msg = await ref
          .read(apiRepositoryProvider)
          .testDirectLlmConnection(_llmDraft);
      if (!mounted) return;
      BaHaptics.celebrate();
      setState(() => _llmStatus = (ok: true, text: msg));
    } catch (e) {
      if (!mounted) return;
      BaHaptics.quizWrong();
      setState(() {
        _llmStatus = (ok: false, text: e.toString().replaceFirst('Exception: ', ''));
      });
    } finally {
      if (mounted) setState(() => _testingLlm = false);
    }
  }

  Future<void> _saveDirectLlm() async {
    setState(() => _savingLlm = true);
    try {
      final wantEnabled = _llmEnabledDraft && _llmKeyCtrl.text.trim().isNotEmpty;
      final next = DirectLlmConfig(
        enabled: wantEnabled,
        baseUrl: _llmUrlCtrl.text.trim(),
        apiKey: _llmKeyCtrl.text.trim(),
        model: _llmModelCtrl.text.trim(),
      );
      await ref.read(appControllerProvider.notifier).saveDirectLlm(next);

      String statusText;
      bool statusOk = true;
      final appMode = ref.read(appControllerProvider).config.mode;
      if (appMode == ApiMode.live && next.apiKey.isNotEmpty) {
        final sync = await ref
            .read(apiRepositoryProvider)
            .syncLlmConfigToServer(next);
        statusOk = sync.ok;
        statusText = sync.message;
        if (sync.ok) {
          ref.read(appControllerProvider.notifier).refreshAll();
        }
      } else {
        statusText = next.isReady
            ? '已保存！MomoTalk 助教与模拟面试官现已直连 ${next.model}'
            : '已保存配置（当前未启用直连，助教将走后端或本地解析）';
      }

      if (!mounted) return;
      if (statusOk) {
        BaHaptics.celebrate();
      } else {
        BaHaptics.selection();
      }
      setState(() {
        _llmEnabledDraft = next.enabled;
        _llmStatus = (ok: statusOk, text: statusText);
      });
    } finally {
      if (mounted) setState(() => _savingLlm = false);
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _status = null;
    });
    try {
      final res = await ref
          .read(apiRepositoryProvider)
          .testLiveConnection(_urlCtrl.text.trim());
      if (!mounted) return;
      BaHaptics.celebrate();
      setState(() {
        _status = (
          ok: true,
          text:
              '连接成功！v${res.version} · DB: ${res.database} · 助教: ${res.tutorMode}${res.llmModel != null ? ' (${res.llmModel})' : ''}',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _status = (ok: false, text: e.toString().replaceFirst('Exception: ', ''));
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _applyConfig() async {
    setState(() => _saving = true);
    try {
      await ref.read(appControllerProvider.notifier).switchConfig(
            mode: _modeDraft,
            baseUrl: _urlCtrl.text.trim().isEmpty
                ? 'http://localhost:8000'
                : _urlCtrl.text.trim(),
          );
      if (!mounted) return;
      BaHaptics.celebrate();
      setState(() {
        _status = (
          ok: true,
          text: _modeDraft == ApiMode.mock
              ? '已切换至本地 Mock 演练模式（离线完整可用）'
              : '已切换至 Live 真实后端：${_urlCtrl.text.trim()}',
        );
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    if (!_hydratedFromStore && !app.loading) {
      _hydratedFromStore = true;
      _modeDraft = app.config.mode;
      _urlCtrl.text = app.config.baseUrl;
      _llmEnabledDraft = app.directLlm.enabled;
      _llmUrlCtrl.text = app.directLlm.baseUrl;
      _llmKeyCtrl.text = app.directLlm.apiKey;
      _llmModelCtrl.text = app.directLlm.model;
    }
    final summary = app.summary;
    final accuracyPct = ((summary?.overallAccuracy ?? 0) * 100).round();

    final ttsState = ref.watch(ttsProvider);
    if (!_ttsHydrated && ttsState.config.apiKey.isNotEmpty) {
      _ttsHydrated = true;
      _ttsEnabledDraft = ttsState.config.enabled;
      _ttsUrlCtrl.text = ttsState.config.baseUrl;
      _ttsKeyCtrl.text = ttsState.config.apiKey;
      _ttsModelCtrl.text = ttsState.config.model;
      _ttsVoiceCtrl.text = ttsState.config.voice;
      _ttsSpeedDraft = ttsState.config.speed;
      _ttsAutoMomoDraft = ttsState.config.autoPlayMomo;
      _ttsSysFallbackDraft = ttsState.config.systemFallback;
    }

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 42),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  // Identity Header
                  BaCardShell(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: BaColors.brandPrimary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text(
                            '智',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summary?.user.nickname ?? '大厂 Offer 冲刺生',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                app.config.mode == ApiMode.mock
                                    ? '本地演练模式 · Flutter 进度自动缓存'
                                    : 'Live 访客会话 · 已连接 Codex FastAPI',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: BaColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        BaSpringTap(
                          scaleTo: 0.92,
                          onTap: () => Navigator.of(context).push(
                            baPageRoute(const SettingsScreen()),
                          ),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: BaColors.brandSoft,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: BaColors.borderSky),
                            ),
                            child: const Icon(
                              Icons.settings_rounded,
                              size: 20,
                              color: BaColors.brandPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0),

                  const SizedBox(height: 14),

                  // 2x2 Stats
                  LayoutBuilder(
                    builder: (_, c) {
                      final w = (c.maxWidth - 10) / 2;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _StatTile(
                            width: w,
                            icon: Icons.local_fire_department_rounded,
                            iconColor: BaColors.sparkYellowInk,
                            countValue: summary?.user.streakDays ?? 0,
                            label: '连胜天数',
                          ),
                          _StatTile(
                            width: w,
                            icon: Icons.emoji_events_rounded,
                            iconColor: BaColors.brandPrimary,
                            countValue: summary?.user.xp ?? 0,
                            label: '累计 XP',
                          ),
                          _StatTile(
                            width: w,
                            icon: Icons.track_changes_rounded,
                            iconColor: BaColors.correct,
                            countValue: accuracyPct,
                            suffix: '%',
                            label: '面试题正确率',
                          ),
                          _StatTile(
                            width: w,
                            icon: Icons.style_rounded,
                            iconColor: BaColors.brandAccent,
                            textValue:
                                '${summary?.masteredTermsCount ?? 0}/${summary?.totalTermsCount ?? 66}',
                            label: '名词掌握',
                          ),
                        ],
                      );
                    },
                  ).animate().fadeIn(delay: 70.ms, duration: 260.ms),

                  const SizedBox(height: 14),

                  // 8-Track Mastery
                  BaCardShell(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '8 大面试赛道掌握度',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final tm in summary?.trackMastery ?? const <TrackMastery>[])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tm.title,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: BaColors.inkPrimary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${tm.completedLessons}/${tm.totalLessons} 课',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: BaColors.brandPrimary,
                                        fontFeatures: BaColors.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                BaAnimatedProgressBar(
                                  progress: tm.totalLessons > 0 && tm.completedLessons > 0
                                      ? (tm.completedLessons / tm.totalLessons)
                                          .clamp(0.06, 1.0)
                                      : 0,
                                  fillColor: BaColors.brandAccent,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Direct LLM (DeepSeek / OpenAI-compatible BYOK) Card
                  BaCardShell(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.auto_awesome_rounded,
                                size: 19, color: BaColors.momoPinkDepth),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'AI 助教直连 API（DeepSeek）',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                BaHaptics.selection();
                                setState(() => _llmEnabledDraft = !_llmEnabledDraft);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 46,
                                height: 26,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: _llmEnabledDraft
                                      ? BaColors.momoPink
                                      : BaColors.bgCanvas,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _llmEnabledDraft
                                        ? BaColors.momoPink
                                        : BaColors.borderSky,
                                    width: 1.5,
                                  ),
                                ),
                                child: AnimatedAlign(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  alignment: _llmEnabledDraft
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '填入 DeepSeek Key 后，Live 模式下点「保存并同步」会自动同步到你的云服务器并持久化（免登录服务器填 .env），离线模式也可本机直连。',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            _PresetChip(
                              label: 'DeepSeek-V4 Flash',
                              active: _llmModelCtrl.text.trim() == 'deepseek-flash',
                              onTap: () {
                                BaHaptics.selection();
                                setState(() {
                                  _llmUrlCtrl.text = 'https://api.deepseek.com/v1';
                                  _llmModelCtrl.text = 'deepseek-flash';
                                  _llmEnabledDraft = true;
                                });
                              },
                            ),
                            _PresetChip(
                              label: 'DeepSeek-V4 Pro',
                              active: _llmModelCtrl.text.trim() == 'deepseek-v4-pro',
                              onTap: () {
                                BaHaptics.selection();
                                setState(() {
                                  _llmUrlCtrl.text = 'https://api.deepseek.com/v1';
                                  _llmModelCtrl.text = 'deepseek-v4-pro';
                                  _llmEnabledDraft = true;
                                });
                              },
                            ),
                            _PresetChip(
                              label: 'OpenAI 兼容',
                              active: _llmModelCtrl.text.trim() != 'deepseek-flash' &&
                                  _llmModelCtrl.text.trim() != 'deepseek-v4-pro',
                              onTap: () {
                                BaHaptics.selection();
                                setState(() {
                                  if (_llmUrlCtrl.text.trim().isEmpty) {
                                    _llmUrlCtrl.text = 'https://api.openai.com/v1';
                                  }
                                  _llmModelCtrl.text = 'gpt-4.1-mini';
                                  _llmEnabledDraft = true;
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'API Key（DeepSeek 以 sk- 开头）',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          controller: _llmKeyCtrl,
                          obscureText: _obscureKey,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(
                              fontSize: 13.5, color: BaColors.inkPrimary),
                          decoration: _baInputDeco(
                            hint: 'sk-xxxxxxxxxxxxxxxx',
                            suffix: IconButton(
                              onPressed: () =>
                                  setState(() => _obscureKey = !_obscureKey),
                              icon: Icon(
                                _obscureKey
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                                size: 18,
                                color: BaColors.inkTertiary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Base URL',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: BaColors.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  TextField(
                                    controller: _llmUrlCtrl,
                                    style: const TextStyle(
                                        fontSize: 12.5, color: BaColors.inkPrimary),
                                    decoration: _baInputDeco(
                                        hint: 'https://api.deepseek.com/v1'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '模型名',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: BaColors.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  TextField(
                                    controller: _llmModelCtrl,
                                    onChanged: (_) => setState(() {}),
                                    style: const TextStyle(
                                        fontSize: 12.5, color: BaColors.inkPrimary),
                                    decoration:
                                        _baInputDeco(hint: 'deepseek-flash'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: BaTactileButton(
                                label: '测试 Key',
                                variant: BaButtonVariant.secondary,
                                compact: true,
                                loading: _testingLlm,
                                icon: Icons.bolt_rounded,
                                onPressed: _testDirectLlm,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: BaTactileButton(
                                label: app.config.mode == ApiMode.live
                                    ? '保存并同步到云端'
                                    : '保存并生效',
                                variant: BaButtonVariant.momo,
                                compact: true,
                                loading: _savingLlm,
                                icon: Icons.check_circle_rounded,
                                onPressed: _saveDirectLlm,
                              ),
                            ),
                          ],
                        ),
                        if (_llmStatus != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: _llmStatus!.ok
                                  ? BaColors.correctSoft
                                  : BaColors.wrongSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _llmStatus!.ok
                                    ? BaColors.correctBorder
                                    : BaColors.wrongBorder,
                              ),
                            ),
                            child: Text(
                              _llmStatus!.text,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _llmStatus!.ok
                                    ? BaColors.correct
                                    : BaColors.wrong,
                              ),
                            ),
                          ),
                        ] else if (app.directLlm.isReady) ...[
                          const SizedBox(height: 10),
                          Text(
                            '当前已启用前端直连：${app.directLlm.model}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: BaColors.correct,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // TTS Voice API Panel (Breeze Blue / CosyVoice2 / OpenAI Compatible + Cloud Sync)
                  BaCardShell(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.record_voice_over_rounded,
                                size: 19, color: BaColors.brandPrimary),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'TTS 语音朗读 API（Breeze Blue 等）',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                BaHaptics.selection();
                                setState(() =>
                                    _ttsEnabledDraft = !_ttsEnabledDraft);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 44,
                                height: 24,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: _ttsEnabledDraft
                                      ? BaColors.brandPrimary
                                      : BaColors.borderSubtle,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: AnimatedAlign(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  alignment: _ttsEnabledDraft
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    width: 18,
                                    height: 18,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '自动识别协议：BreezeBlue 走官方 `POST /text-to-speech/{voice}` + `xi-api-key`；硅基流动 / OpenAI TTS 走标准 `/audio/speech`。Live 模式下自动同步到云端，未填 Key 可免费用手机系统语音。',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 11),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            _PresetChip(
                              label: 'Breeze Blue',
                              active: _ttsUrlCtrl.text
                                  .trim()
                                  .contains('breeze.blue'),
                              onTap: () {
                                BaHaptics.selection();
                                setState(() {
                                  _ttsUrlCtrl.text =
                                      'https://api.breeze.blue/v1';
                                  _ttsModelCtrl.text = 'breeze-tts-2';
                                  _ttsVoiceCtrl.text = 'alloy';
                                  _ttsEnabledDraft = true;
                                });
                              },
                            ),
                            _PresetChip(
                              label: '硅基流动 CosyVoice2',
                              active: _ttsUrlCtrl.text
                                  .trim()
                                  .contains('siliconflow'),
                              onTap: () {
                                BaHaptics.selection();
                                setState(() {
                                  _ttsUrlCtrl.text =
                                      'https://api.siliconflow.cn/v1';
                                  _ttsModelCtrl.text =
                                      'FunAudioLLM/CosyVoice2-0.5B';
                                  _ttsVoiceCtrl.text =
                                      'FunAudioLLM/CosyVoice2-0.5B:anna';
                                  _ttsEnabledDraft = true;
                                });
                              },
                            ),
                            _PresetChip(
                              label: 'OpenAI TTS',
                              active: _ttsUrlCtrl.text
                                  .trim()
                                  .contains('api.openai.com'),
                              onTap: () {
                                BaHaptics.selection();
                                setState(() {
                                  _ttsUrlCtrl.text =
                                      'https://api.openai.com/v1';
                                  _ttsModelCtrl.text = 'gpt-4o-mini-tts';
                                  _ttsVoiceCtrl.text = 'nova';
                                  _ttsEnabledDraft = true;
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        const Text(
                          'TTS API Key（Breeze Blue 以 brz_ 开头，可留空走免费系统语音）',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          controller: _ttsKeyCtrl,
                          obscureText: _obscureTtsKey,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(
                              fontSize: 13.5, color: BaColors.inkPrimary),
                          decoration: _baInputDeco(
                            hint: 'brz_xxxx 或 sk-xxxx',
                            suffix: IconButton(
                              onPressed: () => setState(
                                  () => _obscureTtsKey = !_obscureTtsKey),
                              icon: Icon(
                                _obscureTtsKey
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_rounded,
                                size: 18,
                                color: BaColors.inkTertiary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        TextField(
                          controller: _ttsUrlCtrl,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(
                              fontSize: 12.5, color: BaColors.inkPrimary),
                          decoration: _baInputDeco(
                              hint: 'Base URL：https://api.breeze.blue/v1'),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _ttsModelCtrl,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(
                                    fontSize: 12.5, color: BaColors.inkPrimary),
                                decoration:
                                    _baInputDeco(hint: '模型：breeze-tts-2'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _ttsVoiceCtrl,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(
                                    fontSize: 12.5, color: BaColors.inkPrimary),
                                decoration: _baInputDeco(
                                    hint: '音色 ID（如 voc_xxxx / alloy）'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        Row(
                          children: [
                            const Text(
                              '语速',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: BaColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            for (final spd in const [0.9, 1.0, 1.25, 1.5]) ...[
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: _PresetChip(
                                  label: '${spd}x',
                                  active: (_ttsSpeedDraft - spd).abs() < 0.02,
                                  onTap: () {
                                    BaHaptics.selection();
                                    setState(() => _ttsSpeedDraft = spd);
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  BaHaptics.selection();
                                  setState(() =>
                                      _ttsAutoMomoDraft = !_ttsAutoMomoDraft);
                                },
                                child: Row(
                                  children: [
                                    Icon(
                                      _ttsAutoMomoDraft
                                          ? Icons.check_box_rounded
                                          : Icons.check_box_outline_blank_rounded,
                                      size: 19,
                                      color: _ttsAutoMomoDraft
                                          ? BaColors.momoPinkDepth
                                          : BaColors.inkTertiary,
                                    ),
                                    const SizedBox(width: 6),
                                    const Flexible(
                                      child: Text(
                                        'MomoTalk 回复自动朗读',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: BaColors.inkPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  BaHaptics.selection();
                                  setState(() => _ttsSysFallbackDraft =
                                      !_ttsSysFallbackDraft);
                                },
                                child: Row(
                                  children: [
                                    Icon(
                                      _ttsSysFallbackDraft
                                          ? Icons.check_box_rounded
                                          : Icons.check_box_outline_blank_rounded,
                                      size: 19,
                                      color: _ttsSysFallbackDraft
                                          ? BaColors.brandPrimary
                                          : BaColors.inkTertiary,
                                    ),
                                    const SizedBox(width: 6),
                                    const Flexible(
                                      child: Text(
                                        '免费系统语音兜底',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: BaColors.inkPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: BaTactileButton(
                                label: '试听语音',
                                variant: BaButtonVariant.secondary,
                                compact: true,
                                loading: _testingTts,
                                icon: Icons.volume_up_rounded,
                                onPressed: _testTts,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: BaTactileButton(
                                label: app.config.mode == ApiMode.live
                                    ? '保存并同步'
                                    : '保存语音配置',
                                variant: BaButtonVariant.primary,
                                compact: true,
                                loading: _savingTts,
                                icon: Icons.check_circle_rounded,
                                onPressed: _saveTts,
                              ),
                            ),
                          ],
                        ),
                        if (_ttsStatus != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: _ttsStatus!.ok
                                  ? BaColors.correctSoft
                                  : BaColors.wrongSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _ttsStatus!.ok
                                    ? BaColors.correctBorder
                                    : BaColors.wrongBorder,
                              ),
                            ),
                            child: Text(
                              _ttsStatus!.text,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _ttsStatus!.ok
                                    ? BaColors.correct
                                    : BaColors.wrong,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Codex FastAPI Integration Panel
                  BaCardShell(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.dns_rounded,
                                size: 19, color: BaColors.brandAccent),
                            SizedBox(width: 8),
                            Text(
                              '前后端联调面板（Codex FastAPI）',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Flutter 端 100% 遵循 v2.0 契约，可直接无缝对接 Codex 已写好的 backend/ 服务。',
                          style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: BaColors.inkSecondary),
                        ),
                        const SizedBox(height: 14),

                        // Segmented Switch (crisp sliding white thumb, zero gray fade)
                        _BaSegmentedSwitch(
                          leftLabel: 'Mock 本地演练',
                          rightLabel: 'Live 真实后端',
                          isRight: _modeDraft == ApiMode.live,
                          onChanged: (isRight) => setState(
                            () => _modeDraft = isRight ? ApiMode.live : ApiMode.mock,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          '后端服务地址（真机请填局域网 IP 或公网域名）',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _urlCtrl,
                          style: const TextStyle(
                              fontSize: 14, color: BaColors.inkPrimary),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: BaColors.bgSubtle,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 11),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: BaColors.borderSky, width: 1.5),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: BaColors.brandPrimary, width: 1.8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: BaTactileButton(
                                label: '测试连接',
                                variant: BaButtonVariant.secondary,
                                compact: true,
                                loading: _testing,
                                icon: Icons.wifi_rounded,
                                onPressed: _testConnection,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: BaTactileButton(
                                label: '保存并切换',
                                variant: BaButtonVariant.primary,
                                compact: true,
                                loading: _saving,
                                icon: Icons.check_circle_rounded,
                                onPressed: _applyConfig,
                              ),
                            ),
                          ],
                        ),
                        if (_status != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: _status!.ok
                                  ? BaColors.correctSoft
                                  : BaColors.wrongSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _status!.ok
                                    ? BaColors.correctBorder
                                    : BaColors.wrongBorder,
                              ),
                            ),
                            child: Text(
                              _status!.text,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _status!.ok
                                    ? BaColors.correct
                                    : BaColors.wrong,
                              ),
                            ),
                          ),
                        ] else if (app.health != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            '当前状态：${app.config.mode.name.toUpperCase()} · v${app.health!.version} · 助教：${app.health!.tutorMode}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: BaColors.inkTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (app.config.mode == ApiMode.mock) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: BaTactileButton(
                        label: '重置本地 Mock 学习进度',
                        variant: BaButtonVariant.secondary,
                        compact: true,
                        icon: Icons.refresh_rounded,
                        onPressed: () {
                          ref.read(appControllerProvider.notifier).resetLocalMock();
                          setState(() {
                            _status = (ok: true, text: '本地 Mock 进度与词典已重置');
                          });
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  InputDecoration _baInputDeco({required String hint, Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: BaColors.inkTertiary, fontSize: 12.5),
      suffixIcon: suffix,
      filled: true,
      fillColor: BaColors.bgSubtle,
      contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: BaColors.borderSky, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: BaColors.brandPrimary, width: 1.8),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaSpringTap(
      haptic: false,
      scaleTo: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
        decoration: BoxDecoration(
          color: active ? BaColors.momoPinkSoft : BaColors.bgSubtle,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? BaColors.momoPinkBorder : BaColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: active ? BaColors.momoPinkDepth : BaColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final double width;
  final IconData icon;
  final Color iconColor;
  final int? countValue;
  final String suffix;
  final String? textValue;
  final String label;

  const _StatTile({
    required this.width,
    required this.icon,
    required this.iconColor,
    this.countValue,
    this.suffix = '',
    this.textValue,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    const valueStyle = TextStyle(
      fontSize: 19,
      fontWeight: FontWeight.w900,
      color: BaColors.inkPrimary,
      fontFeatures: BaColors.tabular,
    );
    return SizedBox(
      width: width,
      child: BaCardShell(
        radius: 20,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(height: 4),
            if (countValue != null)
              BaCountUpText(
                value: countValue!,
                suffix: suffix,
                style: valueStyle,
              )
            else
              Text(textValue ?? '', style: valueStyle),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: BaColors.inkTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BaSegmentedSwitch extends StatelessWidget {
  final String leftLabel;
  final String rightLabel;
  final bool isRight;
  final ValueChanged<bool> onChanged;

  const _BaSegmentedSwitch({
    required this.leftLabel,
    required this.rightLabel,
    required this.isRight,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BaColors.borderSky),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: isRight ? Alignment.centerRight : Alignment.centerLeft,
            duration: const Duration(milliseconds: 190),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: BaColors.bgSurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BaColors.borderSky, width: 1),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14128AFA),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              _SegmentHit(
                label: leftLabel,
                active: !isRight,
                onTap: () {
                  if (isRight) {
                    BaHaptics.selection();
                    onChanged(false);
                  }
                },
              ),
              _SegmentHit(
                label: rightLabel,
                active: isRight,
                onTap: () {
                  if (!isRight) {
                    BaHaptics.selection();
                    onChanged(true);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentHit extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentHit({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: active ? BaColors.brandPrimary : BaColors.inkSecondary,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}
