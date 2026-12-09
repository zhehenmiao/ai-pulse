import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_motion.dart';
import '../widgets/momo_tutor_sheet.dart';
import 'quiz_screen.dart';

class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key});

  static const _roleDrills = [
    ('Agent工程', 'ReAct · MCP · 沙箱 · LangGraph', 44, true),
    ('算法底层', 'Attention · RoPE · LoRA · GRPO', 25, true),
    ('RAG实战', 'HNSW · Hybrid+RRF · Rerank · RAGAS', 15, true),
    ('推理部署', 'KV Cache · vLLM · 量化 · 投机采样', 12, true),
    ('系统设计', '高并发网关 · 安全护栏 · Deep Research', 9, true),
    ('综合模拟', '全方向随机 8 题 · 大厂一面压测', 105, false),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final settings = ref.watch(settingsProvider);
    final tracks = app.tracks;
    final mistakes = app.mistakes;
    final sprintN = settings.sprintCount;

    return SafeArea(
      top: false,
      child: RefreshIndicator(
        color: BaColors.brandPrimary,
        onRefresh: () => ref.read(appControllerProvider.notifier).refreshAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '大厂面试刷题库',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '105 道真题级考点 · 逐题即时判分 · 自带 30 秒标准答法与追问',
                      style: TextStyle(fontSize: 13, color: BaColors.inkSecondary),
                    ),
                    const SizedBox(height: 16),

                    // Must-Know Sprint Hero
                    BaCardShell(
                      radius: 26,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: BaColors.sparkYellowSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: BaColors.sparkYellowBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.local_fire_department_rounded,
                                        size: 14, color: BaColors.sparkYellowInk),
                                    const SizedBox(width: 4),
                                    Text(
                                      '大厂必考题冲刺 · $sprintN 题速练',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: BaColors.sparkYellowInk,
                                        fontFeatures: BaColors.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Text(
                                '+120 XP',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: BaColors.brandPrimary,
                                  fontFeatures: BaColors.tabular,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            '47 道高频必考真题精选',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '优先抽选未解决错题与大厂一面必问核心题，答完每题即时展开“面试标准话术 + 二轮追问点”。',
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.55,
                              color: BaColors.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: BaTactileButton(
                              label: '开始必考 $sprintN 题快刷',
                              icon: Icons.bolt_rounded,
                              onPressed: () => Navigator.of(context).push(
                                baPageRoute(
                                  const QuizScreen(
                                    mode: 'daily_sprint',
                                    freq: '必考',
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.08, end: 0),

                    const SizedBox(height: 22),
                    const Text(
                      '按面试考察方向专刷',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cardW = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (int i = 0; i < _roleDrills.length; i++)
                              SizedBox(
                                width: cardW,
                                child: BaSpringTap(
                                  onTap: () => Navigator.of(context).push(
                                    baPageRoute(
                                      _roleDrills[i].$4
                                          ? QuizScreen(
                                              mode: 'role_drill',
                                              roleTag: _roleDrills[i].$1,
                                            )
                                          : const QuizScreen(mode: 'daily_sprint'),
                                    ),
                                  ),
                                  child: BaCardShell(
                                    radius: 20,
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Icon(Icons.work_rounded,
                                                size: 16, color: BaColors.brandAccent),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: BaColors.brandSoft,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '${_roleDrills[i].$3} 题',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: BaColors.brandPrimary,
                                                  fontFeatures: BaColors.tabular,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _roleDrills[i].$1,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _roleDrills[i].$2,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            height: 1.45,
                                            color: BaColors.inkSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                    .animate()
                                    .fadeIn(delay: (50 * i).ms, duration: 240.ms)
                                    .slideY(begin: 0.08, end: 0),
                              ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '待巩固错题本',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                        Text(
                          '${mistakes.length} 题',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (mistakes.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: BaColors.bgSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: BaColors.borderSky, width: 1.5),
                        ),
                        child: const Column(
                          children: [
                            Icon(Icons.check_circle_rounded,
                                size: 30, color: BaColors.correct),
                            SizedBox(height: 8),
                            Text(
                              '当前零待消除错题',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '刷题中答错的大厂真题会自动收录在这里，再次答对即自动移出。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 13, color: BaColors.inkSecondary),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      SizedBox(
                        width: double.infinity,
                        child: BaTactileButton(
                          label: '立即重刷全部 ${mistakes.length} 道错题',
                          variant: BaButtonVariant.momo,
                          onPressed: () => Navigator.of(context).push(
                            baPageRoute(const QuizScreen(mode: 'mistake_review')),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final m in mistakes.take(6)) _buildMistakeCard(context, m),
                    ],

                    const SizedBox(height: 22),
                    const Text(
                      '按 8 大赛道专项刷题',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    BaCardShell(
                      radius: 24,
                      child: Column(
                        children: [
                          for (int i = 0; i < tracks.length; i++) ...[
                            if (i > 0)
                              const Divider(height: 1, color: BaColors.borderSubtle),
                            Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                splashColor: BaColors.brandSoft,
                                highlightColor: BaColors.bgSubtle,
                                onTap: () {
                                  BaHaptics.button();
                                  Navigator.of(context).push(
                                    baPageRoute(
                                      QuizScreen(
                                        mode: 'daily_sprint',
                                        trackId: tracks[i].id,
                                      ),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: BaColors.brandSoft,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: BaColors.borderSky),
                                        ),
                                        child: Icon(baTrackIcon(tracks[i].icon),
                                            size: 18, color: BaColors.brandAccent),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tracks[i].title,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                color: BaColors.inkPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${tracks[i].lessons.fold<int>(0, (s, l) => s + l.questionCount)} 道真题 · ${tracks[i].roleFocus}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: BaColors.inkTertiary,
                                                fontFeatures: BaColors.tabular,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.arrow_forward_rounded,
                                          size: 16, color: BaColors.brandAccent),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMistakeCard(BuildContext context, MistakeItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BaColors.bgSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BaColors.borderSky, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: BaColors.wrongSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '错 ${item.wrongCount} 次',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.wrong,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${item.question.roleTag} · ${item.question.knowledgeTag}',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: BaColors.inkTertiary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BaRichText(
            text: item.question.prompt,
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w800,
              color: BaColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '上次选：${item.lastSelectedOptionId}',
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.wrong),
              ),
              const SizedBox(width: 14),
              Text(
                '正确答案：${item.correctOptionId}',
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.correct),
              ),
            ],
          ),
          if (item.interviewAnswer != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: BaColors.brandSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: BaRichText(
                text: item.interviewAnswer!,
                style: const TextStyle(
                    fontSize: 13, height: 1.5, color: BaColors.inkPrimary),
              ),
            ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => showMomoTutorSheet(
              context,
              lessonId: item.question.lessonId,
              questionId: item.question.id,
              selectedOptionId: item.lastSelectedOptionId,
              contextTitle: '错题模拟追问：${item.question.knowledgeTag}',
              initialPersona: TutorPersona.interviewer,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                    '让 AI 面试官针对这题追问我',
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
        ],
      ),
    );
  }
}
