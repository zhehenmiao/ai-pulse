import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';
import 'direct_llm_client.dart';
import 'live_client.dart';
import 'mock_adapter.dart';

Map<String, dynamic>? _decodeSnapshotJson(String raw) {
  try {
    return jsonDecode(raw) as Map<String, dynamic>;
  } catch (_) {
    return null;
  }
}

class BootstrapSnapshot {
  final HealthResponse? health;
  final UserSummary? summary;
  final List<TrackItem> tracks;
  final List<MistakeItem> mistakes;
  final List<GlossaryTerm> glossary;

  const BootstrapSnapshot({
    this.health,
    this.summary,
    this.tracks = const [],
    this.mistakes = const [],
    this.glossary = const [],
  });
}

class ApiRuntimeConfig {
  final ApiMode mode;
  final String baseUrl;

  const ApiRuntimeConfig({required this.mode, required this.baseUrl});
}

class ApiRepository {
  static const _modeKey = 'aipulse_flutter_api_mode_v2';
  static const _urlKey = 'aipulse_flutter_api_url_v2';
  static const _deviceKey = 'aipulse_flutter_device_id_v2';
  static const _tokenKey = 'aipulse_flutter_token_v2';
  static const _llmEnabledKey = 'aipulse_flutter_direct_llm_enabled_v1';
  static const _llmUrlKey = 'aipulse_flutter_direct_llm_url_v1';
  static const _llmKeyKey = 'aipulse_flutter_direct_llm_key_v1';
  static const _llmModelKey = 'aipulse_flutter_direct_llm_model_v1';
  static const _liveSnapshotKey = 'aipulse_flutter_live_snapshot_v1';

  Map<String, dynamic>? _lastLiveRawSnapshot;

  ApiMode _mode = ApiMode.live;
  final LiveApiClient _live = LiveApiClient(baseUrl: 'http://localhost:8000');
  final MockApiAdapter _mock = MockApiAdapter();
  final DirectLlmClient _directLlm = DirectLlmClient();
  DirectLlmConfig _directLlmConfig = const DirectLlmConfig();
  String _deviceId = 'flutter-web-dev';
  bool _initialized = false;

  // In-memory read caches to eliminate Live-mode network latency during lessons & quizzes
  final Map<String, LessonDetail> _lessonCache = {};
  final Map<String, QuizListResponse> _lessonQuizCache = {};
  final Map<String, Future<QuizListResponse>> _inflightLessonQuizzes = {};
  QuizListResponse? _prefetchedDefaultSprint;
  int? _prefetchedDefaultSprintCount;
  Future<void>? _inflightSprintPrefetch;

  void _clearRuntimeCaches() {
    _lessonCache.clear();
    _lessonQuizCache.clear();
    _inflightLessonQuizzes.clear();
    _prefetchedDefaultSprint = null;
    _prefetchedDefaultSprintCount = null;
    _serverTotalQuestions = null;
  }

  ApiRuntimeConfig get config => ApiRuntimeConfig(mode: _mode, baseUrl: _live.baseUrl);
  DirectLlmConfig get directLlmConfig => _directLlmConfig;

  Future<ApiRuntimeConfig> init() async {
    if (_initialized) return config;
    final prefs = await SharedPreferences.getInstance();
    final savedMode = prefs.getString(_modeKey);
    if (savedMode == 'mock') {
      _mode = ApiMode.mock;
    } else if (savedMode == 'live') {
      _mode = ApiMode.live;
    } else {
      // Default to mock first until live tested, or auto-detect live seamlessly
      _mode = ApiMode.mock;
    }
    final savedUrl = prefs.getString(_urlKey);
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _live.setBaseUrl(savedUrl);
    }
    final savedToken = prefs.getString(_tokenKey);
    if (savedToken != null && savedToken.isNotEmpty) {
      _live.setToken(savedToken);
    }
    var devId = prefs.getString(_deviceKey);
    if (devId == null || devId.isEmpty) {
      devId = 'fl-${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(9999)}';
      await prefs.setString(_deviceKey, devId);
    }
    _deviceId = devId;
    _live.onUnauthorized = () async {
      final auth = await _live.guestAuth(_deviceId);
      _live.setToken(auth.accessToken);
      final p = await SharedPreferences.getInstance();
      await p.setString(_tokenKey, auth.accessToken);
      return auth.accessToken;
    };
    final savedLlmUrl =
        prefs.getString(_llmUrlKey) ?? 'https://api.deepseek.com/v1';
    var savedLlmModel = prefs.getString(_llmModelKey) ?? 'deepseek-flash';
    // Auto-migrate retired 2025 DeepSeek model aliases to current V4 lineup on official endpoint
    if (savedLlmUrl.contains('api.deepseek.com')) {
      if (savedLlmModel == 'deepseek-chat') {
        savedLlmModel = 'deepseek-flash';
      } else if (savedLlmModel == 'deepseek-reasoner') {
        savedLlmModel = 'deepseek-v4-pro';
      }
    }
    _directLlmConfig = DirectLlmConfig(
      enabled: prefs.getBool(_llmEnabledKey) ?? false,
      baseUrl: savedLlmUrl,
      apiKey: prefs.getString(_llmKeyKey) ?? '',
      model: savedLlmModel,
    );
    _initialized = true;
    // Pre-warm bundled seed index in background for 0ms local answer grading & instant lesson cards
    unawaited(_mock.warmSeed());
    return config;
  }

  Future<DirectLlmConfig> updateDirectLlmConfig(DirectLlmConfig next) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final cleaned = DirectLlmConfig(
      enabled: next.enabled,
      baseUrl: next.baseUrl.trim().isEmpty
          ? 'https://api.deepseek.com/v1'
          : next.baseUrl.trim(),
      apiKey: next.apiKey.trim(),
      model: next.model.trim().isEmpty ? 'deepseek-flash' : next.model.trim(),
    );
    _directLlmConfig = cleaned;
    await prefs.setBool(_llmEnabledKey, cleaned.enabled);
    await prefs.setString(_llmUrlKey, cleaned.baseUrl);
    await prefs.setString(_llmKeyKey, cleaned.apiKey);
    await prefs.setString(_llmModelKey, cleaned.model);
    return _directLlmConfig;
  }

  Future<String> testDirectLlmConnection(DirectLlmConfig cfg) {
    return _directLlm.testConnection(cfg);
  }

  /// 将手机端填写的 DeepSeek API Key / Base URL / 模型名同步到云服务器 SQLite（重启持久保留）
  Future<({bool ok, String message})> syncLlmConfigToServer(
      DirectLlmConfig cfg) async {
    await init();
    if (_mode != ApiMode.live) {
      return (ok: false, message: '当前为离线 Mock 模式，仅保存在本机');
    }
    try {
      await ensureSession();
      final res = await _live.syncLlmConfig(
        baseUrl: cfg.baseUrl,
        apiKey: cfg.apiKey,
        model: cfg.model,
      );
      final masked = res['masked_key']?.toString() ?? '';
      final model = res['model']?.toString() ?? cfg.model;
      return (
        ok: true,
        message: '已同步到云服务器（$model${masked.isNotEmpty ? ' · $masked' : ''}），服务端重启也自动保留！',
      );
    } catch (e) {
      final err = e.toString().replaceFirst('Exception: ', '');
      return (ok: false, message: '本机已生效；云端同步未成功（$err），如服务器刚部署请先 git pull 更新后端');
    }
  }

  Future<({bool ok, String message})> syncTtsConfigToServer({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String voice,
    required double speed,
  }) async {
    await init();
    if (_mode != ApiMode.live) {
      return (ok: false, message: '当前为离线 Mock 模式，TTS 配置仅保存在本机');
    }
    try {
      await ensureSession();
      final res = await _live.syncTtsConfig(
        baseUrl: baseUrl,
        apiKey: apiKey,
        model: model,
        voice: voice,
        speed: speed,
      );
      final masked = res['masked_key']?.toString() ?? '';
      return (
        ok: true,
        message: '已同步 TTS 语音配置到云服务器（$model / $voice${masked.isNotEmpty ? ' · $masked' : ''}）！',
      );
    } catch (e) {
      final err = e.toString().replaceFirst('Exception: ', '');
      return (ok: false, message: '本机 TTS 已生效；云端同步待服务器 git pull 更新（$err）');
    }
  }

  Future<Uint8List> speakTtsViaServer({
    required String text,
    String? voice,
    double? speed,
  }) async {
    await init();
    await ensureSession();
    return _live.speakTts(text: text, voice: voice, speed: speed);
  }

  Future<ApiRuntimeConfig> updateConfig({ApiMode? mode, String? baseUrl}) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    if (mode != null) {
      _mode = mode;
      await prefs.setString(_modeKey, mode == ApiMode.live ? 'live' : 'mock');
    }
    if (baseUrl != null && baseUrl.trim().isNotEmpty) {
      _live.setBaseUrl(baseUrl.trim());
      await prefs.setString(_urlKey, _live.baseUrl);
    }
    _clearRuntimeCaches();
    return config;
  }

  Future<HealthResponse> testLiveConnection(String url) {
    final probe = LiveApiClient(baseUrl: url.trim());
    return probe.health();
  }

  Future<void> ensureSession({bool force = false}) async {
    await init();
    if (_mode == ApiMode.mock) return;
    // Reuse persisted bearer token so cold start skips a full serial HTTP round-trip!
    // If the token is ever expired/invalid on server reset, LiveApiClient auto-recovers on 401.
    if (!force && _live.hasToken) return;
    final auth = await _live.guestAuth(_deviceId);
    _live.setToken(auth.accessToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, auth.accessToken);
  }

  BootstrapSnapshot _parseRawSnapshot(Map<String, dynamic> raw) {
    return BootstrapSnapshot(
      health: raw['health'] is Map<String, dynamic>
          ? HealthResponse.fromJson(raw['health'] as Map<String, dynamic>)
          : null,
      summary: raw['summary'] is Map<String, dynamic>
          ? UserSummary.fromJson(raw['summary'] as Map<String, dynamic>)
          : null,
      tracks: raw['tracks'] is Map<String, dynamic>
          ? ((raw['tracks'] as Map<String, dynamic>)['tracks'] as List<dynamic>)
              .map((e) => TrackItem.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
      mistakes: raw['mistakes'] is Map<String, dynamic>
          ? ((raw['mistakes'] as Map<String, dynamic>)['mistakes'] as List<dynamic>)
              .map((e) => MistakeItem.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
      glossary: raw['glossary'] is Map<String, dynamic>
          ? ((raw['glossary'] as Map<String, dynamic>)['terms'] as List<dynamic>)
              .map((e) => GlossaryTerm.fromJson(e as Map<String, dynamic>))
              .toList()
          : const [],
    );
  }

  /// Loads cached Live snapshot from disk (or bundled seed fallback) in ~15ms for
  /// spinner-free cold launch, before background Live revalidation completes.
  Future<BootstrapSnapshot?> loadCachedSnapshot() async {
    await init();
    if (_mode == ApiMode.mock) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawStr = prefs.getString(_liveSnapshotKey);
      if (rawStr != null && rawStr.isNotEmpty) {
        final decoded = await compute(_decodeSnapshotJson, rawStr);
        if (decoded != null && decoded['baseUrl'] == _live.baseUrl) {
          _lastLiveRawSnapshot = decoded;
          final snap = _parseRawSnapshot(decoded);
          if (snap.tracks.isNotEmpty) {
            updateServerQuestionCount(snap.tracks);
            return snap;
          }
        }
      }
    } catch (_) {}
    // First-ever Live launch before any disk snapshot exists: show bundled curriculum
    // structure immediately instead of a blank spinner while Live sync finishes.
    try {
      final results = await Future.wait([
        _mock.getSummary(),
        _mock.getTracks(),
        _mock.getGlossary(),
      ]);
      return BootstrapSnapshot(
        summary: results[0] as UserSummary,
        tracks: results[1] as List<TrackItem>,
        glossary: results[2] as List<GlossaryTerm>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistLiveSnapshot(Map<String, dynamic> raw) async {
    _lastLiveRawSnapshot = raw;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_liveSnapshotKey, jsonEncode(raw));
    } catch (_) {}
  }

  Future<BootstrapSnapshot> fetchBootstrapSnapshot() async {
    await init();
    if (_mode == ApiMode.mock) {
      final results = await Future.wait([
        _mock.health(),
        _mock.getSummary(),
        _mock.getTracks(),
        _mock.getMistakes(),
        _mock.getGlossary(),
      ]);
      final tracks = results[2] as List<TrackItem>;
      updateServerQuestionCount(tracks);
      return BootstrapSnapshot(
        health: results[0] as HealthResponse,
        summary: results[1] as UserSummary,
        tracks: tracks,
        mistakes: results[3] as List<MistakeItem>,
        glossary: results[4] as List<GlossaryTerm>,
      );
    }
    final raw = await _live.fetchBootstrapRaw();
    unawaited(_persistLiveSnapshot(raw));
    final snap = _parseRawSnapshot(raw);
    updateServerQuestionCount(snap.tracks);
    return snap;
  }

  /// Fast refresh after quiz/lesson completion: skips the large static glossary list.
  Future<({UserSummary summary, List<TrackItem> tracks, List<MistakeItem> mistakes})>
      fetchProgressSnapshot() async {
    await init();
    if (_mode == ApiMode.mock) {
      final results = await Future.wait([
        _mock.getSummary(),
        _mock.getTracks(),
        _mock.getMistakes(),
      ]);
      final tracks = results[1] as List<TrackItem>;
      updateServerQuestionCount(tracks);
      return (
        summary: results[0] as UserSummary,
        tracks: tracks,
        mistakes: results[2] as List<MistakeItem>,
      );
    }
    final raw = await _live.fetchProgressRaw();
    if (_lastLiveRawSnapshot != null &&
        _lastLiveRawSnapshot!['baseUrl'] == _live.baseUrl) {
      final merged = Map<String, dynamic>.from(_lastLiveRawSnapshot!)
        ..['summary'] = raw['summary']
        ..['tracks'] = raw['tracks']
        ..['mistakes'] = raw['mistakes'];
      unawaited(_persistLiveSnapshot(merged));
    }
    final summary = UserSummary.fromJson(raw['summary'] as Map<String, dynamic>);
    final tracks = ((raw['tracks'] as Map<String, dynamic>)['tracks'] as List<dynamic>)
        .map((e) => TrackItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final mistakes = ((raw['mistakes'] as Map<String, dynamic>)['mistakes'] as List<dynamic>)
        .map((e) => MistakeItem.fromJson(e as Map<String, dynamic>))
        .toList();
    updateServerQuestionCount(tracks);
    return (summary: summary, tracks: tracks, mistakes: mistakes);
  }

  Future<void> resetMock() => _mock.reset();

  Future<HealthResponse> health() async {
    await init();
    return _mode == ApiMode.mock ? _mock.health() : _live.health();
  }

  Future<UserSummary> getSummary() async {
    await init();
    return _mode == ApiMode.mock ? _mock.getSummary() : _live.getSummary();
  }

  Future<List<TrackItem>> getTracks() async {
    await init();
    return _mode == ApiMode.mock ? _mock.getTracks() : _live.getTracks();
  }

  int? _serverTotalQuestions;

  void updateServerQuestionCount(List<TrackItem> tracks) {
    int sum = 0;
    for (final t in tracks) {
      for (final l in t.lessons) {
        sum += l.questionCount;
      }
    }
    _serverTotalQuestions = sum;
  }

  bool get _serverMatchesBundledSeed {
    if (_mode == ApiMode.mock) return true;
    final bundled = _mock.seedQuestionCount;
    return bundled > 0 && _serverTotalQuestions == bundled;
  }

  LessonDetail? getCachedLessonSync(String lessonId) {
    return _lessonCache[lessonId] ?? _mock.tryGetSeedLessonSync(lessonId);
  }

  QuizListResponse? getCachedLessonQuizSync(String lessonId) {
    final cached = _lessonQuizCache[lessonId];
    if (cached != null) return cached;
    if (_serverMatchesBundledSeed) {
      return _mock.tryGetSeedLessonQuizSync(lessonId);
    }
    return null;
  }

  QuizListResponse? tryGetFastSprintSync({
    required int count,
    String? trackId,
    String? roleTag,
    String? freq,
    Set<String> unresolvedMistakeIds = const {},
  }) {
    final isDefault = trackId == null && roleTag == null && freq == null;
    if (_mode == ApiMode.live &&
        isDefault &&
        _prefetchedDefaultSprint != null &&
        _prefetchedDefaultSprintCount == count) {
      final hit = _prefetchedDefaultSprint!;
      _prefetchedDefaultSprint = null;
      _prefetchedDefaultSprintCount = null;
      unawaited(prefetchDefaultSprint(count));
      return hit;
    }
    if (_serverMatchesBundledSeed) {
      return _mock.trySampleSprintSync(
        count: count,
        trackId: trackId,
        roleTag: roleTag,
        freq: freq,
        unresolvedMistakeIds: unresolvedMistakeIds,
      );
    }
    return null;
  }

  QuizQuestionResult? tryCheckQuestionSync({
    required String questionId,
    required String selectedOptionId,
    QuizQuestion? question,
  }) {
    return _mock.tryCheckQuestionSync(
      questionId: questionId,
      selectedOptionId: selectedOptionId,
      expected: question,
    );
  }

  Future<LessonDetail> getLesson(String lessonId) async {
    await init();
    if (_mode == ApiMode.mock) {
      final res = await _mock.getLesson(lessonId);
      _lessonCache[lessonId] = res;
      return res;
    }
    final res = await _live.getLesson(lessonId);
    _lessonCache[lessonId] = res;
    return res;
  }

  Future<void> completeLesson(String lessonId) async {
    await init();
    if (_mode == ApiMode.mock) {
      await _mock.completeLesson(lessonId);
    } else {
      await _live.completeLesson(lessonId);
    }
  }

  Future<void> prefetchLessonQuiz(String lessonId) async {
    await init();
    if (_lessonQuizCache.containsKey(lessonId)) return;
    try {
      await getLessonQuiz(lessonId);
    } catch (_) {}
  }

  Future<QuizListResponse> getLessonQuiz(String lessonId) async {
    await init();
    final cached = _lessonQuizCache[lessonId];
    if (cached != null) return cached;
    final inflight = _inflightLessonQuizzes[lessonId];
    if (inflight != null) return inflight;

    final future = (_mode == ApiMode.mock
            ? _mock.getLessonQuiz(lessonId)
            : _live.getLessonQuiz(lessonId))
        .then((res) {
      _lessonQuizCache[lessonId] = res;
      return res;
    }).whenComplete(() {
      _inflightLessonQuizzes.remove(lessonId);
    });
    _inflightLessonQuizzes[lessonId] = future;
    return future;
  }

  Future<void> prefetchDefaultSprint(int count) async {
    await init();
    if (_mode == ApiMode.mock) return;
    if (_prefetchedDefaultSprint != null && _prefetchedDefaultSprintCount == count) {
      return;
    }
    if (_inflightSprintPrefetch != null) return;
    _inflightSprintPrefetch = _live.getDailySprint(count: count).then((res) {
      _prefetchedDefaultSprint = res;
      _prefetchedDefaultSprintCount = count;
    }).catchError((_) {}).whenComplete(() {
      _inflightSprintPrefetch = null;
    });
  }

  Future<QuizListResponse> getDailySprint({
    int count = 8,
    String? trackId,
    String? roleTag,
    String? freq,
  }) async {
    await init();
    if (_mode == ApiMode.mock) {
      return _mock.getDailySprint(
        count: count,
        trackId: trackId,
        roleTag: roleTag,
        freq: freq,
      );
    }
    final isDefault = trackId == null && roleTag == null && freq == null;
    if (isDefault &&
        _prefetchedDefaultSprint != null &&
        _prefetchedDefaultSprintCount == count) {
      final hit = _prefetchedDefaultSprint!;
      _prefetchedDefaultSprint = null;
      _prefetchedDefaultSprintCount = null;
      unawaited(prefetchDefaultSprint(count));
      return hit;
    }
    return _live.getDailySprint(
      count: count,
      trackId: trackId,
      roleTag: roleTag,
      freq: freq,
    );
  }

  Future<QuizQuestionResult> checkQuestion({
    required String questionId,
    required String selectedOptionId,
    QuizQuestion? question,
  }) async {
    await init();
    await _mock.warmSeed();
    // /api/v1/quizzes/check is read-only; grade in 0ms from verified local seed when matching
    final fast = _mock.tryCheckQuestionSync(
      questionId: questionId,
      selectedOptionId: selectedOptionId,
      expected: question,
    );
    if (fast != null) return fast;
    return _mode == ApiMode.mock
        ? _mock.checkQuestion(questionId: questionId, selectedOptionId: selectedOptionId)
        : _live.checkQuestion(questionId: questionId, selectedOptionId: selectedOptionId);
  }

  Future<QuizSubmitResponse> submitQuiz({
    String? lessonId,
    required String mode,
    required List<Map<String, String>> answers,
  }) async {
    await init();
    return _mode == ApiMode.mock
        ? _mock.submitQuiz(lessonId: lessonId, mode: mode, answers: answers)
        : _live.submitQuiz(lessonId: lessonId, mode: mode, answers: answers);
  }

  Future<List<GlossaryTerm>> getGlossary() async {
    await init();
    return _mode == ApiMode.mock ? _mock.getGlossary() : _live.getGlossary();
  }

  Future<({bool mastered, int masteredCount})> toggleGlossaryMaster(String termId) async {
    await init();
    return _mode == ApiMode.mock
        ? _mock.toggleGlossaryMaster(termId)
        : _live.toggleGlossaryMaster(termId);
  }

  Future<List<MistakeItem>> getMistakes() async {
    await init();
    return _mode == ApiMode.mock ? _mock.getMistakes() : _live.getMistakes();
  }

  Future<TutorSuggestionsResponse> getTutorSuggestions({
    String? lessonId,
    String? questionId,
    String? termId,
    TutorPersona persona = TutorPersona.tutor,
  }) async {
    await init();
    final local = await _mock.tryGetSeedTutorSuggestions(
      lessonId: lessonId,
      questionId: questionId,
      termId: termId,
      persona: persona,
    );
    if (local != null) return local;
    return _mode == ApiMode.mock
        ? _mock.getTutorSuggestions(
            lessonId: lessonId,
            questionId: questionId,
            termId: termId,
            persona: persona,
          )
        : _live.getTutorSuggestions(
            lessonId: lessonId,
            questionId: questionId,
            termId: termId,
            persona: persona,
          );
  }

  Future<TutorChatResponse> chatTutor({
    String? lessonId,
    String? questionId,
    String? termId,
    String? selectedOptionId,
    required TutorPersona persona,
    required String message,
    required List<Map<String, String>> history,
  }) async {
    await init();
    if (_directLlmConfig.isReady) {
      final sugs = await getTutorSuggestions(
        lessonId: lessonId,
        questionId: questionId,
        termId: termId,
        persona: persona,
      );
      try {
        return await _directLlm.chat(
          cfg: _directLlmConfig,
          lessonId: lessonId,
          questionId: questionId,
          termId: termId,
          selectedOptionId: selectedOptionId,
          persona: persona,
          message: message,
          history: history,
          fallbackSuggestions: sugs.suggestions,
        );
      } catch (e) {
        final fallback = await (_mode == ApiMode.mock
            ? _mock.chatTutor(
                lessonId: lessonId,
                questionId: questionId,
                termId: termId,
                selectedOptionId: selectedOptionId,
                persona: persona,
                message: message,
              )
            : _live.chatTutor(
                lessonId: lessonId,
                questionId: questionId,
                termId: termId,
                selectedOptionId: selectedOptionId,
                persona: persona,
                message: message,
                history: history,
              ));
        final err = e.toString().replaceFirst('Exception: ', '');
        return TutorChatResponse(
          reply: '${fallback.reply}\n\n*前端直连 API 调用失败（$err），已自动回退解析。*',
          mode: fallback.mode,
          persona: fallback.persona,
          followUpSuggestions: fallback.followUpSuggestions,
        );
      }
    }
    return _mode == ApiMode.mock
        ? _mock.chatTutor(
            lessonId: lessonId,
            questionId: questionId,
            termId: termId,
            selectedOptionId: selectedOptionId,
            persona: persona,
            message: message,
          )
        : _live.chatTutor(
            lessonId: lessonId,
            questionId: questionId,
            termId: termId,
            selectedOptionId: selectedOptionId,
            persona: persona,
            message: message,
            history: history,
          );
  }
}
