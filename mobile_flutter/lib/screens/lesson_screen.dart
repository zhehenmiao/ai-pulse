import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_lesson_card.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_speak_button.dart';
import '../widgets/momo_tutor_sheet.dart';
import 'quiz_screen.dart';

class LessonScreen extends ConsumerStatefulWidget {
  final String lessonId;
  const LessonScreen({super.key, required this.lessonId});

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  LessonDetail? _lesson;
  int _cardIndex = 0;
  bool _loading = true;
  bool _finishing = false;
  final _pageCtrl = PageController();

  @override
  void initState() {
    super.initState();
    final repo = ref.read(apiRepositoryProvider);
    final cached = repo.getCachedLessonSync(widget.lessonId);
    if (cached != null) {
      _lesson = cached;
      _loading = false;
    }
    unawaited(repo.prefetchLessonQuiz(widget.lessonId));
    _load(silent: cached != null);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _goToPage(int target) {
    if (_lesson == null) return;
    final clamped = target.clamp(0, _lesson!.cards.length - 1);
    if (clamped == _cardIndex) return;
    _pageCtrl.animateToPage(
      clamped,
      duration: BaHaptics.reducedMotion
          ? const Duration(milliseconds: 110)
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final res = await ref.read(apiRepositoryProvider).getLesson(widget.lessonId);
      if (mounted) {
        setState(() {
          _lesson = res;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _finishAndStartQuiz() async {
    final lesson = _lesson;
    if (lesson == null || _finishing) return;
    setState(() => _finishing = true);
    final repo = ref.read(apiRepositoryProvider);
    final controller = ref.read(appControllerProvider.notifier);
    // Sync lesson completion & refresh in background so entering the quiz is 0ms instant
    unawaited(
      repo
          .completeLesson(lesson.id)
          .then((_) => controller.refreshProgress())
          .catchError((_) {}),
    );
    unawaited(ref.read(gachaProvider.notifier).grantStudyReward(120));
    unawaited(ref.read(gachaProvider.notifier).completeCard('lesson:${lesson.id}'));
    BaHaptics.celebrate();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      baPageRoute(QuizScreen(mode: 'lesson', lessonId: lesson.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _lesson == null) {
      return const Scaffold(
        backgroundColor: BaColors.bgCanvas,
        body: Center(
          child: CircularProgressIndicator(color: BaColors.brandPrimary),
        ),
      );
    }

    final settings = ref.watch(settingsProvider);
    final lesson = _lesson!;
    final total = lesson.cards.length;
    final isLast = _cardIndex >= total - 1;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                // Top Bar (opaque surface prevents scrolled card bleeding underneath)
                Container(
                  color: BaColors.bgCanvas,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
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
                              lesson.trackTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: BaColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            BaAnimatedProgressBar(
                              progress: (_cardIndex + 1) / total,
                              height: 6,
                              trackColor: BaColors.borderSubtle,
                              fillColor: BaColors.brandPrimary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_cardIndex + 1}/$total',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: BaColors.brandPrimary,
                          fontFeatures: BaColors.tabular,
                        ),
                      ),
                    ],
                  ),
                ),

                // Native 120Hz swipeable PageView: each page owns its card + MomoTalk strip (zero jump!)
                Expanded(
                  child: ClipRect(
                    child: PageView.builder(
                      controller: _pageCtrl,
                      physics: const BouncingScrollPhysics(),
                      itemCount: total,
                      onPageChanged: (idx) {
                        BaHaptics.paging();
                        setState(() => _cardIndex = idx);
                      },
                      itemBuilder: (context, idx) {
                        final card = lesson.cards[idx];
                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      lesson.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: BaColors.inkSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  BaSpeakButton(
                                    id: 'lesson_${lesson.id}_$idx',
                                    compact: true,
                                    label: '听本页',
                                    text: '${card.title}。${card.body} ${card.bullets.join("；")}',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  textScaler:
                                      TextScaler.linear(settings.readingTextScale),
                                ),
                                child: BaLessonCardView(card: card),
                              ),
                              const SizedBox(height: 16),

                              // MomoTalk Pink Contextual Tutor Strip (anchored naturally below THIS card)
                              BaSpringTap(
                                onTap: () => showMomoTutorSheet(
                                  context,
                                  lessonId: lesson.id,
                                  contextTitle: '微课精讲：${lesson.title}',
                                  initialPersona: settings.defaultPersona,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: BaColors.momoPinkSoft,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color: BaColors.momoPinkBorder, width: 1.5),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: BaColors.bgSurface,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                              color: BaColors.momoPinkBorder),
                                        ),
                                        child: const Icon(Icons.favorite_rounded,
                                            size: 17, color: BaColors.momoPinkDepth),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              '这段没完全听懂？问 MomoTalk 助教',
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: BaColors.momoPinkDepth,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              lesson.tutorQuickPrompts.isNotEmpty
                                                  ? lesson.tutorQuickPrompts.first
                                                  : '用大白话和面试口述版再讲一遍',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: BaColors.inkSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.arrow_forward_rounded,
                                          size: 16, color: BaColors.momoPinkDepth),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // Footer Controls
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: const BoxDecoration(
                    color: BaColors.bgSurface,
                    border: Border(top: BorderSide(color: BaColors.borderSky)),
                  ),
                  child: Row(
                    children: [
                      if (_cardIndex > 0) ...[
                        SizedBox(
                          width: 96,
                          child: BaTactileButton(
                            label: '上一页',
                            variant: BaButtonVariant.secondary,
                            compact: true,
                            icon: Icons.arrow_back_rounded,
                            onPressed: () => _goToPage(_cardIndex - 1),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: isLast
                            ? BaTactileButton(
                                label: '开始测验 (${lesson.questionCount} 题)',
                                icon: Icons.bolt_rounded,
                                loading: _finishing,
                                onPressed: _finishAndStartQuiz,
                              )
                            : BaTactileButton(
                                label: '继续阅读',
                                icon: Icons.arrow_forward_rounded,
                                onPressed: () => _goToPage(_cardIndex + 1),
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
}
