import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../models/api_models.dart';

class LiveApiClient {
  late Dio _dio;
  String _baseUrl;
  String? _token;
  Future<String?> Function()? onUnauthorized;

  LiveApiClient({String baseUrl = 'http://localhost:8000'})
      : _baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), '') {
    _dio = _createDio();
  }

  bool get hasToken => _token != null && _token!.isNotEmpty;

  Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 60),
        headers: {'Content-Type': 'application/json'},
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_token != null && _token!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $_token';
          }
          handler.next(options);
        },
        onError: (e, handler) async {
          if (e.response?.statusCode == 401 &&
              onUnauthorized != null &&
              e.requestOptions.extra['_retried401'] != true &&
              !e.requestOptions.path.contains('/auth/')) {
            try {
              final newToken = await onUnauthorized!();
              if (newToken != null && newToken.isNotEmpty) {
                _token = newToken;
                final opts = e.requestOptions;
                opts.extra['_retried401'] = true;
                opts.headers['Authorization'] = 'Bearer $newToken';
                final retryRes = await _dio.fetch<dynamic>(opts);
                return handler.resolve(retryRes);
              }
            } catch (_) {}
          }
          handler.next(e);
        },
      ),
    );
    return dio;
  }

  String get baseUrl => _baseUrl;

  void setBaseUrl(String url) {
    _baseUrl = url.replaceAll(RegExp(r'/+$'), '');
    _dio = _createDio();
  }

  void setToken(String? token) {
    _token = token;
  }

  Exception _wrapError(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is Map) {
      final msg = (data['error'] as Map)['message']?.toString();
      if (msg != null && msg.isNotEmpty) return Exception(msg);
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return Exception('连接后端超时，请检查局域网地址或 FastAPI 服务');
    }
    return Exception('无法连接后端 ($_baseUrl)，请确认 Codex FastAPI 已运行');
  }

  Future<Map<String, dynamic>> fetchBootstrapRaw() async {
    try {
      final results = await Future.wait([
        _dio.get<Map<String, dynamic>>('/api/v1/health'),
        _dio.get<Map<String, dynamic>>('/api/v1/me/summary'),
        _dio.get<Map<String, dynamic>>('/api/v1/tracks'),
        _dio.get<Map<String, dynamic>>('/api/v1/mistakes'),
        _dio.get<Map<String, dynamic>>('/api/v1/glossary'),
      ]);
      return {
        'baseUrl': _baseUrl,
        'health': results[0].data!,
        'summary': results[1].data!,
        'tracks': results[2].data!,
        'mistakes': results[3].data!,
        'glossary': results[4].data!,
      };
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<Map<String, dynamic>> fetchProgressRaw() async {
    try {
      final results = await Future.wait([
        _dio.get<Map<String, dynamic>>('/api/v1/me/summary'),
        _dio.get<Map<String, dynamic>>('/api/v1/tracks'),
        _dio.get<Map<String, dynamic>>('/api/v1/mistakes'),
      ]);
      return {
        'baseUrl': _baseUrl,
        'summary': results[0].data!,
        'tracks': results[1].data!,
        'mistakes': results[2].data!,
      };
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<HealthResponse> health() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/health');
      return HealthResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<AuthResponse> guestAuth(String deviceId) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/api/v1/auth/guest',
        data: {'device_id': deviceId},
      );
      return AuthResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<UserSummary> getSummary() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/me/summary');
      return UserSummary.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<List<TrackItem>> getTracks() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/tracks');
      return (r.data!['tracks'] as List<dynamic>)
          .map((e) => TrackItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<LessonDetail> getLesson(String lessonId) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/lessons/$lessonId');
      return LessonDetail.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<void> completeLesson(String lessonId) async {
    try {
      await _dio.post<Map<String, dynamic>>('/api/v1/lessons/$lessonId/complete');
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<QuizListResponse> getLessonQuiz(String lessonId) async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/lessons/$lessonId/quiz');
      return QuizListResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<QuizListResponse> getDailySprint({
    int count = 8,
    String? trackId,
    String? roleTag,
    String? freq,
  }) async {
    try {
      final params = <String, dynamic>{'count': count};
      if (trackId != null) params['track_id'] = trackId;
      if (roleTag != null) params['role_tag'] = roleTag;
      if (freq != null) params['freq'] = freq;
      final r = await _dio.get<Map<String, dynamic>>(
        '/api/v1/quizzes/daily-sprint',
        queryParameters: params,
      );
      return QuizListResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<QuizQuestionResult> checkQuestion({
    required String questionId,
    required String selectedOptionId,
  }) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/api/v1/quizzes/check',
        data: {
          'question_id': questionId,
          'selected_option_id': selectedOptionId,
        },
      );
      return QuizQuestionResult.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<QuizSubmitResponse> submitQuiz({
    String? lessonId,
    required String mode,
    required List<Map<String, String>> answers,
  }) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/api/v1/quizzes/submit',
        data: {
          'lesson_id': lessonId,
          'mode': mode,
          'answers': answers,
        },
      );
      return QuizSubmitResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<List<GlossaryTerm>> getGlossary({String? category, String? q}) async {
    try {
      final params = <String, dynamic>{};
      if (category != null && category != '全部') params['category'] = category;
      if (q != null && q.isNotEmpty) params['q'] = q;
      final r = await _dio.get<Map<String, dynamic>>(
        '/api/v1/glossary',
        queryParameters: params,
      );
      return (r.data!['terms'] as List<dynamic>)
          .map((e) => GlossaryTerm.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<({bool mastered, int masteredCount})> toggleGlossaryMaster(String termId) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>('/api/v1/glossary/$termId/master');
      return (
        mastered: r.data!['mastered'] as bool,
        masteredCount: (r.data!['mastered_count'] as num).toInt(),
      );
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<List<MistakeItem>> getMistakes() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>('/api/v1/mistakes');
      return (r.data!['mistakes'] as List<dynamic>)
          .map((e) => MistakeItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<TutorSuggestionsResponse> getTutorSuggestions({
    String? lessonId,
    String? questionId,
    String? termId,
    TutorPersona persona = TutorPersona.tutor,
  }) async {
    try {
      final params = <String, dynamic>{
        'persona': persona == TutorPersona.interviewer ? 'interviewer' : 'tutor',
      };
      if (lessonId != null) params['lesson_id'] = lessonId;
      if (questionId != null) params['question_id'] = questionId;
      if (termId != null) params['term_id'] = termId;
      final r = await _dio.get<Map<String, dynamic>>(
        '/api/v1/tutor/suggestions',
        queryParameters: params,
      );
      return TutorSuggestionsResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<Map<String, dynamic>> syncLlmConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) async {
    try {
      final r = await _dio.put<Map<String, dynamic>>(
        '/api/v1/tutor/llm-config',
        data: {
          'base_url': baseUrl.trim(),
          'api_key': apiKey.trim(),
          'model': model.trim(),
        },
      );
      return r.data ?? const {};
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<Map<String, dynamic>> syncTtsConfig({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String voice,
    required double speed,
  }) async {
    try {
      final r = await _dio.put<Map<String, dynamic>>(
        '/api/v1/tts/config',
        data: {
          'base_url': baseUrl.trim(),
          'api_key': apiKey.trim(),
          'model': model.trim(),
          'voice': voice.trim(),
          'speed': speed,
        },
      );
      return r.data ?? const {};
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }

  Future<Uint8List> speakTts({
    required String text,
    String? voice,
    double? speed,
  }) async {
    try {
      final r = await _dio.post<List<int>>(
        '/api/v1/tts/speak',
        data: {
          'text': text,
          if (voice != null && voice.isNotEmpty) 'voice': voice,
          if (speed != null) 'speed': speed,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(r.data ?? const []);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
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
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/api/v1/tutor/chat',
        data: {
          'lesson_id': lessonId,
          'question_id': questionId,
          'term_id': termId,
          'selected_option_id': selectedOptionId,
          'persona': persona == TutorPersona.interviewer ? 'interviewer' : 'tutor',
          'message': message,
          'history': history,
        },
      );
      return TutorChatResponse.fromJson(r.data!);
    } on DioException catch (e) {
      throw _wrapError(e);
    }
  }
}
