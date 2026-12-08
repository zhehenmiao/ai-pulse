import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';
import 'app_provider.dart';

class TtsConfig {
  final bool enabled;
  final String baseUrl;
  final String apiKey;
  final String model;
  final String voice;
  final double speed;
  final bool autoPlayMomo;
  final bool systemFallback;

  const TtsConfig({
    this.enabled = true,
    this.baseUrl = 'https://api.breeze.blue/v1',
    this.apiKey = '',
    this.model = 'breeze-tts-2',
    this.voice = 'alloy',
    this.speed = 1.0,
    this.autoPlayMomo = false,
    this.systemFallback = true,
  });

  bool get hasApiKey => apiKey.trim().isNotEmpty && baseUrl.trim().isNotEmpty;

  TtsConfig copyWith({
    bool? enabled,
    String? baseUrl,
    String? apiKey,
    String? model,
    String? voice,
    double? speed,
    bool? autoPlayMomo,
    bool? systemFallback,
  }) =>
      TtsConfig(
        enabled: enabled ?? this.enabled,
        baseUrl: baseUrl ?? this.baseUrl,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
        voice: voice ?? this.voice,
        speed: speed ?? this.speed,
        autoPlayMomo: autoPlayMomo ?? this.autoPlayMomo,
        systemFallback: systemFallback ?? this.systemFallback,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'model': model,
        'voice': voice,
        'speed': speed,
        'autoPlayMomo': autoPlayMomo,
        'systemFallback': systemFallback,
      };

  factory TtsConfig.fromJson(Map<String, dynamic> json) => TtsConfig(
        enabled: json['enabled'] as bool? ?? true,
        baseUrl: (json['baseUrl'] as String?) ?? 'https://api.breeze.blue/v1',
        apiKey: (json['apiKey'] as String?) ?? '',
        model: (json['model'] as String?) ?? 'breeze-tts-2',
        voice: (json['voice'] as String?) ?? 'alloy',
        speed: ((json['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
        autoPlayMomo: json['autoPlayMomo'] as bool? ?? false,
        systemFallback: json['systemFallback'] as bool? ?? true,
      );
}

class TtsState {
  final TtsConfig config;
  final String? activeId; // ID of currently loading/playing utterance
  final bool loading;
  final bool playing;
  final String? lastError;

  const TtsState({
    this.config = const TtsConfig(),
    this.activeId,
    this.loading = false,
    this.playing = false,
    this.lastError,
  });

  TtsState copyWith({
    TtsConfig? config,
    String? activeId,
    bool clearActive = false,
    bool? loading,
    bool? playing,
    String? lastError,
    bool clearError = false,
  }) =>
      TtsState(
        config: config ?? this.config,
        activeId: clearActive ? null : (activeId ?? this.activeId),
        loading: loading ?? this.loading,
        playing: playing ?? this.playing,
        lastError: clearError ? null : (lastError ?? this.lastError),
      );
}

class TtsController extends StateNotifier<TtsState> {
  static const _storageKey = 'ai_pulse_tts_v1';
  static const _channel = MethodChannel('ai_pulse/device');

  final Ref _ref;
  int _speakEpoch = 0;

  TtsController(this._ref) : super(const TtsState()) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onTtsDone') {
        if (mounted) {
          state = state.copyWith(clearActive: true, loading: false, playing: false);
        }
      }
    });
    _load();
  }

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final cfg = TtsConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        state = state.copyWith(config: cfg);
      }
    } catch (_) {}
  }

  Future<void> saveConfig(TtsConfig next) async {
    final cleaned = next.copyWith(
      baseUrl: next.baseUrl.trim().isEmpty
          ? 'https://api.breeze.blue/v1'
          : next.baseUrl.trim(),
      apiKey: next.apiKey.trim(),
      model: next.model.trim().isEmpty ? 'breeze-tts-2' : next.model.trim(),
      voice: next.voice.trim().isEmpty ? 'alloy' : next.voice.trim(),
      speed: next.speed.clamp(0.5, 2.0),
    );
    state = state.copyWith(config: cleaned, clearError: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(cleaned.toJson()));
    } catch (_) {}
  }

  String _cleanText(String raw) {
    return raw
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
        .replaceAll(RegExp(r'`([^`]+)`'), r'$1')
        .replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1')
        .replaceAll(RegExp(r'\*([^*]+)\*'), r'$1')
        .replaceAll(RegExp(r'[#>*_~]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> stop() async {
    _speakEpoch++;
    state = state.copyWith(clearActive: true, loading: false, playing: false);
    if (_isAndroid) {
      try {
        await _channel.invokeMethod('stopAudio');
      } catch (_) {}
    }
  }

  static bool _isBreezeBlue(String baseUrl) {
    final low = baseUrl.toLowerCase();
    return low.contains('breeze.blue') || low.contains('breezeblue');
  }

  Future<String> _resolveBreezeVoiceId(
    Dio dio,
    String apiKey,
    String voice,
  ) async {
    final cleaned = voice.trim();
    if (cleaned.isNotEmpty && cleaned != 'alloy') return cleaned;
    for (final q in const [
      '/voices?voice_type=default&language_code=zh',
      '/voices?voice_type=default',
      '/voices',
    ]) {
      try {
        final r = await dio.get<dynamic>(
          q,
          options: Options(
            responseType: ResponseType.json,
            headers: {'xi-api-key': apiKey},
          ),
        );
        final data = r.data;
        final items = data is Map
            ? data['voices']
            : (data is List ? data : null);
        if (items is List && items.isNotEmpty && items.first is Map) {
          final first = items.first as Map;
          final vid =
              (first['voice_id'] ?? first['id'] ?? '').toString().trim();
          if (vid.isNotEmpty) return vid;
        }
      } catch (_) {}
    }
    return cleaned.isEmpty ? 'alloy' : cleaned;
  }

  /// 调用 TTS 语音合成：
  /// - BreezeBlue (docs.breezeblue.ai): POST {base}/text-to-speech/{voice} + xi-api-key + {text, model_id, voice_settings:{speed}}
  /// - 硅基流动 / OpenAI TTS: POST {base}/audio/speech + Authorization: Bearer + {model, input, voice, response_format, speed}
  Future<Uint8List> _fetchDirectAudioBytes(TtsConfig cfg, String text) async {
    final base = cfg.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final key = cfg.apiKey.trim();
    final speed = cfg.speed.clamp(0.5, 2.0);
    final dio = Dio(
      BaseOptions(
        baseUrl: base,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 35),
        responseType: ResponseType.bytes,
      ),
    );

    if (_isBreezeBlue(base)) {
      final resolvedVoice = await _resolveBreezeVoiceId(dio, key, cfg.voice);
      final endpoint = base.contains('/text-to-speech/')
          ? ''
          : '/text-to-speech/${Uri.encodeComponent(resolvedVoice)}';
      final resp = await dio.post<List<int>>(
        endpoint,
        options: Options(
          headers: {
            'xi-api-key': key,
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'text': text,
          'model_id': cfg.model.trim().isEmpty ? 'breeze-tts-2' : cfg.model.trim(),
          'voice_settings': {
            'speed': speed,
          },
        },
      );
      final data = resp.data;
      if (data == null || data.isEmpty) {
        throw Exception('BreezeBlue 返回了空音频');
      }
      return Uint8List.fromList(data);
    }

    final endpoint = base.endsWith('/audio/speech') ? '' : '/audio/speech';
    final resp = await dio.post<List<int>>(
      endpoint,
      options: Options(
        headers: {
          'Authorization': 'Bearer $key',
          'Content-Type': 'application/json',
        },
      ),
      data: {
        'model': cfg.model.trim(),
        'input': text,
        'voice': cfg.voice.trim(),
        'response_format': 'mp3',
        'speed': speed,
      },
    );
    final data = resp.data;
    if (data == null || data.isEmpty) {
      throw Exception('TTS 返回了空音频');
    }
    return Uint8List.fromList(data);
  }

  Future<void> speak({
    required String id,
    required String text,
  }) async {
    // Clicking the currently playing button stops playback cleanly
    if (state.activeId == id && (state.playing || state.loading)) {
      await stop();
      return;
    }

    final clean = _cleanText(text);
    if (clean.isEmpty) return;
    final clipped = clean.length > 1400 ? clean.substring(0, 1400) : clean;

    final epoch = ++_speakEpoch;
    final cfg = state.config;
    state = state.copyWith(
      activeId: id,
      loading: true,
      playing: false,
      clearError: true,
    );

    if (!_isAndroid) {
      state = state.copyWith(
        clearActive: true,
        loading: false,
        playing: false,
        lastError: '当前平台暂不支持原生音频播报，请在手机端使用',
      );
      return;
    }

    try {
      Uint8List? audioBytes;
      final repo = _ref.read(apiRepositoryProvider);
      final isLive = _ref.read(appControllerProvider).config.mode == ApiMode.live;

      if (cfg.enabled && cfg.hasApiKey) {
        try {
          audioBytes = await _fetchDirectAudioBytes(cfg, clipped);
        } catch (directErr) {
          if (isLive) {
            audioBytes = await repo.speakTtsViaServer(
              text: clipped,
              voice: cfg.voice,
              speed: cfg.speed,
            );
          } else {
            rethrow;
          }
        }
      } else if (cfg.enabled && isLive) {
        // Try server-synced TTS key even if phone hasn't entered one locally
        try {
          audioBytes = await repo.speakTtsViaServer(
            text: clipped,
            voice: cfg.voice,
            speed: cfg.speed,
          );
        } catch (_) {
          audioBytes = null;
        }
      }

      if (epoch != _speakEpoch || !mounted) return;

      if (audioBytes != null && audioBytes.isNotEmpty) {
        state = state.copyWith(loading: false, playing: true);
        await _channel.invokeMethod('playAudioBase64', {
          'base64': base64Encode(audioBytes),
          'speed': cfg.speed,
        });
        return;
      }

      // Free offline system TTS fallback
      if (cfg.systemFallback) {
        state = state.copyWith(loading: false, playing: true);
        await _channel.invokeMethod('speakSystemTts', {
          'text': clipped,
          'speed': cfg.speed,
        });
        return;
      }

      state = state.copyWith(
        clearActive: true,
        loading: false,
        playing: false,
        lastError: '请先在「我的」里配置 TTS 语音 Key 或开启系统免费语音兜底',
      );
    } catch (e) {
      if (epoch != _speakEpoch || !mounted) return;
      // Graceful fallback to Android system TTS if enabled
      if (cfg.systemFallback) {
        try {
          state = state.copyWith(
            loading: false,
            playing: true,
            lastError: 'TTS API 调用失败，已自动切换手机系统语音朗读',
          );
          await _channel.invokeMethod('speakSystemTts', {
            'text': clipped,
            'speed': cfg.speed,
          });
          return;
        } catch (_) {}
      }
      state = state.copyWith(
        clearActive: true,
        loading: false,
        playing: false,
        lastError: '语音合成失败：${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Future<String> testCurrentConfig(TtsConfig draft) async {
    final sample = '老师好，智阶语音播报通道测试成功！祝你早日拿下大厂 Offer！';
    if (!_isAndroid) {
      return '请在 Android 真机上试听语音';
    }
    if (draft.hasApiKey) {
      final bytes = await _fetchDirectAudioBytes(draft, sample);
      await _channel.invokeMethod('playAudioBase64', {
        'base64': base64Encode(bytes),
        'speed': draft.speed,
      });
      return '试听成功！已收到 ${(bytes.length / 1024).toStringAsFixed(1)} KB 音频（${draft.model} / ${draft.voice}）';
    }
    if (draft.systemFallback) {
      await _channel.invokeMethod('speakSystemTts', {
        'text': sample,
        'speed': draft.speed,
      });
      return '未填 API Key，已使用手机自带中文系统语音试听！';
    }
    throw Exception('请先填写 TTS API Key 或开启手机系统语音兜底');
  }
}

final ttsProvider = StateNotifierProvider<TtsController, TtsState>((ref) {
  return TtsController(ref);
});
