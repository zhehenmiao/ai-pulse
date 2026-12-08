import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/glossary_guide_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_speak_button.dart';
import '../widgets/ba_term_demos.dart';
import '../widgets/momo_tutor_sheet.dart';

class TermDetailScreen extends ConsumerStatefulWidget {
  final String termId;
  const TermDetailScreen({super.key, required this.termId});

  @override
  ConsumerState<TermDetailScreen> createState() => _TermDetailScreenState();
}

class _TermDetailScreenState extends ConsumerState<TermDetailScreen> {
  bool _showFormula = false;

  @override
  Widget build(BuildContext context) {
    final glossary = ref.watch(appControllerProvider).glossary;
    final settings = ref.watch(settingsProvider);
    final guidesAsync = ref.watch(glossaryGuidesProvider);
    final pendingStack =
        ref.watch(gachaProvider).pendingCounts['term:${widget.termId}'] ?? 0;

    final term = glossary.cast<GlossaryTerm?>().firstWhere(
          (t) => t?.id == widget.termId,
          orElse: () => null,
        );
    if (term == null) {
      return Scaffold(
        backgroundColor: BaColors.bgCanvas,
        body: Center(
          child: BaTactileButton(
            label: '返回词典',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      );
    }

    final guide = guidesAsync.valueOrNull?[term.id];
    final demoWidget = buildInteractiveTermDemo(guide?.demoType);
    final isMust = term.hotLevel == '必考';

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                // Top Bar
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
                              term.term,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                            Text(
                              '${term.category} · ${term.chineseName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: BaColors.inkTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      BaSpeakButton(
                        id: 'term_${term.id}',
                        compact: true,
                        label: '朗读',
                        text: () {
                          final g = guidesAsync.valueOrNull?[term.id];
                          if (g != null) {
                            return '${term.term}，${term.chineseName}。${g.plainOneLiner} 类比理解：${g.analogy} 面试怎么讲：${term.interviewPitch}';
                          }
                          return '${term.term}，${term.chineseName}。${term.oneLiner} 面试怎么讲：${term.interviewPitch}';
                        }(),
                      ),
                      const SizedBox(width: 6),
                      BaSpringTap(
                        haptic: false,
                        scaleTo: 0.92,
                        onTap: () {
                          BaHaptics.selection();
                          ref
                              .read(appControllerProvider.notifier)
                              .toggleTermMaster(term.id);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: term.mastered
                                ? BaColors.correctSoft
                                : BaColors.bgSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: term.mastered
                                  ? BaColors.correct
                                  : BaColors.borderSky,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                term.mastered
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 15,
                                color: term.mastered
                                    ? BaColors.correct
                                    : BaColors.brandPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                term.mastered ? '已掌握' : '标记掌握',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: term.mastered
                                      ? BaColors.correct
                                      : BaColors.brandPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Reading Body (follows user reading font scale)
                Expanded(
                  child: ClipRect(
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(settings.readingTextScale),
                      ),
                      child: ListView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                        children: [
                          // STAGE 1: 人话核心 + 生活类比
                          BaCardShell(
                            radius: 24,
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    _TagPill(
                                      text: term.hotLevel,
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
                                    _TagPill(
                                      text: term.category,
                                      bg: BaColors.bgSubtle,
                                      border: BaColors.borderSubtle,
                                      fg: BaColors.inkSecondary,
                                    ),
                                    if (demoWidget != null)
                                      const _TagPill(
                                        icon: Icons.touch_app_rounded,
                                        text: '含交互动画演示',
                                        bg: BaColors.brandSoft,
                                        border: BaColors.borderSky,
                                        fg: BaColors.brandPrimary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  term.term,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: BaColors.inkPrimary,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  term.chineseName,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: BaColors.brandAccent,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const _StepLabel(
                                  step: '01',
                                  title: '先说人话（3 秒建立直觉）',
                                ),
                                const SizedBox(height: 8),
                                BaRichText(
                                  text: guide?.plainOneLiner ?? term.oneLiner,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    height: 1.65,
                                    fontWeight: FontWeight.w700,
                                    color: BaColors.inkPrimary,
                                  ),
                                ),
                                if (guide != null) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: BaColors.sparkYellowSoft,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: BaColors.sparkYellowBorder,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.lightbulb_rounded,
                                              size: 16,
                                              color: BaColors.sparkYellowInk,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                '生活类比 · ${guide.analogyTitle}',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w900,
                                                  color: BaColors.sparkYellowInk,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        BaRichText(
                                          text: guide.analogy,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            height: 1.6,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // INTERACTIVE 120FPS DEMO (for the 16 core terms)
                          if (demoWidget != null) ...[
                            const SizedBox(height: 14),
                            BaCardShell(
                              radius: 24,
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const _StepLabel(
                                    step: '互动',
                                    title: '亲手点一点 · 看懂它是怎么运转的',
                                    accent: BaColors.momoPinkDepth,
                                    bg: BaColors.momoPinkSoft,
                                  ),
                                  const SizedBox(height: 14),
                                  demoWidget,
                                ],
                              ),
                            ),
                          ],

                          // STAGE 2: 可视化流程 + 具体分步例子 + 易混对比
                          if (guide != null) ...[
                            const SizedBox(height: 14),
                            BaCardShell(
                              radius: 24,
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const _StepLabel(
                                    step: '02',
                                    title: '机制图解与分步拆解',
                                  ),
                                  const SizedBox(height: 12),
                                  BaFlowDiagram(nodes: guide.flowNodes),
                                  const Divider(
                                      height: 28, color: BaColors.borderSubtle),
                                  Text(
                                    guide.exampleTitle,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w900,
                                      color: BaColors.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  for (int i = 0; i < guide.exampleSteps.length; i++)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 22,
                                            height: 22,
                                            margin: const EdgeInsets.only(top: 2),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: BaColors.brandSoft,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                  color: BaColors.borderSky),
                                            ),
                                            child: Text(
                                              '${i + 1}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                fontFeatures: BaColors.tabular,
                                                color: BaColors.brandPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: BaRichText(
                                              text: guide.exampleSteps[i],
                                              style: const TextStyle(
                                                fontSize: 14,
                                                height: 1.6,
                                                color: BaColors.inkSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // 易混概念对比
                            BaCardShell(
                              radius: 24,
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _StepLabel(
                                    step: '对比',
                                    title: '易混概念辨析 · vs ${guide.compare.otherTerm}',
                                  ),
                                  const SizedBox(height: 12),
                                  _CompareCard(
                                    title: term.term,
                                    body: guide.compare.thisPoint,
                                    highlighted: true,
                                  ),
                                  const SizedBox(height: 9),
                                  _CompareCard(
                                    title: guide.compare.otherTerm,
                                    body: guide.compare.otherPoint,
                                    highlighted: false,
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: BaColors.bgSubtle,
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(color: BaColors.borderSky),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Padding(
                                          padding: EdgeInsets.only(top: 2),
                                          child: Icon(
                                            Icons.tips_and_updates_rounded,
                                            size: 16,
                                            color: BaColors.brandPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: BaRichText(
                                            text: guide.compare.takeaway,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              height: 1.55,
                                              fontWeight: FontWeight.w700,
                                              color: BaColors.inkPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // 进阶术语/公式人话对照（默认折叠，按需点开零心理负担）
                            BaCardShell(
                              radius: 22,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      BaHaptics.selection();
                                      setState(() => _showFormula = !_showFormula);
                                    },
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.functions_rounded,
                                          size: 18,
                                          color: BaColors.brandPrimary,
                                        ),
                                        const SizedBox(width: 8),
                                        const Expanded(
                                          child: Text(
                                            '进阶术语 / 公式人话对照（面试兜底）',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              color: BaColors.inkPrimary,
                                            ),
                                          ),
                                        ),
                                        AnimatedRotation(
                                          turns: _showFormula ? 0.5 : 0.0,
                                          duration: const Duration(milliseconds: 200),
                                          child: const Icon(
                                            Icons.expand_more_rounded,
                                            color: BaColors.brandPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AnimatedCrossFade(
                                    duration: const Duration(milliseconds: 200),
                                    crossFadeState: _showFormula
                                        ? CrossFadeState.showSecond
                                        : CrossFadeState.showFirst,
                                    firstChild: const SizedBox.shrink(),
                                    secondChild: Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: BaColors.bgSubtle,
                                          borderRadius: BorderRadius.circular(13),
                                          border: Border.all(
                                              color: BaColors.borderSubtle),
                                        ),
                                        child: BaRichText(
                                          text: guide.formulaDecode,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            height: 1.6,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 14),

                          // STAGE 3: 30 秒大厂面试标准答法 + 避坑
                          BaCardShell(
                            radius: 24,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _StepLabel(
                                  step: '03',
                                  title: '大厂面试标准口述与追问避坑',
                                ),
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
                                      const Text(
                                        '30 秒专业口述模板',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: BaColors.brandPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      BaRichText(
                                        text: term.interviewPitch,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          height: 1.6,
                                          color: BaColors.inkPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(13),
                                  decoration: BoxDecoration(
                                    color: BaColors.sparkYellowSoft,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: BaColors.sparkYellowBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Row(
                                        children: [
                                          Icon(
                                            Icons.warning_amber_rounded,
                                            size: 14,
                                            color: BaColors.sparkYellowInk,
                                          ),
                                          SizedBox(width: 5),
                                          Text(
                                            '面试官常挖追问 / 避坑',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: BaColors.sparkYellowInk,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      BaRichText(
                                        text: term.interviewTrap,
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
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Sticky Bottom CTA Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: const BoxDecoration(
                    color: BaColors.bgSurface,
                    border: Border(top: BorderSide(color: BaColors.borderSky)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (pendingStack > 0) ...[
                        SizedBox(
                          width: double.infinity,
                          child: BaTactileButton(
                            label: pendingStack > 1
                                ? '✓ 本卡已学完 · 消除待学 (×$pendingStack) +40 青辉石'
                                : '✓ 本卡已学完 · 消除待学卡片 +40 青辉石',
                            variant: BaButtonVariant.success,
                            compact: true,
                            icon: Icons.check_circle_rounded,
                            onPressed: () async {
                              if (!term.mastered) {
                                ref
                                    .read(appControllerProvider.notifier)
                                    .toggleTermMaster(term.id);
                              }
                              await ref
                                  .read(gachaProvider.notifier)
                                  .completeCard(
                                    'term:${term.id}',
                                    bonusPyroxenes: 40,
                                  );
                              BaHaptics.celebrate();
                              if (context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: BaTactileButton(
                              label: '让助教用大白话再讲一遍',
                              variant: BaButtonVariant.momo,
                              compact: true,
                              icon: Icons.favorite_rounded,
                              onPressed: () => showMomoTutorSheet(
                                context,
                                termId: term.id,
                                contextTitle: '词条精讲：${term.term}',
                                initialPersona: TutorPersona.tutor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: BaTactileButton(
                              label: '模拟面试官追问',
                              variant: BaButtonVariant.primary,
                              compact: true,
                              icon: Icons.work_rounded,
                              onPressed: () => showMomoTutorSheet(
                                context,
                                termId: term.id,
                                contextTitle: '面试追问：${term.term}',
                                initialPersona: TutorPersona.interviewer,
                              ),
                            ),
                          ),
                        ],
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

class _StepLabel extends StatelessWidget {
  final String step;
  final String title;
  final Color accent;
  final Color bg;

  const _StepLabel({
    required this.step,
    required this.title,
    this.accent = BaColors.brandPrimary,
    this.bg = BaColors.brandSoft,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            step,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFeatures: BaColors.tabular,
              color: accent,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _TagPill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color bg;
  final Color border;
  final Color fg;

  const _TagPill({
    this.icon,
    required this.text,
    required this.bg,
    required this.border,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
          ),
        ],
      ),
    );
  }
}

class _CompareCard extends StatelessWidget {
  final String title;
  final String body;
  final bool highlighted;

  const _CompareCard({
    required this.title,
    required this.body,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: highlighted ? BaColors.brandSoft : BaColors.bgSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? BaColors.borderSky : BaColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: highlighted ? BaColors.brandPrimary : BaColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 4),
          BaRichText(
            text: body,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: BaColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
