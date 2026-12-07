enum ApiMode { mock, live }

enum TutorPersona { tutor, interviewer }

class HealthResponse {
  final String status;
  final String database;
  final String tutorMode;
  final String? llmModel;
  final String version;

  const HealthResponse({
    required this.status,
    required this.database,
    required this.tutorMode,
    required this.version,
    this.llmModel,
  });

  factory HealthResponse.fromJson(Map<String, dynamic> j) => HealthResponse(
        status: j['status'] as String? ?? 'ok',
        database: j['database'] as String? ?? 'connected',
        tutorMode: j['tutor_mode'] as String? ?? 'fallback',
        llmModel: j['llm_model'] as String?,
        version: j['version'] as String? ?? '2.0.0',
      );
}

class UserProfile {
  final String id;
  final String nickname;
  final String? email;
  final bool isGuest;
  final int xp;
  final int streakDays;
  final int dailyGoalTarget;
  final String createdAt;

  const UserProfile({
    required this.id,
    required this.nickname,
    required this.isGuest,
    required this.xp,
    required this.streakDays,
    required this.dailyGoalTarget,
    required this.createdAt,
    this.email,
  });

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: j['id'] as String,
        nickname: j['nickname'] as String? ?? 'AI 探索者',
        email: j['email'] as String?,
        isGuest: j['is_guest'] as bool? ?? true,
        xp: (j['xp'] as num?)?.toInt() ?? 0,
        streakDays: (j['streak_days'] as num?)?.toInt() ?? 0,
        dailyGoalTarget: (j['daily_goal_target'] as num?)?.toInt() ?? 2,
        createdAt: j['created_at'] as String? ?? '',
      );
}

class AuthResponse {
  final String accessToken;
  final UserProfile user;

  const AuthResponse({required this.accessToken, required this.user});

  factory AuthResponse.fromJson(Map<String, dynamic> j) => AuthResponse(
        accessToken: j['access_token'] as String,
        user: UserProfile.fromJson(j['user'] as Map<String, dynamic>),
      );
}

class TrackMastery {
  final String trackId;
  final String title;
  final int completedLessons;
  final int totalLessons;
  final double accuracyRate;

  const TrackMastery({
    required this.trackId,
    required this.title,
    required this.completedLessons,
    required this.totalLessons,
    required this.accuracyRate,
  });

  factory TrackMastery.fromJson(Map<String, dynamic> j) => TrackMastery(
        trackId: j['track_id'] as String,
        title: j['title'] as String,
        completedLessons: (j['completed_lessons'] as num?)?.toInt() ?? 0,
        totalLessons: (j['total_lessons'] as num?)?.toInt() ?? 0,
        accuracyRate: (j['accuracy_rate'] as num?)?.toDouble() ?? 0,
      );
}

class UserSummary {
  final UserProfile user;
  final int dailyGoalDone;
  final int dailyGoalTarget;
  final int completedLessonsCount;
  final int totalLessonsCount;
  final int totalQuestionsAnswered;
  final double overallAccuracy;
  final int unresolvedMistakesCount;
  final int masteredTermsCount;
  final int totalTermsCount;
  final String? nextRecommendedLessonId;
  final List<TrackMastery> trackMastery;

  const UserSummary({
    required this.user,
    required this.dailyGoalDone,
    required this.dailyGoalTarget,
    required this.completedLessonsCount,
    required this.totalLessonsCount,
    required this.totalQuestionsAnswered,
    required this.overallAccuracy,
    required this.unresolvedMistakesCount,
    required this.masteredTermsCount,
    required this.totalTermsCount,
    required this.trackMastery,
    this.nextRecommendedLessonId,
  });

  UserSummary copyWith({int? masteredTermsCount}) => UserSummary(
        user: user,
        dailyGoalDone: dailyGoalDone,
        dailyGoalTarget: dailyGoalTarget,
        completedLessonsCount: completedLessonsCount,
        totalLessonsCount: totalLessonsCount,
        totalQuestionsAnswered: totalQuestionsAnswered,
        overallAccuracy: overallAccuracy,
        unresolvedMistakesCount: unresolvedMistakesCount,
        masteredTermsCount: masteredTermsCount ?? this.masteredTermsCount,
        totalTermsCount: totalTermsCount,
        nextRecommendedLessonId: nextRecommendedLessonId,
        trackMastery: trackMastery,
      );

  factory UserSummary.fromJson(Map<String, dynamic> j) => UserSummary(
        user: UserProfile.fromJson(j['user'] as Map<String, dynamic>),
        dailyGoalDone: (j['daily_goal_done'] as num?)?.toInt() ?? 0,
        dailyGoalTarget: (j['daily_goal_target'] as num?)?.toInt() ?? 2,
        completedLessonsCount: (j['completed_lessons_count'] as num?)?.toInt() ?? 0,
        totalLessonsCount: (j['total_lessons_count'] as num?)?.toInt() ?? 16,
        totalQuestionsAnswered: (j['total_questions_answered'] as num?)?.toInt() ?? 0,
        overallAccuracy: (j['overall_accuracy'] as num?)?.toDouble() ?? 0,
        unresolvedMistakesCount: (j['unresolved_mistakes_count'] as num?)?.toInt() ?? 0,
        masteredTermsCount: (j['mastered_terms_count'] as num?)?.toInt() ?? 0,
        totalTermsCount: (j['total_terms_count'] as num?)?.toInt() ?? 66,
        nextRecommendedLessonId: j['next_recommended_lesson_id'] as String?,
        trackMastery: (j['track_mastery'] as List<dynamic>? ?? [])
            .map((e) => TrackMastery.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class LessonSummary {
  final String id;
  final String trackId;
  final int order;
  final String title;
  final String subtitle;
  final int estimatedMinutes;
  final int xpReward;
  final int questionCount;
  final String status;
  final int? bestScore;

  const LessonSummary({
    required this.id,
    required this.trackId,
    required this.order,
    required this.title,
    required this.subtitle,
    required this.estimatedMinutes,
    required this.xpReward,
    required this.questionCount,
    required this.status,
    this.bestScore,
  });

  factory LessonSummary.fromJson(Map<String, dynamic> j) => LessonSummary(
        id: j['id'] as String,
        trackId: j['track_id'] as String,
        order: (j['order'] as num).toInt(),
        title: j['title'] as String,
        subtitle: j['subtitle'] as String,
        estimatedMinutes: (j['estimated_minutes'] as num).toInt(),
        xpReward: (j['xp_reward'] as num).toInt(),
        questionCount: (j['question_count'] as num).toInt(),
        status: j['status'] as String? ?? 'available',
        bestScore: (j['best_score'] as num?)?.toInt(),
      );
}

class TrackItem {
  final String id;
  final int order;
  final String title;
  final String subtitle;
  final String level;
  final String roleFocus;
  final String accentColor;
  final String icon;
  final int completedCount;
  final int totalCount;
  final List<LessonSummary> lessons;

  const TrackItem({
    required this.id,
    required this.order,
    required this.title,
    required this.subtitle,
    required this.level,
    required this.roleFocus,
    required this.accentColor,
    required this.icon,
    required this.completedCount,
    required this.totalCount,
    required this.lessons,
  });

  factory TrackItem.fromJson(Map<String, dynamic> j) => TrackItem(
        id: j['id'] as String,
        order: (j['order'] as num).toInt(),
        title: j['title'] as String,
        subtitle: j['subtitle'] as String,
        level: j['level'] as String? ?? '面试高频',
        roleFocus: j['role_focus'] as String? ?? 'Agent工程',
        accentColor: j['accent_color'] as String? ?? '#128AFA',
        icon: j['icon'] as String? ?? 'sparkles',
        completedCount: (j['completed_count'] as num?)?.toInt() ?? 0,
        totalCount: (j['total_count'] as num?)?.toInt() ?? 0,
        lessons: (j['lessons'] as List<dynamic>? ?? [])
            .map((e) => LessonSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class LessonCardModel {
  final String id;
  final String type;
  final String badge;
  final String title;
  final String body;
  final String? highlight;
  final String? codeLabel;
  final String? codeContent;
  final String? leftTitle;
  final String? leftText;
  final String? rightTitle;
  final String? rightText;
  final List<String> bullets;

  const LessonCardModel({
    required this.id,
    required this.type,
    required this.badge,
    required this.title,
    required this.body,
    this.highlight,
    this.codeLabel,
    this.codeContent,
    this.leftTitle,
    this.leftText,
    this.rightTitle,
    this.rightText,
    this.bullets = const [],
  });

  factory LessonCardModel.fromJson(Map<String, dynamic> j) {
    final cb = j['code_block'] as Map<String, dynamic>?;
    final cmp = j['comparison'] as Map<String, dynamic>?;
    return LessonCardModel(
      id: j['id'] as String,
      type: j['type'] as String? ?? 'concept',
      badge: j['badge'] as String? ?? '核心直觉',
      title: j['title'] as String,
      body: j['body'] as String,
      highlight: j['highlight'] as String?,
      codeLabel: cb?['label'] as String?,
      codeContent: cb?['content'] as String?,
      leftTitle: cmp?['left_title'] as String?,
      leftText: cmp?['left_text'] as String?,
      rightTitle: cmp?['right_title'] as String?,
      rightText: cmp?['right_text'] as String?,
      bullets: (j['bullets'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
    );
  }
}

class LessonDetail {
  final String id;
  final String trackId;
  final String trackTitle;
  final String title;
  final String subtitle;
  final int estimatedMinutes;
  final int xpReward;
  final String status;
  final List<LessonCardModel> cards;
  final int questionCount;
  final List<String> tutorQuickPrompts;

  const LessonDetail({
    required this.id,
    required this.trackId,
    required this.trackTitle,
    required this.title,
    required this.subtitle,
    required this.estimatedMinutes,
    required this.xpReward,
    required this.status,
    required this.cards,
    required this.questionCount,
    required this.tutorQuickPrompts,
  });

  factory LessonDetail.fromJson(Map<String, dynamic> j) => LessonDetail(
        id: j['id'] as String,
        trackId: j['track_id'] as String,
        trackTitle: j['track_title'] as String,
        title: j['title'] as String,
        subtitle: j['subtitle'] as String,
        estimatedMinutes: (j['estimated_minutes'] as num).toInt(),
        xpReward: (j['xp_reward'] as num).toInt(),
        status: j['status'] as String? ?? 'available',
        cards: (j['cards'] as List<dynamic>? ?? [])
            .map((e) => LessonCardModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        questionCount: (j['question_count'] as num).toInt(),
        tutorQuickPrompts: (j['tutor_quick_prompts'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
}

class QuizOption {
  final String id;
  final String label;
  final String text;

  const QuizOption({required this.id, required this.label, required this.text});

  factory QuizOption.fromJson(Map<String, dynamic> j) => QuizOption(
        id: j['id'] as String,
        label: j['label'] as String,
        text: j['text'] as String,
      );
}

class QuizQuestion {
  final String id;
  final String lessonId;
  final String type;
  final String difficulty;
  final String interviewFreq;
  final String roleTag;
  final String prompt;
  final String? contextSnippet;
  final List<QuizOption> options;
  final String knowledgeTag;
  final List<String> relatedTerms;

  const QuizQuestion({
    required this.id,
    required this.lessonId,
    required this.type,
    required this.difficulty,
    required this.interviewFreq,
    required this.roleTag,
    required this.prompt,
    required this.options,
    required this.knowledgeTag,
    this.contextSnippet,
    this.relatedTerms = const [],
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> j) => QuizQuestion(
        id: j['id'] as String,
        lessonId: j['lesson_id'] as String? ?? '',
        type: j['type'] as String? ?? 'single_choice',
        difficulty: j['difficulty'] as String? ?? '进阶',
        interviewFreq: j['interview_freq'] as String? ?? '高频',
        roleTag: j['role_tag'] as String? ?? 'Agent工程',
        prompt: j['prompt'] as String,
        contextSnippet: j['context_snippet'] as String?,
        options: (j['options'] as List<dynamic>? ?? [])
            .map((e) => QuizOption.fromJson(e as Map<String, dynamic>))
            .toList(),
        knowledgeTag: j['knowledge_tag'] as String? ?? '',
        relatedTerms: (j['related_terms'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
}

class QuizListResponse {
  final String lessonId;
  final String lessonTitle;
  final List<QuizQuestion> questions;

  const QuizListResponse({
    required this.lessonId,
    required this.lessonTitle,
    required this.questions,
  });

  factory QuizListResponse.fromJson(Map<String, dynamic> j) => QuizListResponse(
        lessonId: j['lesson_id'] as String? ?? '',
        lessonTitle: j['lesson_title'] as String? ?? '面试刷题',
        questions: (j['questions'] as List<dynamic>? ?? [])
            .map((e) => QuizQuestion.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class QuizQuestionResult {
  final String questionId;
  final String selectedOptionId;
  final String correctOptionId;
  final bool isCorrect;
  final String explanation;
  final String? wrongHint;
  final String? interviewAnswer;
  final String? followUp;

  const QuizQuestionResult({
    required this.questionId,
    required this.selectedOptionId,
    required this.correctOptionId,
    required this.isCorrect,
    required this.explanation,
    this.wrongHint,
    this.interviewAnswer,
    this.followUp,
  });

  factory QuizQuestionResult.fromJson(Map<String, dynamic> j) => QuizQuestionResult(
        questionId: j['question_id'] as String,
        selectedOptionId: j['selected_option_id'] as String,
        correctOptionId: j['correct_option_id'] as String,
        isCorrect: j['is_correct'] as bool,
        explanation: j['explanation'] as String,
        wrongHint: j['wrong_hint'] as String?,
        interviewAnswer: j['interview_answer'] as String?,
        followUp: j['follow_up'] as String?,
      );
}

class QuizSubmitResponse {
  final int correctCount;
  final int totalCount;
  final int scorePercent;
  final int xpAwarded;
  final int totalXp;
  final int streakDays;
  final bool lessonCompleted;
  final List<QuizQuestionResult> results;

  const QuizSubmitResponse({
    required this.correctCount,
    required this.totalCount,
    required this.scorePercent,
    required this.xpAwarded,
    required this.totalXp,
    required this.streakDays,
    required this.lessonCompleted,
    required this.results,
  });

  factory QuizSubmitResponse.fromJson(Map<String, dynamic> j) => QuizSubmitResponse(
        correctCount: (j['correct_count'] as num).toInt(),
        totalCount: (j['total_count'] as num).toInt(),
        scorePercent: (j['score_percent'] as num).toInt(),
        xpAwarded: (j['xp_awarded'] as num).toInt(),
        totalXp: (j['total_xp'] as num).toInt(),
        streakDays: (j['streak_days'] as num).toInt(),
        lessonCompleted: j['lesson_completed'] as bool? ?? false,
        results: (j['results'] as List<dynamic>? ?? [])
            .map((e) => QuizQuestionResult.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class GlossaryTerm {
  final String id;
  final String term;
  final String chineseName;
  final String category;
  final String hotLevel;
  final String oneLiner;
  final String interviewPitch;
  final String interviewTrap;
  final bool mastered;

  const GlossaryTerm({
    required this.id,
    required this.term,
    required this.chineseName,
    required this.category,
    required this.hotLevel,
    required this.oneLiner,
    required this.interviewPitch,
    required this.interviewTrap,
    required this.mastered,
  });

  GlossaryTerm copyWith({bool? mastered}) => GlossaryTerm(
        id: id,
        term: term,
        chineseName: chineseName,
        category: category,
        hotLevel: hotLevel,
        oneLiner: oneLiner,
        interviewPitch: interviewPitch,
        interviewTrap: interviewTrap,
        mastered: mastered ?? this.mastered,
      );

  factory GlossaryTerm.fromJson(Map<String, dynamic> j) => GlossaryTerm(
        id: j['id'] as String,
        term: j['term'] as String,
        chineseName: j['chinese_name'] as String,
        category: j['category'] as String,
        hotLevel: j['hot_level'] as String? ?? '高频',
        oneLiner: j['one_liner'] as String,
        interviewPitch: j['interview_pitch'] as String,
        interviewTrap: j['interview_trap'] as String,
        mastered: j['mastered'] as bool? ?? false,
      );
}

class MistakeItem {
  final QuizQuestion question;
  final String lessonTitle;
  final String lastSelectedOptionId;
  final String correctOptionId;
  final String explanation;
  final String? interviewAnswer;
  final String? followUp;
  final int wrongCount;
  final String updatedAt;

  const MistakeItem({
    required this.question,
    required this.lessonTitle,
    required this.lastSelectedOptionId,
    required this.correctOptionId,
    required this.explanation,
    required this.wrongCount,
    required this.updatedAt,
    this.interviewAnswer,
    this.followUp,
  });

  factory MistakeItem.fromJson(Map<String, dynamic> j) => MistakeItem(
        question: QuizQuestion.fromJson(j['question'] as Map<String, dynamic>),
        lessonTitle: j['lesson_title'] as String? ?? '',
        lastSelectedOptionId: j['last_selected_option_id'] as String,
        correctOptionId: j['correct_option_id'] as String,
        explanation: j['explanation'] as String,
        interviewAnswer: j['interview_answer'] as String?,
        followUp: j['follow_up'] as String?,
        wrongCount: (j['wrong_count'] as num?)?.toInt() ?? 1,
        updatedAt: j['updated_at'] as String? ?? '',
      );
}

class TutorSuggestionsResponse {
  final String contextLabel;
  final List<String> suggestions;

  const TutorSuggestionsResponse({
    required this.contextLabel,
    required this.suggestions,
  });

  factory TutorSuggestionsResponse.fromJson(Map<String, dynamic> j) =>
      TutorSuggestionsResponse(
        contextLabel: j['context_label'] as String? ?? 'MomoTalk AI 助教',
        suggestions: (j['suggestions'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
}

class TutorChatResponse {
  final String reply;
  final String mode;
  final TutorPersona persona;
  final List<String> followUpSuggestions;

  const TutorChatResponse({
    required this.reply,
    required this.mode,
    required this.persona,
    required this.followUpSuggestions,
  });

  factory TutorChatResponse.fromJson(Map<String, dynamic> j) => TutorChatResponse(
        reply: j['reply'] as String,
        mode: j['mode'] as String? ?? 'fallback',
        persona: (j['persona'] as String?) == 'interviewer'
            ? TutorPersona.interviewer
            : TutorPersona.tutor,
        followUpSuggestions: (j['follow_up_suggestions'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
}
