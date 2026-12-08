import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_quiz_option.dart';
import '../widgets/ba_speak_button.dart';
import '../widgets/momo_tutor_sheet.dart';

class QuizScreen extends ConsumerStatefulWidget {
  final String mode; // lesson | daily_sprint | mistake_review | role_drill
  final String? lessonId;
  final String? trackId;
  final String? roleTag;
  final String? freq;
  final String? gachaCardId;

  const QuizScreen({
    super.key,
    required this.mode,
    this.lessonId,
    this.trackId,
    this.roleTag,
    this.freq,
    this.gachaCardId,
  });

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  String _title = '随堂面试测验';
  List<QuizQuestion> _questions = const [];
  int _index = 0;
  final Map<String, String> _selections = {};
  final Map<String, QuizQuestionResult> _checked = {};
  bool _loading = true;
  bool _checking = false;
  bool _submitting = false;
  bool _autoAdvancing = false;
  String _syncStatus = 'idle'; // idle | syncing | synced | error
  String? _syncError;
  List<Map<String, String>> _lastSubmittedAnswers = const [];
  Timer? _autoNextTimer;
  QuizSubmitResponse? _submission;
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _autoNextTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _autoNextTimer?.cancel();
    final repo = ref.read(apiRepositoryProvider);

    // 0ms fast paths using already-loaded mistakes or prefetched/cached lesson quizzes
    if (widget.mode == 'mistake_review') {
      final cachedMistakes = ref.read(appControllerProvider).mistakes;
      if (cachedMistakes.isNotEmpty) {
        setState(() {
          _loading = false;
          _autoAdvancing = false;
          _submission = null;
          _syncStatus = 'idle';
          _syncError = null;
          _selections.clear();
          _checked.clear();
          _index = 0;
          _title = '错题针对性重练';
          _questions = cachedMistakes.map((m) => m.question).toList();
        });
        return;
      }
    } else if (widget.mode == 'lesson' && widget.lessonId != null) {
      final cachedQuiz = repo.getCachedLessonQuizSync(widget.lessonId!);
      if (cachedQuiz != null) {
        setState(() {
          _loading = false;
          _autoAdvancing = false;
          _submission = null;
          _syncStatus = 'idle';
          _syncError = null;
          _selections.clear();
          _checked.clear();
          _index = 0;
          _title = cachedQuiz.lessonTitle;
          _questions = cachedQuiz.questions;
        });
        return;
      }
    } else {
      final sprintCount = ref.read(settingsProvider).sprintCount;
      final mistakeIds = ref
          .read(appControllerProvider)
          .mistakes
          .map((m) => m.question.id)
          .toSet();
      final fastSprint = repo.tryGetFastSprintSync(
        count: sprintCount,
        trackId: widget.trackId,
        roleTag: widget.roleTag,
        freq: widget.freq,
        unresolvedMistakeIds: mistakeIds,
      );
      if (fastSprint != null) {
        setState(() {
          _loading = false;
          _autoAdvancing = false;
          _submission = null;
          _syncStatus = 'idle';
          _syncError = null;
          _selections.clear();
          _checked.clear();
          _index = 0;
          _title = fastSprint.lessonTitle;
          _questions = fastSprint.questions;
        });
        return;
      }
    }

    setState(() {
      _loading = true;
      _autoAdvancing = false;
      _submission = null;
      _syncStatus = 'idle';
      _syncError = null;
      _selections.clear();
      _checked.clear();
      _index = 0;
    });
    try {
      if (widget.mode == 'mistake_review') {
        final list = await repo.getMistakes();
        if (mounted) {
          setState(() {
            _title = '错题针对性重练';
            _questions = list.map((m) => m.question).toList();
          });
        }
      } else if (widget.mode == 'lesson' && widget.lessonId != null) {
        final res = await repo.getLessonQuiz(widget.lessonId!);
        if (mounted) {
          setState(() {
            _title = res.lessonTitle;
            _questions = res.questions;
          });
        }
      } else {
        final sprintCount = ref.read(settingsProvider).sprintCount;
        final res = await repo.getDailySprint(
          count: sprintCount,
          trackId: widget.trackId,
          roleTag: widget.roleTag,
          freq: widget.freq,
        );
        if (mounted) {
          setState(() {
            _title = res.lessonTitle;
            _questions = res.questions;
          });
        }
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _applyCheckResult(QuizQuestion q, QuizQuestionResult res) {
    final shouldAutoNext = res.isCorrect &&
        ref.read(settingsProvider).autoNextOnCorrect &&
        _index < _questions.length - 1;
    setState(() {
      _checked[q.id] = res;
      _autoAdvancing = shouldAutoNext;
    });
    if (res.isCorrect) {
      BaHaptics.quizCorrect();
    } else {
      BaHaptics.quizWrong();
    }
    if (shouldAutoNext) {
      _autoNextTimer?.cancel();
      _autoNextTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted && _autoAdvancing) {
          _nextOrSubmit();
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: BaHaptics.reducedMotion
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _instantCheck() async {
    final q = _questions[_index];
    final sel = _selections[q.id];
    if (sel == null || _checking) return;

    final repo = ref.read(apiRepositoryProvider);
    // 0ms synchronous grading path (zero network spinner, zero RTT!)
    final syncRes = repo.tryCheckQuestionSync(
      questionId: q.id,
      selectedOptionId: sel,
      question: q,
    );
    if (syncRes != null) {
      _applyCheckResult(q, syncRes);
      return;
    }

    setState(() => _checking = true);
    try {
      final res = await repo.checkQuestion(
        questionId: q.id,
        selectedOptionId: sel,
        question: q,
      );
      if (!mounted) return;
      _applyCheckResult(q, res);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _syncSubmissionToCloud(List<Map<String, String>> answers) async {
    final repo = ref.read(apiRepositoryProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final sprintCount = ref.read(settingsProvider).sprintCount;
    if (mounted) {
      setState(() {
        _syncStatus = 'syncing';
        _syncError = null;
      });
    }
    try {
      final realRes = await repo.submitQuiz(
        lessonId: widget.mode == 'lesson' ? widget.lessonId : null,
        mode: widget.mode,
        answers: answers,
      );
      if (mounted) {
        setState(() {
          _submission = realRes;
          _syncStatus = 'synced';
        });
      }
      unawaited(controller.refreshProgress());
      if (widget.mode == 'daily_sprint') {
        unawaited(repo.prefetchDefaultSprint(sprintCount));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _syncStatus = 'error';
          _syncError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _nextOrSubmit() async {
    _autoNextTimer?.cancel();
    if (_index < _questions.length - 1) {
      setState(() {
        _autoAdvancing = false;
        _index++;
      });
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
      return;
    }

    final answers = _questions
        .map((q) => {
              'question_id': q.id,
              'selected_option_id': _selections[q.id] ?? '',
            })
        .toList();
    _lastSubmittedAnswers = answers;

    // If every question is already graded locally, show the summary screen in 0ms
    // and sync the authoritative submission + XP/mistakes to cloud in the background.
    final allChecked = _questions.every((q) => _checked.containsKey(q.id));
    if (allChecked) {
      final results = _questions.map((q) => _checked[q.id]!).toList();
      final total = results.length;
      final correctCount = results.where((r) => r.isCorrect).length;
      final scorePercent =
          total > 0 ? ((200 * correctCount + total) ~/ (2 * total)) : 0;
      final summary = ref.read(appControllerProvider).summary;
      final curStreak = summary?.user.streakDays ?? 1;
      final curXp = summary?.user.xp ?? 0;
      final estXp = correctCount * 15;
      final optimistic = QuizSubmitResponse(
        correctCount: correctCount,
        totalCount: total,
        scorePercent: scorePercent,
        xpAwarded: estXp,
        totalXp: curXp + estXp,
        streakDays: curStreak > 0 ? curStreak : 1,
        lessonCompleted: widget.mode == 'lesson' && scorePercent >= 60,
        results: results,
      );
      BaHaptics.celebrate();
      unawaited(
        ref.read(gachaProvider.notifier).grantStudyReward(60 + correctCount * 15),
      );
      unawaited(
        ref.read(gachaProvider.notifier).completeQuizByContext(
              gachaCardId: widget.gachaCardId,
              lessonId: widget.lessonId,
              trackId: widget.trackId,
              roleTag: widget.roleTag,
              freq: widget.freq,
            ),
      );
      setState(() {
        _autoAdvancing = false;
        _submission = optimistic;
      });
      unawaited(_syncSubmissionToCloud(answers));
      return;
    }

    setState(() {
      _autoAdvancing = false;
      _submitting = true;
    });
    try {
      final res = await ref.read(apiRepositoryProvider).submitQuiz(
            lessonId: widget.mode == 'lesson' ? widget.lessonId : null,
            mode: widget.mode,
            answers: answers,
          );
      unawaited(ref.read(appControllerProvider.notifier).refreshProgress());
      if (!mounted) return;
      BaHaptics.celebrate();
      setState(() {
        _submission = res;
        _syncStatus = 'synced';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: BaColors.bgCanvas,
        body: Center(child: CircularProgressIndicator(color: BaColors.brandPrimary)),
      );
    }

    if (_questions.isEmpty) {
      return Scaffold(
        backgroundColor: BaColors.bgCanvas,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '当前筛选下暂无可练习的题目',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: BaColors.inkPrimary),
              ),
              const SizedBox(height: 14),
              BaTactileButton(
                label: '返回',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      );
    }

    if (_submission != null) {
      return _buildSummaryScreen(context, _submission!);
    }

    final settings = ref.watch(settingsProvider);
    final q = _questions[_index];
    final sel = _selections[q.id];
    final check = _checked[q.id];
    final isLast = _index == _questions.length - 1;
    final progress = (_index + (check != null ? 1 : 0.35)) / _questions.length;
    final isMust = q.interviewFreq == '必考';
    final typeLabel = switch (q.type) {
      'true_false' => '面试判断',
      'scenario' => '大厂场景题',
      _ => '面试单选',
    };

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                // Top Progress Bar (opaque surface prevents scrolled cards bleeding underneath)
                Container(
                  color: BaColors.bgCanvas,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  child: Row(
                    children: [
                      BaSpringTap(
                        scaleTo: 0.92,
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: BaColors.bgSurface,
                            shape: BoxShape.circle,
                            border: Border.all(color: BaColors.borderSky, width: 1.5),
                          ),
                          child: const Icon(Icons.chevron_left_rounded,
                              color: BaColors.inkPrimary, size: 24),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: BaColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            BaAnimatedProgressBar(
                              progress: progress,
                              height: 7,
                              trackColor: BaColors.bgSurface,
                              fillColor: BaColors.brandPrimary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_index + 1}/${_questions.length}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: BaColors.brandPrimary,
                          fontFeatures: BaColors.tabular,
                        ),
                      ),
                    ],
                  ),
                ),

                // Question Body with Directional Slide (ClipRect ensures clean separation from header)
                Expanded(
                  child: ClipRect(
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(settings.readingTextScale),
                      ),
                      child: SingleChildScrollView(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            switchInCurve: Curves.easeOutCubic,
                            layoutBuilder: (currentChild, previousChildren) => Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                ...previousChildren,
                                if (currentChild != null) currentChild,
                              ],
                            ),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.08, 0),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: Column(
                            key: ValueKey(q.id),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _Badge(
                                    text: q.interviewFreq,
                                    bg: isMust
                                        ? BaColors.sparkYellowSoft
                                        : BaColors.brandSoft,
                                    border: isMust
                                        ? BaColors.sparkYellowBorder
                                        : BaColors.borderSky,
                                    fg: isMust
                                        ? BaColors.sparkYellowInk
                                        : BaColors.brandPrimary,
                                  ),
                                  _Badge(
                                    text: q.roleTag,
                                    bg: BaColors.bgSurface,
                                    border: BaColors.borderSky,
                                    fg: BaColors.brandPrimary,
                                  ),
                                  _Badge(
                                    text: typeLabel,
                                    bg: BaColors.bgSurface,
                                    border: BaColors.borderSubtle,
                                    fg: BaColors.inkSecondary,
                                  ),
                                  Text(
                                    q.knowledgeTag,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: BaColors.inkTertiary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              BaRichText(
                                text: q.prompt,
                                style: const TextStyle(
                                  fontSize: 19,
                                  height: 1.5,
                                  fontWeight: FontWeight.w900,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                              if (q.contextSnippet != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: BaColors.bgCode,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    q.contextSnippet!,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 13,
                                      height: 1.55,
                                      color: BaColors.inkCode,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              for (int i = 0; i < q.options.length; i++) ...[
                                if (i > 0) const SizedBox(height: 11),
                                BaQuizOptionCard(
                                  option: q.options[i],
                                  disabled: check != null,
                                  state: _optionState(q.options[i].id, sel, check),
                                  onSelect: () =>
                                      setState(() => _selections[q.id] = q.options[i].id),
                                )
                                    .animate(key: ValueKey('${q.id}_${q.options[i].id}'))
                                    .fadeIn(delay: (38 * i).ms, duration: 220.ms)
                                    .slideX(begin: 0.05, end: 0, curve: Curves.easeOutCubic),
                              ],
                            ],
                          ),
                        ),
                        ),

                        // Instant Check Feedback Panel
                        if (check != null) ...[
                          const SizedBox(height: 18),
                          _buildFeedbackCard(context, q, check)
                              .animate()
                              .fadeIn(duration: 240.ms)
                              .slideY(begin: 0.1, end: 0, curve: Curves.easeOutBack),
                        ] else ...[
                          const SizedBox(height: 18),
                          Center(
                            child: GestureDetector(
                              onTap: () => showMomoTutorSheet(
                                context,
                                lessonId: q.lessonId,
                                questionId: q.id,
                                selectedOptionId: sel,
                                contextTitle: '解题思路提示 · ${q.knowledgeTag}',
                                initialPersona: TutorPersona.tutor,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 9),
                                decoration: BoxDecoration(
                                  color: BaColors.momoPinkSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: BaColors.momoPinkBorder),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.favorite_rounded,
                                        size: 14, color: BaColors.momoPinkDepth),
                                    SizedBox(width: 6),
                                    Text(
                                      '有点犹豫？先让 MomoTalk 助教给点思路提示',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: BaColors.momoPinkDepth,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                ),
                ),

                // Bottom Action Footer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: const BoxDecoration(
                    color: BaColors.bgSurface,
                    border: Border(top: BorderSide(color: BaColors.borderSky)),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: check == null
                        ? BaTactileButton(
                            label: '检查答案并查看面试解析',
                            loading: _checking,
                            onPressed: sel == null ? null : _instantCheck,
                          )
                        : BaTactileButton(
                            label: isLast ? '完成本轮并结算 XP' : '下一题',
                            variant: isLast
                                ? BaButtonVariant.success
                                : BaButtonVariant.primary,
                            icon: isLast ? null : Icons.arrow_forward_rounded,
                            loading: _submitting,
                            onPressed: _nextOrSubmit,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  BaOptionState _optionState(
    String optId,
    String? sel,
    QuizQuestionResult? check,
  ) {
    if (check != null) {
      if (optId == check.correctOptionId) return BaOptionState.correct;
      if (optId == check.selectedOptionId && !check.isCorrect) {
        return BaOptionState.wrong;
      }
      return BaOptionState.dimmed;
    }
    if (sel == optId) return BaOptionState.selected;
    return BaOptionState.idle;
  }

  Widget _buildFeedbackCard(
    BuildContext context,
    QuizQuestion q,
    QuizQuestionResult check,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BaColors.bgSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: check.isCorrect ? BaColors.correctBorder : BaColors.wrongBorder,
          width: 1.5,
        ),
        boxShadow: BaColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                check.isCorrect
                    ? Icons.check_circle_rounded
                    : Icons.cancel_rounded,
                size: 21,
                color: check.isCorrect ? BaColors.correct : BaColors.wrong,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  check.isCorrect
                      ? (_autoAdvancing
                          ? '回答正确！1.2 秒后自动切下一题…'
                          : '回答正确！拿下这道大厂考点')
                      : '正确答案是 ${check.correctOptionId}，看看坑在哪',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: check.isCorrect ? BaColors.correct : BaColors.wrong,
                  ),
                ),
              ),
            ],
          ),
          if (check.wrongHint != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BaColors.wrongSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BaColors.wrongBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '为什么 ${check.selectedOptionId} 不准确？',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: BaColors.wrong,
                    ),
                  ),
                  const SizedBox(height: 3),
                  BaRichText(
                    text: check.wrongHint!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          BaRichText(
            text: check.explanation,
            style: const TextStyle(
              fontSize: 14,
              height: 1.55,
              color: BaColors.inkSecondary,
            ),
          ),
          if (check.interviewAnswer != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: BaColors.brandSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BaColors.borderSky),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '30 秒大厂面试标准答法',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: BaColors.brandPrimary,
                          ),
                        ),
                      ),
                      BaSpeakButton(
                        id: 'quiz_ans_${q.id}',
                        compact: true,
                        label: '听答法',
                        text: check.interviewAnswer!,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  BaRichText(
                    text: check.interviewAnswer!,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.55,
                      fontWeight: FontWeight.w600,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (check.followUp != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: BaColors.sparkYellowSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BaColors.sparkYellowBorder, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.help_outline_rounded,
                          size: 14, color: BaColors.sparkYellowInk),
                      SizedBox(width: 5),
                      Text(
                        '面试官常见二轮追问',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: BaColors.sparkYellowInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  BaRichText(
                    text: check.followUp!,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              GestureDetector(
                onTap: () => showMomoTutorSheet(
                  context,
                  lessonId: q.lessonId,
                  questionId: q.id,
                  selectedOptionId: check.selectedOptionId,
                  contextTitle: '题目精讲 · ${q.knowledgeTag}',
                  initialPersona: TutorPersona.tutor,
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: BaColors.momoPinkSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: BaColors.momoPinkBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.favorite_rounded,
                          size: 14, color: BaColors.momoPinkDepth),
                      SizedBox(width: 6),
                      Text(
                        '助教讲透',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: BaColors.momoPinkDepth,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => showMomoTutorSheet(
                  context,
                  lessonId: q.lessonId,
                  questionId: q.id,
                  selectedOptionId: check.selectedOptionId,
                  contextTitle: '二轮压力追问 · ${q.knowledgeTag}',
                  initialPersona: TutorPersona.interviewer,
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(
                    color: BaColors.brandSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: BaColors.borderSky),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.work_rounded,
                          size: 14, color: BaColors.brandPrimary),
                      SizedBox(width: 6),
                      Text(
                        '模拟面试官追问',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: BaColors.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryScreen(BuildContext context, QuizSubmitResponse sub) {
    final passed = sub.scorePercent >= 60;
    final wrongCount = sub.totalCount - sub.correctCount;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
                    children: [
                      Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: BaColors.bgSurface,
                              borderRadius: BorderRadius.circular(26),
                              border:
                                  Border.all(color: BaColors.borderSky, width: 1.5),
                              boxShadow: BaColors.cardShadow,
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 66,
                                  height: 66,
                                  decoration: BoxDecoration(
                                    color: passed
                                        ? BaColors.correctSoft
                                        : BaColors.sparkYellowSoft,
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Icon(
                                    Icons.emoji_events_rounded,
                                    size: 36,
                                    color: passed
                                        ? BaColors.correct
                                        : BaColors.sparkYellowInk,
                                  ),
                                )
                                    .animate()
                                    .scale(
                                      begin: const Offset(0.5, 0.5),
                                      duration: 420.ms,
                                      curve: Curves.elasticOut,
                                    ),
                                const SizedBox(height: 12),
                                Text(
                                  sub.scorePercent == 100
                                      ? '全对通关！大厂一面稳了'
                                      : passed
                                          ? '测验通关！核心考点掌握扎实'
                                          : '本轮已结算，错题已自动入库',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: BaColors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '答对 ${sub.correctCount} / ${sub.totalCount} 题 · 正确率 ${sub.scorePercent}%',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: BaColors.inkSecondary,
                                    fontFeatures: BaColors.tabular,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 10,
                                  children: [
                                    TweenAnimationBuilder<int>(
                                      tween: IntTween(begin: 0, end: sub.xpAwarded),
                                      duration: const Duration(milliseconds: 650),
                                      builder: (_, val, __) => _Badge(
                                        icon: Icons.emoji_events_rounded,
                                        text: '+$val XP',
                                        bg: BaColors.brandSoft,
                                        border: BaColors.borderSky,
                                        fg: BaColors.brandPrimary,
                                      ),
                                    ),
                                    _Badge(
                                      icon: Icons.local_fire_department_rounded,
                                      text: '连胜 ${sub.streakDays} 天',
                                      bg: BaColors.sparkYellowSoft,
                                      border: BaColors.sparkYellowBorder,
                                      fg: BaColors.sparkYellowInk,
                                    ),
                                  ],
                                ),
                                if (wrongCount > 0) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    '已将本轮答错的 $wrongCount 道题自动收录进错题本',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: BaColors.momoPinkDepth,
                                    ),
                                  ),
                                ],
                                if (_syncStatus == 'syncing' ||
                                    _syncStatus == 'error') ...[
                                  const SizedBox(height: 10),
                                  if (_syncStatus == 'syncing')
                                    const Text(
                                      '正在后台同步 XP 与错题到云服务器…',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: BaColors.inkTertiary,
                                      ),
                                    )
                                  else
                                    GestureDetector(
                                      onTap: () => _syncSubmissionToCloud(
                                          _lastSubmittedAnswers),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: BaColors.wrongSoft,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                              color: BaColors.wrongBorder),
                                        ),
                                        child: Text(
                                          '云端同步失败（${_syncError ?? "网络波动"}）· 点击重试',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: BaColors.wrong,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                          if (passed) const BaCelebrationParticles(),
                        ],
                      ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.08, end: 0),

                      const SizedBox(height: 16),

                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: BaColors.bgSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: BaColors.borderSky, width: 1.5),
                          boxShadow: BaColors.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '本轮考点复盘清单',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (int i = 0; i < sub.results.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                    height: 18, color: BaColors.borderSubtle),
                              _buildSummaryRow(context, i, sub.results[i]),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: const BoxDecoration(
                    color: BaColors.bgSurface,
                    border: Border(top: BorderSide(color: BaColors.borderSky)),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 118,
                        child: BaTactileButton(
                          label: '再刷一轮',
                          variant: BaButtonVariant.secondary,
                          compact: true,
                          icon: Icons.refresh_rounded,
                          onPressed: _load,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BaTactileButton(
                          label: '回到学习路径',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(BuildContext context, int idx, QuizQuestionResult r) {
    final q = _questions.firstWhere((e) => e.id == r.questionId);
    return Row(
      children: [
        Icon(
          r.isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
          size: 19,
          color: r.isCorrect ? BaColors.correct : BaColors.wrong,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${idx + 1}. ${q.knowledgeTag} — ${q.prompt}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: BaColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '你的选择：${r.selectedOptionId} · 正确答案：${r.correctOptionId}',
                style: const TextStyle(fontSize: 12, color: BaColors.inkTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => showMomoTutorSheet(
            context,
            lessonId: q.lessonId,
            questionId: q.id,
            selectedOptionId: r.selectedOptionId,
            contextTitle: '面试复盘：${q.knowledgeTag}',
            initialPersona: TutorPersona.interviewer,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: BaColors.momoPinkSoft,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: BaColors.momoPinkBorder),
            ),
            child: const Text(
              '追问',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: BaColors.momoPinkDepth,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color bg;
  final Color border;
  final Color fg;

  const _Badge({
    this.icon,
    required this.text,
    required this.bg,
    required this.border,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: fg,
              fontFeatures: BaColors.tabular,
            ),
          ),
        ],
      ),
    );
  }
}
