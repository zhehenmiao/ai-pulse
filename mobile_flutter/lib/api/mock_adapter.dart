import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';

Map<String, dynamic> _decodeSeedJson(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

class MockApiAdapter {
  static const _storageKey = 'aipulse_flutter_mock_v2';
  Map<String, dynamic>? _seed;
  Map<String, dynamic>? _state;
  Map<String, ({Map<String, dynamic> track, Map<String, dynamic> lesson})>? _lessonIndex;
  Map<String, ({Map<String, dynamic> lesson, Map<String, dynamic> question})>? _questionIndex;

  Future<Map<String, dynamic>>? _seedLoading;

  Future<void> warmSeed() async {
    await _ensureSeed();
  }

  Future<Map<String, dynamic>> _ensureSeed() async {
    if (_seed != null) return _seed!;
    if (_seedLoading != null) return _seedLoading!;
    _seedLoading = _loadAndIndexSeed().whenComplete(() => _seedLoading = null);
    return _seedLoading!;
  }

  Future<Map<String, dynamic>> _loadAndIndexSeed() async {
    final raw = await rootBundle.loadString('assets/curriculum.seed.json');
    final parsed = await compute(_decodeSeedJson, raw);
    final lIdx = <String, ({Map<String, dynamic> track, Map<String, dynamic> lesson})>{};
    final qIdx = <String, ({Map<String, dynamic> lesson, Map<String, dynamic> question})>{};
    for (final rawT in parsed['tracks'] as List<dynamic>) {
      final t = rawT as Map<String, dynamic>;
      for (final rawL in t['lessons'] as List<dynamic>) {
        final l = rawL as Map<String, dynamic>;
        lIdx[l['id'] as String] = (track: t, lesson: l);
        for (final rawQ in l['questions'] as List<dynamic>) {
          final q = rawQ as Map<String, dynamic>;
          qIdx[q['id'] as String] = (lesson: l, question: q);
        }
      }
    }
    _lessonIndex = lIdx;
    _questionIndex = qIdx;
    _seed = parsed;
    return _seed!;
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String _yesterdayKey() {
    final d = DateTime.now().subtract(const Duration(days: 1));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> _defaultState() => {
        'xp': 0,
        'streak_days': 0,
        'last_active_date': null,
        'daily_done_date': null,
        'daily_done': 0,
        'lesson_status': <String, dynamic>{},
        'lesson_best_score': <String, dynamic>{},
        'question_stats': <String, dynamic>{},
        'mastered_terms': <String, dynamic>{},
        'mistakes': <String, dynamic>{},
      };

  Future<Map<String, dynamic>> _loadState() async {
    if (_state != null) return _state!;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        _state = {..._defaultState(), ...(jsonDecode(raw) as Map<String, dynamic>)};
        return _state!;
      } catch (_) {}
    }
    _state = _defaultState();
    return _state!;
  }

  Future<void> _saveState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_state ?? _defaultState()));
  }

  Future<void> reset() async {
    _state = _defaultState();
    await _saveState();
  }

  void _bumpStreak(Map<String, dynamic> st, {bool countDaily = true}) {
    final today = _todayKey();
    if (st['last_active_date'] != today) {
      if (st['last_active_date'] == _yesterdayKey()) {
        st['streak_days'] = ((st['streak_days'] as num?)?.toInt() ?? 0) + 1;
      } else {
        st['streak_days'] = 1;
      }
      st['last_active_date'] = today;
    }
    if (st['daily_done_date'] != today) {
      st['daily_done_date'] = today;
      st['daily_done'] = 0;
    }
    if (countDaily) {
      st['daily_done'] = ((st['daily_done'] as num?)?.toInt() ?? 0) + 1;
    }
  }

  Future<HealthResponse> health() async => const HealthResponse(
        status: 'ok',
        database: 'connected',
        tutorMode: 'fallback',
        llmModel: 'flutter-local-mock',
        version: '2.0.0-mock',
      );

  Future<UserSummary> getSummary() async {
    final seed = await _ensureSeed();
    final st = await _loadState();
    final tracks = (seed['tracks'] as List<dynamic>).cast<Map<String, dynamic>>();
    final glossary = (seed['glossary'] as List<dynamic>).cast<Map<String, dynamic>>();
    final lessonStatus = Map<String, dynamic>.from(st['lesson_status'] as Map);
    final qStats = Map<String, dynamic>.from(st['question_stats'] as Map);
    final mastered = Map<String, dynamic>.from(st['mastered_terms'] as Map);
    final mistakes = Map<String, dynamic>.from(st['mistakes'] as Map);

    int completedLessons = 0;
    int totalLessons = 0;
    String? nextLessonId;
    final masteryList = <TrackMastery>[];

    for (final t in tracks) {
      final lessons = (t['lessons'] as List<dynamic>).cast<Map<String, dynamic>>();
      int tComp = 0;
      int tAns = 0;
      int tCor = 0;
      for (final l in lessons) {
        totalLessons++;
        final lid = l['id'] as String;
        final status = lessonStatus[lid] as String? ?? 'available';
        if (status == 'completed') {
          completedLessons++;
          tComp++;
        } else {
          nextLessonId ??= lid;
        }
        for (final q in (l['questions'] as List<dynamic>).cast<Map<String, dynamic>>()) {
          final qs = qStats[q['id']] as Map<String, dynamic>?;
          if (qs != null) {
            tAns += (qs['a'] as num).toInt();
            tCor += (qs['c'] as num).toInt();
          }
        }
      }
      masteryList.add(TrackMastery(
        trackId: t['id'] as String,
        title: t['title'] as String,
        completedLessons: tComp,
        totalLessons: lessons.length,
        accuracyRate: tAns > 0 ? tCor / tAns : 0,
      ));
    }
    nextLessonId ??= (tracks.first['lessons'] as List).first['id'] as String;

    int totalAns = 0;
    int totalCor = 0;
    for (final v in qStats.values) {
      final m = v as Map<String, dynamic>;
      totalAns += (m['a'] as num).toInt();
      totalCor += (m['c'] as num).toInt();
    }
    final unresolvedMistakes = mistakes.values
        .where((v) => !((v as Map<String, dynamic>)['resolved'] as bool? ?? false))
        .length;
    final masteredCount = mastered.values.where((v) => v == true).length;

    return UserSummary(
      user: UserProfile(
        id: 'flutter-guest-1',
        nickname: '大厂 Offer 冲刺生',
        isGuest: true,
        xp: (st['xp'] as num?)?.toInt() ?? 0,
        streakDays: (st['streak_days'] as num?)?.toInt() ?? 0,
        dailyGoalTarget: 3,
        createdAt: DateTime.now().toIso8601String(),
      ),
      dailyGoalDone: st['daily_done_date'] == _todayKey()
          ? (st['daily_done'] as num?)?.toInt() ?? 0
          : 0,
      dailyGoalTarget: 3,
      completedLessonsCount: completedLessons,
      totalLessonsCount: totalLessons,
      totalQuestionsAnswered: totalAns,
      overallAccuracy: totalAns > 0 ? totalCor / totalAns : 0,
      unresolvedMistakesCount: unresolvedMistakes,
      masteredTermsCount: masteredCount,
      totalTermsCount: glossary.length,
      nextRecommendedLessonId: nextLessonId,
      trackMastery: masteryList,
    );
  }

  Future<List<TrackItem>> getTracks() async {
    final seed = await _ensureSeed();
    final st = await _loadState();
    final lessonStatus = Map<String, dynamic>.from(st['lesson_status'] as Map);
    final bestScores = Map<String, dynamic>.from(st['lesson_best_score'] as Map);

    return (seed['tracks'] as List<dynamic>).map((rawT) {
      final t = rawT as Map<String, dynamic>;
      final lessons = (t['lessons'] as List<dynamic>).map((rawL) {
        final l = rawL as Map<String, dynamic>;
        final lid = l['id'] as String;
        return LessonSummary(
          id: lid,
          trackId: t['id'] as String,
          order: (l['order'] as num).toInt(),
          title: l['title'] as String,
          subtitle: l['subtitle'] as String,
          estimatedMinutes: (l['estimated_minutes'] as num).toInt(),
          xpReward: (l['xp_reward'] as num).toInt(),
          questionCount: (l['questions'] as List).length,
          status: lessonStatus[lid] as String? ?? 'available',
          bestScore: (bestScores[lid] as num?)?.toInt(),
        );
      }).toList();
      return TrackItem(
        id: t['id'] as String,
        order: (t['order'] as num).toInt(),
        title: t['title'] as String,
        subtitle: t['subtitle'] as String,
        level: t['level'] as String? ?? '面试高频',
        roleFocus: t['role_focus'] as String? ?? 'Agent工程',
        accentColor: t['accent_color'] as String? ?? '#128AFA',
        icon: t['icon'] as String? ?? 'sparkles',
        completedCount: lessons.where((e) => e.status == 'completed').length,
        totalCount: lessons.length,
        lessons: lessons,
      );
    }).toList();
  }

  Future<({Map<String, dynamic> track, Map<String, dynamic> lesson})> _findLesson(
      String lessonId) async {
    await _ensureSeed();
    final found = _lessonIndex?[lessonId];
    if (found != null) return found;
    throw Exception('Lesson not found: $lessonId');
  }

  Future<({Map<String, dynamic> lesson, Map<String, dynamic> question})> _findQuestion(
      String questionId) async {
    await _ensureSeed();
    final found = _questionIndex?[questionId];
    if (found != null) return found;
    throw Exception('Question not found: $questionId');
  }

  QuizQuestion _toPublicQuestion(String lessonId, Map<String, dynamic> q) =>
      QuizQuestion.fromJson({...q, 'lesson_id': lessonId});

  int get seedQuestionCount => _questionIndex?.length ?? 0;

  /// Synchronous 0ms sprint sampler using the user's real cloud unresolved mistake IDs.
  QuizListResponse? trySampleSprintSync({
    required int count,
    String? trackId,
    String? roleTag,
    String? freq,
    Set<String> unresolvedMistakeIds = const {},
  }) {
    final seed = _seed;
    if (seed == null) return null;
    final rng = Random();
    final pool = <({String lid, Map<String, dynamic> q, double prio})>[];
    String title = '大厂高频综合快刷';

    for (final rawT in seed['tracks'] as List<dynamic>) {
      final t = rawT as Map<String, dynamic>;
      if (trackId != null && t['id'] != trackId) continue;
      if (trackId != null) title = '${t['title']} · 专项刷题';
      for (final rawL in t['lessons'] as List<dynamic>) {
        final l = rawL as Map<String, dynamic>;
        for (final rawQ in l['questions'] as List<dynamic>) {
          final q = rawQ as Map<String, dynamic>;
          if (roleTag != null && q['role_tag'] != roleTag) continue;
          if (freq != null && q['interview_freq'] != freq) continue;
          final isMistake = unresolvedMistakeIds.contains(q['id']);
          final boost = q['interview_freq'] == '必考' ? 0.2 : 0.5;
          pool.add((
            lid: l['id'] as String,
            q: q,
            prio: isMistake ? 0 : boost + rng.nextDouble(),
          ));
        }
      }
    }
    if (pool.isEmpty) return null;
    if (roleTag != null) title = '$roleTag · 大厂面试专场';
    if (freq == '必考') title = '大厂必考题冲刺';
    pool.sort((a, b) => a.prio.compareTo(b.prio));
    return QuizListResponse(
      lessonId: trackId ?? roleTag ?? 'daily-sprint',
      lessonTitle: title,
      questions: pool.take(count).map((e) => _toPublicQuestion(e.lid, e.q)).toList(),
    );
  }

  /// Synchronous O(1) lookup for bundled lesson quiz (0ms render when server seed matches).
  QuizListResponse? tryGetSeedLessonQuizSync(String lessonId) {
    final found = _lessonIndex?[lessonId];
    if (found == null) return null;
    final questions = (found.lesson['questions'] as List<dynamic>)
        .map((q) => _toPublicQuestion(lessonId, q as Map<String, dynamic>))
        .toList();
    return QuizListResponse(
      lessonId: lessonId,
      lessonTitle: found.lesson['title'] as String,
      questions: questions,
    );
  }
  LessonDetail? tryGetSeedLessonSync(String lessonId) {
    final found = _lessonIndex?[lessonId];
    if (found == null) return null;
    return LessonDetail(
      id: found.lesson['id'] as String,
      trackId: found.track['id'] as String,
      trackTitle: found.track['title'] as String,
      title: found.lesson['title'] as String,
      subtitle: found.lesson['subtitle'] as String,
      estimatedMinutes: (found.lesson['estimated_minutes'] as num).toInt(),
      xpReward: (found.lesson['xp_reward'] as num).toInt(),
      status: 'available',
      cards: (found.lesson['cards'] as List<dynamic>)
          .map((e) => LessonCardModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      questionCount: (found.lesson['questions'] as List).length,
      tutorQuickPrompts: (found.lesson['tutor_quick_prompts'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
    );
  }

  /// Synchronous O(1) local answer check. Validates prompt & options match when
  /// [expected] is provided so any server hot-edited question safely falls back to Live HTTP.
  QuizQuestionResult? tryCheckQuestionSync({
    required String questionId,
    required String selectedOptionId,
    QuizQuestion? expected,
  }) {
    final found = _questionIndex?[questionId];
    if (found == null) return null;
    final q = found.question;
    final seedOptions = (q['options'] as List<dynamic>).cast<Map<String, dynamic>>();
    if (expected != null) {
      if (expected.prompt != q['prompt'] || expected.options.length != seedOptions.length) {
        return null;
      }
      for (int i = 0; i < seedOptions.length; i++) {
        if (expected.options[i].id != seedOptions[i]['id'] ||
            expected.options[i].text != seedOptions[i]['text']) {
          return null;
        }
      }
    }
    final hasOption = seedOptions.any((o) => o['id'] == selectedOptionId);
    if (!hasOption) return null;
    final correct = q['correct_option_id'] as String;
    final isRight = selectedOptionId == correct;
    final hints = (q['wrong_option_hints'] as Map<String, dynamic>?) ?? {};
    return QuizQuestionResult(
      questionId: questionId,
      selectedOptionId: selectedOptionId,
      correctOptionId: correct,
      isCorrect: isRight,
      explanation: q['explanation'] as String,
      wrongHint: isRight ? null : hints[selectedOptionId] as String?,
      interviewAnswer: q['interview_answer'] as String?,
      followUp: q['follow_up'] as String?,
    );
  }

  Future<TutorSuggestionsResponse?> tryGetSeedTutorSuggestions({
    String? lessonId,
    String? questionId,
    String? termId,
    TutorPersona persona = TutorPersona.tutor,
  }) async {
    await _ensureSeed();
    if (questionId != null && !(_questionIndex?.containsKey(questionId) ?? false)) {
      return null;
    }
    if (lessonId != null &&
        questionId == null &&
        termId == null &&
        !(_lessonIndex?.containsKey(lessonId) ?? false)) {
      return null;
    }
    try {
      return await getTutorSuggestions(
        lessonId: lessonId,
        questionId: questionId,
        termId: termId,
        persona: persona,
      );
    } catch (_) {
      return null;
    }
  }

  Future<LessonDetail> getLesson(String lessonId) async {
    final found = await _findLesson(lessonId);
    final st = await _loadState();
    final status = (st['lesson_status'] as Map)[lessonId] as String? ?? 'available';
    return LessonDetail(
      id: found.lesson['id'] as String,
      trackId: found.track['id'] as String,
      trackTitle: found.track['title'] as String,
      title: found.lesson['title'] as String,
      subtitle: found.lesson['subtitle'] as String,
      estimatedMinutes: (found.lesson['estimated_minutes'] as num).toInt(),
      xpReward: (found.lesson['xp_reward'] as num).toInt(),
      status: status,
      cards: (found.lesson['cards'] as List<dynamic>)
          .map((e) => LessonCardModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      questionCount: (found.lesson['questions'] as List).length,
      tutorQuickPrompts: (found.lesson['tutor_quick_prompts'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
    );
  }

  Future<void> completeLesson(String lessonId) async {
    final st = await _loadState();
    final map = Map<String, dynamic>.from(st['lesson_status'] as Map);
    final prev = map[lessonId] as String? ?? 'available';
    if (prev == 'available' || prev == 'locked') {
      map[lessonId] = 'reading_done';
      st['lesson_status'] = map;
      st['xp'] = ((st['xp'] as num?)?.toInt() ?? 0) + 20;
      _bumpStreak(st);
      await _saveState();
    }
  }

  Future<QuizListResponse> getLessonQuiz(String lessonId) async {
    final found = await _findLesson(lessonId);
    final questions = (found.lesson['questions'] as List<dynamic>)
        .map((q) => _toPublicQuestion(lessonId, q as Map<String, dynamic>))
        .toList();
    return QuizListResponse(
      lessonId: lessonId,
      lessonTitle: found.lesson['title'] as String,
      questions: questions,
    );
  }

  Future<QuizListResponse> getDailySprint({
    int count = 8,
    String? trackId,
    String? roleTag,
    String? freq,
  }) async {
    final seed = await _ensureSeed();
    final st = await _loadState();
    final mistakes = Map<String, dynamic>.from(st['mistakes'] as Map);
    final rng = Random();
    final pool = <({String lid, Map<String, dynamic> q, double prio})>[];
    String title = '大厂高频综合快刷';

    for (final rawT in seed['tracks'] as List<dynamic>) {
      final t = rawT as Map<String, dynamic>;
      if (trackId != null && t['id'] != trackId) continue;
      if (trackId != null) title = '${t['title']} · 专项刷题';
      for (final rawL in t['lessons'] as List<dynamic>) {
        final l = rawL as Map<String, dynamic>;
        for (final rawQ in l['questions'] as List<dynamic>) {
          final q = rawQ as Map<String, dynamic>;
          if (roleTag != null && q['role_tag'] != roleTag) continue;
          if (freq != null && q['interview_freq'] != freq) continue;
          final m = mistakes[q['id']] as Map<String, dynamic>?;
          final isMistake = m != null && !(m['resolved'] as bool? ?? false);
          final boost = q['interview_freq'] == '必考' ? 0.2 : 0.5;
          pool.add((
            lid: l['id'] as String,
            q: q,
            prio: isMistake ? 0 : boost + rng.nextDouble(),
          ));
        }
      }
    }

    if (roleTag != null) title = '$roleTag · 大厂面试专场';
    if (freq == '必考') title = '大厂必考题冲刺';
    pool.sort((a, b) => a.prio.compareTo(b.prio));

    return QuizListResponse(
      lessonId: trackId ?? roleTag ?? 'daily-sprint',
      lessonTitle: title,
      questions: pool.take(count).map((e) => _toPublicQuestion(e.lid, e.q)).toList(),
    );
  }

  Future<QuizQuestionResult> checkQuestion({
    required String questionId,
    required String selectedOptionId,
  }) async {
    final found = await _findQuestion(questionId);
    final q = found.question;
    final correct = q['correct_option_id'] as String;
    final isRight = selectedOptionId == correct;
    final hints = (q['wrong_option_hints'] as Map<String, dynamic>?) ?? {};
    return QuizQuestionResult(
      questionId: questionId,
      selectedOptionId: selectedOptionId,
      correctOptionId: correct,
      isCorrect: isRight,
      explanation: q['explanation'] as String,
      wrongHint: isRight ? null : hints[selectedOptionId] as String?,
      interviewAnswer: q['interview_answer'] as String?,
      followUp: q['follow_up'] as String?,
    );
  }

  Future<QuizSubmitResponse> submitQuiz({
    String? lessonId,
    required String mode,
    required List<Map<String, String>> answers,
  }) async {
    final st = await _loadState();
    final qStats = Map<String, dynamic>.from(st['question_stats'] as Map);
    final mistakes = Map<String, dynamic>.from(st['mistakes'] as Map);
    final results = <QuizQuestionResult>[];
    int correctCount = 0;

    for (final ans in answers) {
      final qid = ans['question_id']!;
      final sel = ans['selected_option_id']!;
      final found = await _findQuestion(qid);
      final q = found.question;
      final correct = q['correct_option_id'] as String;
      final isRight = sel == correct;
      if (isRight) correctCount++;

      final prevStat = (qStats[qid] as Map<String, dynamic>?) ?? {'a': 0, 'c': 0};
      qStats[qid] = {
        'a': (prevStat['a'] as num).toInt() + 1,
        'c': (prevStat['c'] as num).toInt() + (isRight ? 1 : 0),
      };

      if (!isRight) {
        final prevM = mistakes[qid] as Map<String, dynamic>?;
        mistakes[qid] = {
          'question_id': qid,
          'lesson_id': found.lesson['id'],
          'last_selected': sel,
          'wrong_count': ((prevM?['wrong_count'] as num?)?.toInt() ?? 0) + 1,
          'resolved': false,
          'updated_at': DateTime.now().toIso8601String(),
        };
      } else if (mistakes[qid] != null) {
        final m = Map<String, dynamic>.from(mistakes[qid] as Map);
        m['resolved'] = true;
        mistakes[qid] = m;
      }

      final hints = (q['wrong_option_hints'] as Map<String, dynamic>?) ?? {};
      results.add(QuizQuestionResult(
        questionId: qid,
        selectedOptionId: sel,
        correctOptionId: correct,
        isCorrect: isRight,
        explanation: q['explanation'] as String,
        wrongHint: isRight ? null : hints[sel] as String?,
        interviewAnswer: q['interview_answer'] as String?,
        followUp: q['follow_up'] as String?,
      ));
    }

    final total = results.length;
    final score = total > 0 ? ((correctCount / total) * 100).round() : 0;
    int xpAwarded = correctCount * 15;
    bool lessonCompleted = false;

    if (mode == 'lesson' && lessonId != null) {
      final found = await _findLesson(lessonId);
      final bestMap = Map<String, dynamic>.from(st['lesson_best_score'] as Map);
      final statusMap = Map<String, dynamic>.from(st['lesson_status'] as Map);
      if (score > ((bestMap[lessonId] as num?)?.toInt() ?? 0)) {
        bestMap[lessonId] = score;
      }
      if (score >= 60) {
        lessonCompleted = true;
        if (statusMap[lessonId] != 'completed') {
          xpAwarded += (found.lesson['xp_reward'] as num).toInt();
        }
        statusMap[lessonId] = 'completed';
      }
      st['lesson_best_score'] = bestMap;
      st['lesson_status'] = statusMap;
    }

    st['question_stats'] = qStats;
    st['mistakes'] = mistakes;
    st['xp'] = ((st['xp'] as num?)?.toInt() ?? 0) + xpAwarded;
    _bumpStreak(st, countDaily: total > 0);
    await _saveState();

    return QuizSubmitResponse(
      correctCount: correctCount,
      totalCount: total,
      scorePercent: score,
      xpAwarded: xpAwarded,
      totalXp: (st['xp'] as num).toInt(),
      streakDays: (st['streak_days'] as num).toInt(),
      lessonCompleted: lessonCompleted,
      results: results,
    );
  }

  Future<List<GlossaryTerm>> getGlossary() async {
    final seed = await _ensureSeed();
    final st = await _loadState();
    final mastered = Map<String, dynamic>.from(st['mastered_terms'] as Map);
    return (seed['glossary'] as List<dynamic>).map((raw) {
      final g = raw as Map<String, dynamic>;
      final hot = g['hot_level'] == '基础' ? '高频' : g['hot_level'];
      return GlossaryTerm.fromJson({
        ...g,
        'hot_level': hot,
        'mastered': mastered[g['id']] == true,
      });
    }).toList();
  }

  Future<({bool mastered, int masteredCount})> toggleGlossaryMaster(String termId) async {
    final st = await _loadState();
    final map = Map<String, dynamic>.from(st['mastered_terms'] as Map);
    final nextVal = !(map[termId] == true);
    map[termId] = nextVal;
    st['mastered_terms'] = map;
    await _saveState();
    return (
      mastered: nextVal,
      masteredCount: map.values.where((v) => v == true).length,
    );
  }

  Future<List<MistakeItem>> getMistakes() async {
    final st = await _loadState();
    final mistakes = Map<String, dynamic>.from(st['mistakes'] as Map);
    final items = <MistakeItem>[];
    for (final v in mistakes.values) {
      final m = v as Map<String, dynamic>;
      if (m['resolved'] == true) continue;
      final found = await _findQuestion(m['question_id'] as String);
      final q = found.question;
      items.add(MistakeItem(
        question: _toPublicQuestion(found.lesson['id'] as String, q),
        lessonTitle: found.lesson['title'] as String,
        lastSelectedOptionId: m['last_selected'] as String,
        correctOptionId: q['correct_option_id'] as String,
        explanation: q['explanation'] as String,
        interviewAnswer: q['interview_answer'] as String?,
        followUp: q['follow_up'] as String?,
        wrongCount: (m['wrong_count'] as num).toInt(),
        updatedAt: m['updated_at'] as String,
      ));
    }
    return items;
  }

  Future<TutorSuggestionsResponse> getTutorSuggestions({
    String? lessonId,
    String? questionId,
    String? termId,
    TutorPersona persona = TutorPersona.tutor,
  }) async {
    final seed = await _ensureSeed();
    final isInterviewer = persona == TutorPersona.interviewer;

    if (termId != null) {
      final term = (seed['glossary'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .where((e) => e['id'] == termId)
          .firstOrNull;
      if (term != null) {
        return TutorSuggestionsResponse(
          contextLabel: '关联名词：${term['term']}（${term['chinese_name']}）',
          suggestions: isInterviewer
              ? [
                  '请开始追问我关于 ${term['term']} 的深水区细节',
                  '我来口述 30 秒定义，你帮我挑刺打分',
                  '结合实际大厂项目考我一道变式追问',
                ]
              : [
                  '用大白话和类比再讲一遍 ${term['term']}',
                  '面试官最爱在这个名词上挖什么坑？',
                  '它在真实技术栈里常和哪些组件配合？',
                ],
        );
      }
    }
    if (questionId != null) {
      final fq = await _findQuestion(questionId);
      return TutorSuggestionsResponse(
        contextLabel: '关联面试题：${fq.question['knowledge_tag']} · ${fq.question['interview_freq']}',
        suggestions: isInterviewer
            ? [
                '模拟大厂面试官，对我发起二轮连环追问',
                '帮我演练这道题的 30 秒高分口述模板',
                '换成高并发生产环境该怎么答？',
              ]
            : [
                '为什么我选的选项容易踩坑？',
                '帮我拆解这道题的面试高分答法',
                '这道题背后的底层原理再讲透一点',
              ],
      );
    }
    if (lessonId != null) {
      final fl = await _findLesson(lessonId);
      return TutorSuggestionsResponse(
        contextLabel: '关联微课：${fl.lesson['title']}',
        suggestions: isInterviewer
            ? [
                '围绕《${fl.lesson['title']}》对我做一轮 3 连追问',
                '这节课最容易被面试官问挂的细节是什么？',
                '给我出一道场景系统设计追问题',
              ]
            : (fl.lesson['tutor_quick_prompts'] as List<dynamic>)
                .map((e) => e.toString())
                .toList(),
      );
    }
    return TutorSuggestionsResponse(
      contextLabel: isInterviewer
          ? '大厂 AI Agent 面试官 · 模拟压力追问'
          : 'MomoTalk · AI 随堂助教',
      suggestions: isInterviewer
          ? [
              '模拟字节/阿里 AI Agent 实习一面，问我第一题',
              '针对 RAG 效果调优对我发起三连追问',
              '考考我对 MCP、A2A 和 LangGraph 的理解',
            ]
          : [
              '帮我梳理大厂 AI Agent 实习面试必背清单',
              'KV Cache、GQA 和 PagedAttention 怎么串起来记？',
              '简历上写 Agent 项目，面试官最常深挖哪 5 个点？',
            ],
    );
  }

  Future<TutorChatResponse> chatTutor({
    String? lessonId,
    String? questionId,
    String? termId,
    String? selectedOptionId,
    required TutorPersona persona,
    required String message,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 340));
    final seed = await _ensureSeed();
    final isInterviewer = persona == TutorPersona.interviewer;

    String reply;
    if (termId != null) {
      final term = (seed['glossary'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['id'] == termId);
      reply = isInterviewer
          ? '**【大厂面试官考核 · ${term['term']}】**\n先用 30 秒口述 **${term['term']}（${term['chinese_name']}）** 的核心痛点，再回答这道高频追问：\n> ${term['interview_trap']}\n\n**参考高分锚点**：${term['interview_pitch']}'
          : '**${term['term']}（${term['chinese_name']}）精讲**\n${term['one_liner']}\n\n**30 秒面试标准答法**：\n> ${term['interview_pitch']}\n\n**避坑提示**：${term['interview_trap']}';
    } else if (questionId != null) {
      final fq = await _findQuestion(questionId);
      final q = fq.question;
      reply = isInterviewer
          ? '**【大厂面试官追问 · ${q['knowledge_tag']}】**\n标准口述骨架：\n> ${q['interview_answer']}\n\n**二轮深挖**：${q['follow_up']}'
          : '**原理解析（答案 ${q['correct_option_id']}）**：\n${q['explanation']}\n\n**30 秒面试标准答法**：\n> ${q['interview_answer']}';
    } else {
      reply = isInterviewer
          ? '**【模拟一面 · AI Agent 实习】**\n关于「$message」，请按“指标定位 → 架构改造 → 评测闭环”三步回答：如果你的 RAG + Tool Calling Agent 首字延迟高达 6 秒且偶发工具调用死循环，你会怎么一步步排查并优化？'
          : '关于「$message」：建议重点打通三层——**底层原理（Attention/GQA/GRPO）**、**推理部署（KV Cache/vLLM/Prefix Caching）** 与 **Agent 工程（Context Engineering/LangGraph/MCP/沙箱/Eval）**。随时切换右上角「大厂模拟面试官」实战演练！';
    }

    return TutorChatResponse(
      reply: reply,
      mode: 'fallback',
      persona: persona,
      followUpSuggestions: const ['再深入追问一层', '给我 30 秒口述速记版', '举一个真实大厂落地案例'],
    );
  }
}
