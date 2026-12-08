import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/glossary_guide_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import '../widgets/ba_speak_button.dart';
import 'term_detail_screen.dart';

/// 单道关卡词条速测题（0ms 本地动态生成）
class _StageQuestion {
  final GlossaryTerm target;
  final String badge;
  final String prompt;
  final String explanation;
  final List<GlossaryTerm> options;

  const _StageQuestion({
    required this.target,
    required this.badge,
    required this.prompt,
    required this.explanation,
    required this.options,
  });
}

/// 词条闯关实战页（Normal：学词条→轻测拿 3 星；Hard：易混辨析/面试坑进阶挑战）
class StagePlayScreen extends ConsumerStatefulWidget {
  final CampaignArea area;
  final CampaignStage stage;
  final bool hard;

  const StagePlayScreen({
    super.key,
    required this.area,
    required this.stage,
    this.hard = false,
  });

  @override
  ConsumerState<StagePlayScreen> createState() => _StagePlayScreenState();
}

class _StagePlayScreenState extends ConsumerState<StagePlayScreen> {
  // 0 = Study Cards (Normal only), 1 = Quiz Battle, 2 = Victory Result
  late int _phase;
  int _studyIndex = 0;

  late List<_StageQuestion> _questions;
  int _qIndex = 0;
  String? _selectedTermId;
  int _correctCount = 0;

  int _earnedStars = 0;
  int _xpAwarded = 0;
  int _pyroAwarded = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _phase = widget.hard ? 1 : 0;
    _questions = _buildQuestions();
  }

  List<_StageQuestion> _buildQuestions() {
    final allGlossary = ref.read(appControllerProvider).glossary;
    final guides = ref.read(glossaryGuidesProvider).valueOrNull ?? const {};
    final rng = math.Random(
      widget.stage.id.hashCode ^
          (widget.hard ? 0x5A5A : 0x1F1F) ^
          DateTime.now().minute,
    );
    final out = <_StageQuestion>[];

    for (final term in widget.stage.terms) {
      final guide = guides[term.id];
      // Build 3 distractors preferring same category first
      final sameCat = allGlossary
          .where((g) => g.id != term.id && g.category == term.category)
          .toList()
        ..shuffle(rng);
      final otherCat = allGlossary
          .where((g) => g.id != term.id && g.category != term.category)
          .toList()
        ..shuffle(rng);
      final distractors = <GlossaryTerm>[
        ...sameCat.take(3),
        ...otherCat.take(math.max(0, 3 - sameCat.length)),
      ].take(3).toList();

      final options = <GlossaryTerm>[term, ...distractors]..shuffle(rng);

      String badge;
      String prompt;
      String explanation;
      if (widget.hard) {
        if (guide != null &&
            guide.compare.otherTerm.isNotEmpty &&
            guide.compare.thisPoint.isNotEmpty) {
          badge = 'HARD · 易混概念辨析';
          prompt =
              '面试官拿它和「${guide.compare.otherTerm}」对比时，哪个概念的核心特点是：\n「${_maskTerm(guide.compare.thisPoint, term)}」？';
          explanation =
              '${term.term}（${term.chineseName}）：${guide.compare.takeaway.isNotEmpty ? guide.compare.takeaway : term.oneLiner}';
        } else {
          badge = 'HARD · 面试高频坑';
          prompt =
              '面试官常追问这个踩坑点：\n「${_maskTerm(term.interviewTrap, term)}」\n这最直接对应哪个 AI 核心概念？';
          explanation =
              '${term.term}（${term.chineseName}）口述要点：${term.interviewPitch}';
        }
      } else {
        if (guide != null && guide.plainOneLiner.isNotEmpty) {
          badge = 'NORMAL · 白话识词';
          prompt =
              '下面这句大白话描述的是哪一个 AI 概念？\n「${_maskTerm(guide.plainOneLiner, term)}」';
          explanation =
              '${term.term}（${term.chineseName}）：${term.oneLiner}';
        } else {
          badge = 'NORMAL · 核心直觉';
          prompt =
              '下面这句话定义的是哪一个术语？\n「${_maskTerm(term.oneLiner, term)}」';
          explanation =
              '${term.term}（${term.chineseName}）：${term.interviewPitch}';
        }
      }

      out.add(
        _StageQuestion(
          target: term,
          badge: badge,
          prompt: prompt,
          explanation: explanation,
          options: options,
        ),
      );
    }
    return out;
  }

  /// 避免题干里直接剧透目标英文词本身
  String _maskTerm(String raw, GlossaryTerm term) {
    var s = raw;
    final cleanTerm = term.term.trim();
    if (cleanTerm.length >= 2) {
      s = s.replaceAll(
        RegExp(RegExp.escape(cleanTerm), caseSensitive: false),
        '【 ？ 】',
      );
    }
    final cleanZh = term.chineseName.trim();
    if (cleanZh.length >= 2) {
      s = s.replaceAll(cleanZh, '【 ？ 】');
    }
    return s;
  }

  Future<void> _selectOption(GlossaryTerm picked) async {
    if (_selectedTermId != null) return;
    final q = _questions[_qIndex];
    final correct = picked.id == q.target.id;
    setState(() {
      _selectedTermId = picked.id;
      if (correct) _correctCount++;
    });
    if (correct) {
      BaHaptics.quizCorrect();
    } else {
      BaHaptics.quizWrong();
    }
  }

  Future<void> _nextQuestionOrFinish() async {
    BaHaptics.selection();
    if (_qIndex + 1 < _questions.length) {
      setState(() {
        _qIndex++;
        _selectedTermId = null;
      });
      return;
    }
    await _finishStage();
  }

  Future<void> _finishStage() async {
    if (_submitting) return;
    _submitting = true;
    final total = _questions.length;
    final ratio = total > 0 ? _correctCount / total : 0.0;
    final stars = ratio >= 0.999
        ? 3
        : ratio >= 0.72
            ? 2
            : (_correctCount >= 1 ? 1 : 0);

    final backendXp = ref.read(appControllerProvider).summary?.user.xp ?? 0;
    final oldLevel = SenseiLevelInfo.fromXp(
      backendXp + ref.read(campaignProvider).bonusXp,
    ).level;

    final reward = await ref.read(campaignProvider.notifier).recordStageResult(
          stageId: widget.stage.id,
          hard: widget.hard,
          stars: stars,
          backendXp: backendXp,
        );
    await ref
        .read(gachaProvider.notifier)
        .grantStudyReward(reward.pyroxeneAwarded);

    // 拿到 3 星自动标记本关词条为「已掌握」并消除对应抽卡待学队列卡片
    if (stars >= 3) {
      for (final term in widget.stage.terms) {
        if (!term.mastered) {
          ref.read(appControllerProvider.notifier).toggleTermMaster(term.id);
        }
        ref.read(gachaProvider.notifier).completeCard('term:${term.id}');
      }
    }

    if (!mounted) return;
    setState(() {
      _earnedStars = stars;
      _xpAwarded = reward.xpAwarded;
      _pyroAwarded = reward.pyroxeneAwarded;
      _phase = 2;
      _submitting = false;
    });
    if (stars >= 2) {
      BaHaptics.celebrate();
    }

    // 检查是否触发升级弹窗
    final pendingLvl = ref.read(campaignProvider).pendingLevelUpTo;
    if (pendingLvl != null && pendingLvl > oldLevel && mounted) {
      final gained = (pendingLvl - oldLevel).clamp(1, 10);
      final bonus = gained * 120;
      await ref.read(gachaProvider.notifier).grantStudyReward(bonus);
      await ref.read(campaignProvider.notifier).acknowledgeLevelUp(pendingLvl);
      if (mounted) {
        await showSenseiLevelUpDialog(
          context,
          oldLevel: oldLevel,
          newLevel: pendingLvl,
          pyroxeneBonus: bonus,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final guides = ref.watch(glossaryGuidesProvider).valueOrNull ?? const {};
    final summary = ref.watch(appControllerProvider).summary;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: BaFacetedSkyBackground(
        animated: false,
        child: Column(
          children: [
            BaGameTopBar(
              title:
                  '${widget.stage.id} ${widget.hard ? "HARD 挑战" : "词条关卡"}',
              energyDone: summary?.dailyGoalDone ?? 0,
              energyTarget: summary?.dailyGoalTarget ?? 3,
            ),
            Expanded(
              child: switch (_phase) {
                0 => _buildStudyPhase(guides),
                1 => _buildQuizPhase(),
                _ => _buildVictoryPhase(),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyPhase(Map<String, TermRichGuide> guides) {
    final terms = widget.stage.terms;
    final term = terms[_studyIndex];
    final guide = guides[term.id];

    return Column(
      children: [
        // Stage progress ribbon
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              SchaleSkewBadge(
                text: 'PHASE 1 · 认识词条 (${_studyIndex + 1}/${terms.length})',
                bg: BaColors.inkPrimary,
                fg: SchaleTokens.electricCyan,
                fontSize: 10,
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  BaHaptics.selection();
                  setState(() => _phase = 1);
                },
                icon: const Icon(Icons.bolt_rounded, size: 16),
                label: const Text(
                  '已熟悉，直接测验',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        // Segmented step bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: List.generate(terms.length, (i) {
              final active = i <= _studyIndex;
              return Expanded(
                child: Container(
                  height: 4.5,
                  margin: EdgeInsets.only(right: i == terms.length - 1 ? 0 : 6),
                  decoration: BoxDecoration(
                    color: active
                        ? widget.area.accent
                        : BaColors.borderSky.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              );
            }),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Container(
              key: ValueKey('study_${term.id}'),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: widget.area.accent.withValues(alpha: 0.45),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.area.accent.withValues(alpha: 0.1),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SchaleSkewBadge(
                        text: term.category,
                        bg: widget.area.accent.withValues(alpha: 0.14),
                        fg: widget.area.accent,
                        fontSize: 10,
                      ),
                      const SizedBox(width: 8),
                      SchaleSkewBadge(
                        text: term.hotLevel,
                        bg: SchaleTokens.srGold.withValues(alpha: 0.2),
                        fg: const Color(0xFFB45309),
                        fontSize: 10,
                      ),
                      const Spacer(),
                      BaSpeakButton(
                        id: 'stage_term_${term.id}',
                        text:
                            '${term.term}，${term.chineseName}。${guide?.plainOneLiner ?? term.oneLiner}。${guide?.analogy ?? ""}',
                        label: '朗读',
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    term.term,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: BaColors.inkPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    term.chineseName,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: widget.area.accent,
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Plain Chinese one-liner box
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: BaColors.bgCanvas,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BaColors.borderSky),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '一句话大白话',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: BaColors.brandPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          guide?.plainOneLiner.isNotEmpty == true
                              ? guide!.plainOneLiner
                              : term.oneLiner,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.55,
                            fontWeight: FontWeight.w700,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (guide != null && guide.analogy.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: SchaleTokens.srGold.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '生活类比 · ${guide.analogyTitle}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFB45309),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            guide.analogy,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.55,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F9FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BaColors.borderSky),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '面试 30 秒高分口述',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: BaColors.brandPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          term.interviewPitch,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.55,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        BaHaptics.selection();
                        Navigator.of(context).push(
                          baPageRoute(TermDetailScreen(termId: term.id)),
                        );
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: Text(
                        guide?.hasInteractiveDemo == true
                            ? '打开 120Hz 交互原理演示与完整图解'
                            : '查看完整流程图与公式拆解',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ).animate(key: ValueKey('anim_${term.id}')).fadeIn(duration: 180.ms).slideX(begin: 0.04, end: 0),
          ),
        ),
        // Bottom Action Bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: BaColors.borderSky)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                if (_studyIndex > 0) ...[
                  OutlinedButton(
                    onPressed: () {
                      BaHaptics.paging();
                      setState(() => _studyIndex--);
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('上一词'),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: SchaleSkewButton(
                    label: _studyIndex + 1 < terms.length
                        ? '记住了，看下一词 (${_studyIndex + 1}/${terms.length})'
                        : '全部认识！发起三星关卡测验',
                    icon: _studyIndex + 1 < terms.length
                        ? Icons.arrow_forward_rounded
                        : Icons.star_rounded,
                    fillColor: _studyIndex + 1 < terms.length
                        ? BaColors.brandPrimary
                        : const Color(0xFF00B4FF),
                    depthColor: BaColors.brandPrimaryDepth,
                    expand: true,
                    onPressed: () {
                      BaHaptics.button();
                      if (_studyIndex + 1 < terms.length) {
                        setState(() => _studyIndex++);
                      } else {
                        setState(() => _phase = 1);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizPhase() {
    final q = _questions[_qIndex];
    final answered = _selectedTermId != null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              SchaleSkewBadge(
                text: q.badge,
                bg: widget.hard ? SchaleTokens.ssrPink : BaColors.inkPrimary,
                fg: widget.hard ? Colors.white : SchaleTokens.electricCyan,
                fontSize: 10,
              ),
              const Spacer(),
              Text(
                '第 ${_qIndex + 1} / ${_questions.length} 题 · 已对 $_correctCount',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: BaColors.inkPrimary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: widget.hard
                          ? SchaleTokens.ssrPink.withValues(alpha: 0.45)
                          : BaColors.borderSky,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'STAGE TARGET',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                              color: BaColors.brandPrimary,
                            ),
                          ),
                          const Spacer(),
                          BaSpeakButton(
                            id: 'stage_q_${_qIndex}_${q.target.id}',
                            text: q.prompt,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        q.prompt,
                        style: const TextStyle(
                          fontSize: 15.5,
                          height: 1.55,
                          fontWeight: FontWeight.w800,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (int i = 0; i < q.options.length; i++) ...[
                  _buildOptionTile(
                    label: String.fromCharCode(65 + i),
                    option: q.options[i],
                    targetId: q.target.id,
                  ),
                  const SizedBox(height: 10),
                ],
                if (answered)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _selectedTermId == q.target.id
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _selectedTermId == q.target.id
                            ? const Color(0xFF34D399)
                            : const Color(0xFFFB7185),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedTermId == q.target.id
                              ? '命中目标！干得漂亮'
                              : '正确答案：${q.target.term}（${q.target.chineseName}）',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: _selectedTermId == q.target.id
                                ? const Color(0xFF047857)
                                : const Color(0xFFBE123C),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          q.explanation,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 160.ms).slideY(begin: 0.04, end: 0),
              ],
            ),
          ),
        ),
        if (answered)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: BaColors.borderSky)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: SchaleSkewButton(
                  label: _qIndex + 1 < _questions.length ? '下一题' : '查看三星结算',
                  icon: Icons.arrow_forward_rounded,
                  fillColor: BaColors.brandPrimary,
                  depthColor: BaColors.brandPrimaryDepth,
                  expand: true,
                  onPressed: _nextQuestionOrFinish,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOptionTile({
    required String label,
    required GlossaryTerm option,
    required String targetId,
  }) {
    final answered = _selectedTermId != null;
    final isPicked = _selectedTermId == option.id;
    final isRight = option.id == targetId;

    Color bg = Colors.white;
    Color border = BaColors.borderSky;
    if (answered) {
      if (isRight) {
        bg = const Color(0xFFECFDF5);
        border = const Color(0xFF10B981);
      } else if (isPicked) {
        bg = const Color(0xFFFFF1F2);
        border = const Color(0xFFF43F5E);
      }
    }

    return BaPressable(
      onTap: answered ? null : () => _selectOption(option),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: answered && (isRight || isPicked) ? 1.8 : 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: answered && isRight
                    ? const Color(0xFF10B981)
                    : answered && isPicked
                        ? const Color(0xFFF43F5E)
                        : BaColors.bgCanvas,
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: answered && (isRight || isPicked)
                      ? Colors.white
                      : BaColors.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.term,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                  Text(
                    option.chineseName,
                    style: const TextStyle(
                      fontSize: 12,
                      color: BaColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (answered && isRight)
              const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
            if (answered && isPicked && !isRight)
              const Icon(Icons.cancel_rounded, color: Color(0xFFF43F5E)),
          ],
        ),
      ),
    );
  }

  Widget _buildVictoryPhase() {
    final passed = _earnedStars > 0;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: passed ? BaColors.brandPrimary : BaColors.borderSky,
              width: 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: BaColors.brandPrimary.withValues(alpha: 0.14),
                blurRadius: 26,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SchaleSkewBadge(
                text: passed
                    ? 'MISSION COMPLETE // ${widget.stage.id}'
                    : 'RETRY RECOMMENDED // ${widget.stage.id}',
                bg: passed ? BaColors.inkPrimary : const Color(0xFF64748B),
                fg: passed ? const Color(0xFFFFE047) : Colors.white,
                fontSize: 11,
              ),
              const SizedBox(height: 18),
              // 3 Animated BA Golden Stars
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  final lit = i < _earnedStars;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      lit ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: i == 1 ? 58 : 48,
                      color: lit
                          ? const Color(0xFFFFC93F)
                          : BaColors.borderSky,
                    )
                        .animate(delay: (i * 140).ms)
                        .scale(
                          begin: const Offset(0.4, 0.4),
                          end: const Offset(1, 1),
                          curve: Curves.elasticOut,
                          duration: 420.ms,
                        ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              Text(
                _earnedStars == 3
                    ? '完美三星通关！已解锁「批量扫荡」'
                    : _earnedStars == 2
                        ? '二星过关！再刷一次拿满三星'
                        : _earnedStars == 1
                            ? '一星过关！建议回顾词条细节'
                            : '差一点点，重新认识一遍再战！',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: BaColors.inkPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '答对 $_correctCount / ${_questions.length} 题',
                style: const TextStyle(
                  fontSize: 13,
                  color: BaColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RewardPill(
                    icon: Icons.bolt_rounded,
                    color: const Color(0xFF16A34A),
                    label: '+$_xpAwarded EXP',
                  ),
                  const SizedBox(width: 12),
                  _RewardPill(
                    icon: Icons.diamond_rounded,
                    color: const Color(0xFF00A8FF),
                    label: '+$_pyroAwarded 青辉石',
                  ),
                ],
              ),
              if (_earnedStars == 3) ...[
                const SizedBox(height: 12),
                Text(
                  '本关 ${widget.stage.terms.length} 个词条已自动点亮「已掌握」状态',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: BaColors.brandPrimary,
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        BaHaptics.selection();
                        setState(() {
                          _phase = widget.hard ? 1 : 0;
                          _studyIndex = 0;
                          _qIndex = 0;
                          _correctCount = 0;
                          _selectedTermId = null;
                          _questions = _buildQuestions();
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('再刷一次'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SchaleSkewButton(
                      label: '返回关卡列表',
                      icon: Icons.check_rounded,
                      fillColor: BaColors.brandPrimary,
                      depthColor: BaColors.brandPrimaryDepth,
                      expand: true,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RewardPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _RewardPill({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
