import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import '../models/api_models.dart';

class DirectLlmConfig {
  final bool enabled;
  final String baseUrl;
  final String apiKey;
  final String model;

  const DirectLlmConfig({
    this.enabled = false,
    this.baseUrl = 'https://api.deepseek.com/v1',
    this.apiKey = '',
    this.model = 'deepseek-flash',
  });

  bool get isReady => enabled && apiKey.trim().isNotEmpty && baseUrl.trim().isNotEmpty;

  DirectLlmConfig copyWith({
    bool? enabled,
    String? baseUrl,
    String? apiKey,
    String? model,
  }) =>
      DirectLlmConfig(
        enabled: enabled ?? this.enabled,
        baseUrl: baseUrl ?? this.baseUrl,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
      );
}

/// 前端直连 DeepSeek / OpenAI 兼容大模型客户端（支持离线/Mock 模式下也能真 AI 对话）
class DirectLlmClient {
  Map<String, dynamic>? _seedCache;
  Map<String, dynamic>? _guidesCache;

  Future<void> _ensureContextAssets() async {
    if (_seedCache == null) {
      final raw = await rootBundle.loadString('assets/curriculum.seed.json');
      _seedCache = jsonDecode(raw) as Map<String, dynamic>;
    }
    if (_guidesCache == null) {
      try {
        final raw = await rootBundle.loadString('assets/glossary_guides.json');
        _guidesCache = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        _guidesCache = const {};
      }
    }
  }

  Dio _makeDio(DirectLlmConfig cfg, {int receiveSeconds = 60}) {
    final normalized = cfg.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Dio(
      BaseOptions(
        baseUrl: normalized,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: Duration(seconds: receiveSeconds),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${cfg.apiKey.trim()}',
        },
      ),
    );
  }

  String _endpointPath(String baseUrl) {
    final b = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (b.endsWith('/chat/completions')) return '';
    return '/chat/completions';
  }

  /// 发送极短探测请求验证 DeepSeek / OpenAI 兼容 Key 与模型可用性
  Future<String> testConnection(DirectLlmConfig cfg) async {
    if (cfg.apiKey.trim().isEmpty) {
      throw Exception('请先填写 API Key');
    }
    if (cfg.baseUrl.trim().isEmpty) {
      throw Exception('请填写 API Base URL');
    }
    final model = cfg.model.trim().isEmpty ? 'deepseek-chat' : cfg.model.trim();
    final dio = _makeDio(cfg, receiveSeconds: 25);
    try {
      final r = await dio.post<Map<String, dynamic>>(
        _endpointPath(cfg.baseUrl),
        data: {
          'model': model,
          'messages': [
            {'role': 'user', 'content': '请只回复 OK'},
          ],
          'max_tokens': 16,
        },
      );
      final choices = r.data?['choices'] as List?;
      final text = choices?.isNotEmpty == true
          ? ((choices!.first as Map)['message']?['content']?.toString().trim() ?? 'OK')
          : 'OK';
      return '连接成功！模型 $model 已响应（$text）';
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      final body = e.response?.data;
      final msg = body is Map && body['error'] is Map
          ? (body['error'] as Map)['message']?.toString()
          : null;
      if (code == 401) {
        throw Exception('认证失败 (401)：API Key 无效或已过期');
      }
      if (code == 402) {
        throw Exception('账户余额不足 (402)：请检查 DeepSeek 额度');
      }
      if (code == 404) {
        throw Exception('地址或模型不存在 (404)：请核对 Base URL 和模型名');
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw Exception('请求超时，请检查手机网络后重试');
      }
      throw Exception(msg ?? '连接失败（HTTP ${code ?? '网络异常'}）');
    }
  }

  Future<Map<String, dynamic>> _buildContext({
    String? lessonId,
    String? questionId,
    String? termId,
    String? selectedOptionId,
  }) async {
    await _ensureContextAssets();
    final ctx = <String, dynamic>{};
    final tracks = (_seedCache?['tracks'] as List?) ?? const [];

    if (questionId != null) {
      for (final t in tracks) {
        for (final l in (t['lessons'] as List? ?? const [])) {
          for (final q in (l['questions'] as List? ?? const [])) {
            if (q['id'] == questionId) {
              ctx['question'] = {
                'prompt': q['prompt'],
                'options': q['options'],
                'correct_option_id': q['correct_option_id'],
                'explanation': q['explanation'],
                'wrong_option_hints': q['wrong_option_hints'],
                'interview_answer': q['interview_answer'],
                'follow_up': q['follow_up'],
                if (selectedOptionId != null) 'selected_option_id': selectedOptionId,
              };
              lessonId ??= l['id'] as String?;
            }
          }
        }
      }
    }

    if (lessonId != null) {
      for (final t in tracks) {
        for (final l in (t['lessons'] as List? ?? const [])) {
          if (l['id'] == lessonId) {
            ctx['lesson'] = {
              'title': l['title'],
              'subtitle': l['subtitle'],
              'cards': (l['cards'] as List? ?? const [])
                  .map((c) => {'title': c['title'], 'body': c['body']})
                  .toList(),
            };
          }
        }
      }
    }

    if (termId != null) {
      final glossary = (_seedCache?['glossary'] as List?) ?? const [];
      for (final g in glossary) {
        if (g['id'] == termId) {
          final rich = _guidesCache?[termId] as Map<String, dynamic>?;
          ctx['term'] = {
            'term': g['term'],
            'chinese_name': g['chinese_name'],
            'one_liner': rich?['plain_one_liner'] ?? g['one_liner'],
            if (rich?['analogy'] != null) 'analogy': rich!['analogy'],
            'interview_pitch': g['interview_pitch'],
            'interview_trap': g['interview_trap'],
          };
        }
      }
    }
    return ctx;
  }

  Future<TutorChatResponse> chat({
    required DirectLlmConfig cfg,
    String? lessonId,
    String? questionId,
    String? termId,
    String? selectedOptionId,
    required TutorPersona persona,
    required String message,
    required List<Map<String, String>> history,
    required List<String> fallbackSuggestions,
  }) async {
    final contextData = await _buildContext(
      lessonId: lessonId,
      questionId: questionId,
      termId: termId,
      selectedOptionId: selectedOptionId,
    );

    final style = persona == TutorPersona.interviewer
        ? '你是大厂 AI Agent 技术面试官。先点评用户回答的亮点与漏洞，给出参考分（满分 10 分），再结合资料中的 follow_up 或 interview_trap 发起一轮具体硬核的工程追问；用户尚未作答时先出题引导。'
        : '你是 MomoTalk 中文随堂助教。先用通俗生动的生活类比把原理讲透，指出最易踩的误区，再给一句面试时能直接复述的 30 秒记忆锚点。';

    final systemPrompt =
        '$style 用中文和简洁 Markdown 作答（支持 **加粗**、`代码` 和 > 引用）。'
        '尽量返回纯 JSON 对象：{"reply":"你的回复正文","follow_up_suggestions":["追问1","追问2","追问3"]}。'
        '以下为当前学习上下文资料：\n${jsonEncode(contextData)}';

    final trimmedHistory =
        history.length > 8 ? history.sublist(history.length - 8) : List<Map<String, String>>.from(history);
    if (trimmedHistory.isNotEmpty &&
        trimmedHistory.last['role'] == 'user' &&
        trimmedHistory.last['content'] == message) {
      trimmedHistory.removeLast();
    }

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      for (final h in trimmedHistory)
        {
          'role': h['role'] ?? 'user',
          'content': (h['content'] ?? '').length > 1200
              ? (h['content'] ?? '').substring(0, 1200)
              : (h['content'] ?? ''),
        },
      {'role': 'user', 'content': message},
    ];

    final model = cfg.model.trim().isEmpty ? 'deepseek-chat' : cfg.model.trim();
    final dio = _makeDio(cfg, receiveSeconds: 60);
    final r = await dio.post<Map<String, dynamic>>(
      _endpointPath(cfg.baseUrl),
      data: {
        'model': model,
        'messages': messages,
      },
    );

    final choices = r.data?['choices'] as List?;
    if (choices == null || choices.isEmpty) {
      throw Exception('模型未返回有效回复');
    }
    final rawContent =
        ((choices.first as Map)['message']?['content']?.toString() ?? '').trim();
    if (rawContent.isEmpty) {
      throw Exception('模型返回内容为空');
    }

    final parsed = _parseReply(rawContent, fallbackSuggestions);
    return TutorChatResponse(
      reply: parsed.$1,
      mode: 'live',
      persona: persona,
      followUpSuggestions: parsed.$2,
    );
  }

  (String, List<String>) _parseReply(String raw, List<String> defaults) {
    var data = raw.trim();
    if (data.startsWith('```') && data.endsWith('```')) {
      data = data.replaceFirst(RegExp(r'^```(?:json)?\s*'), '');
      data = data.replaceFirst(RegExp(r'\s*```$'), '').trim();
    }
    if (data.startsWith('{')) {
      try {
        final obj = jsonDecode(data) as Map<String, dynamic>;
        final reply = (obj['reply'] as String?)?.trim() ?? '';
        if (reply.isNotEmpty) {
          final rawSugs = (obj['follow_up_suggestions'] as List?) ?? const [];
          final sugs = rawSugs
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .take(3)
              .toList();
          return (reply, sugs.length >= 2 ? sugs : defaults);
        }
      } catch (_) {
        // Fall back to direct markdown content cleanly
      }
    }
    return (raw, defaults);
  }
}
