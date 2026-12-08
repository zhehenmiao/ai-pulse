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
import 'stage_play_screen.dart';

/// 图 3 复刻：主线任务二级界面（Area 1~8 切换 + 红色 complete! 印章 + 星星条 + 批量扫荡 + Normal/Hard 关卡列表）
class MissionStagesScreen extends ConsumerStatefulWidget {
  final int initialAreaIndex;

  const MissionStagesScreen({super.key, this.initialAreaIndex = 0});

  @override
  ConsumerState<MissionStagesScreen> createState() =>
      _MissionStagesScreenState();
}

class _MissionStagesScreenState extends ConsumerState<MissionStagesScreen> {
  late int _areaIndex;
  bool _hardMode = false;

  @override
  void initState() {
    super.initState();
    _areaIndex = widget.initialAreaIndex;
  }

  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BaColors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: BaColors.borderSky, width: 1.5),
        ),
        title: const Text(
          '主线词条关卡规则',
          style: TextStyle(
              fontWeight: FontWeight.w900, color: BaColors.inkPrimary),
        ),
        content: const Text(
          '• 100 个 AI 核心词条按领域拆分为 Area 1 ~ Area 8 共 31 关，每关 3~4 词条，全部自由挑关。\n\n'
          '• Normal 模式：先通过大白话卡片与语音朗读认识词条，再做轻测拿 ★★★ 三星。\n\n'
          '• Hard 模式：跳过科普直接考易混概念辨析与面试高频坑，双倍经验与青辉石！\n\n'
          '• 批量扫荡：只要本区有已满 3 星的关卡，就能点「批量扫荡」进行极速闪卡复习领奖励！',
          style: TextStyle(fontSize: 13.5, height: 1.55, color: BaColors.inkSecondary),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BaColors.brandPrimary),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('明白了'),
          ),
        ],
      ),
    );
  }

  Future<void> _claimAreaChest(CampaignArea area) async {
    final backendXp = ref.read(appControllerProvider).summary?.user.xp ?? 0;
    final ok = await ref.read(campaignProvider.notifier).claimAreaFullStarChest(
          areaNumber: area.number,
          hard: _hardMode,
          backendXp: backendXp,
        );
    if (!ok) return;
    final pyro = _hardMode ? 260 : 180;
    await ref.read(gachaProvider.notifier).grantStudyReward(pyro);
    BaHaptics.celebrate();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${area.code} 满星宝箱已领取：+$pyro 青辉石！'),
        backgroundColor: BaColors.brandPrimary,
      ),
    );
  }

  Future<void> _openBatchSweep(
    CampaignArea area,
    List<CampaignStage> threeStarStages,
  ) async {
    if (threeStarStages.isEmpty) {
      BaHaptics.quizWrong();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('先在本区域任意一关拿到 ★★★ 三星，即可解锁「批量扫荡」极速复习！'),
        ),
      );
      return;
    }

    final terms = <GlossaryTerm>[
      for (final s in threeStarStages) ...s.terms,
    ];
    final guides = ref.read(glossaryGuidesProvider).valueOrNull ?? const {};

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _QuickSweepSheet(
        area: area,
        stageCount: threeStarStages.length,
        terms: terms,
        guides: guides,
      ),
    );

    if (confirmed == true && mounted) {
      final backendXp = ref.read(appControllerProvider).summary?.user.xp ?? 0;
      final res = await ref.read(campaignProvider.notifier).recordSweep(
            stageCount: threeStarStages.length,
            backendXp: backendXp,
          );
      await ref
          .read(gachaProvider.notifier)
          .grantStudyReward(res.pyroxeneAwarded);
      BaHaptics.celebrate();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '批量扫荡完成！复习 ${terms.length} 词条，获得 +${res.xpAwarded} EXP · +${res.pyroxeneAwarded} 青辉石',
          ),
          backgroundColor: BaColors.brandPrimary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final campaign = ref.watch(campaignProvider);
    final areas = CampaignController.buildAreas(app.glossary);
    final summary = app.summary;

    if (areas.isEmpty) {
      return const Scaffold(
        backgroundColor: BaColors.bgCanvas,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final safeIdx = _areaIndex.clamp(0, areas.length - 1);
    final area = areas[safeIdx];
    final earnedStars = campaign.areaEarnedStars(area, hard: _hardMode);
    final maxStars = area.maxStars;
    final isAreaComplete = maxStars > 0 && earnedStars >= maxStars;
    final chestClaimed =
        campaign.isAreaChestClaimed(area.number, hard: _hardMode);

    final threeStarStages = area.stages
        .where((s) => campaign.starsForStage(s.id, hard: _hardMode) >= 3)
        .toList();

    // First incomplete stage in this Area gets a helpful "NEXT" pointer
    final recommendedStageId = area.stages
        .where((s) => campaign.starsForStage(s.id, hard: _hardMode) < 3)
        .firstOrNull
        ?.id;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: BaFacetedSkyBackground(
        animated: false,
        child: Column(
          children: [
            BaGameTopBar(
              title: '任务',
              onHelp: _showHelpDialog,
              energyDone: summary?.dailyGoalDone ?? 0,
              energyTarget: summary?.dailyGoalTarget ?? 3,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                children: [
                  // Area Quick Jump Selector Strip (Area 1..8)
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      itemCount: areas.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 9),
                      itemBuilder: (_, i) {
                        final a = areas[i];
                        final selected = i == safeIdx;
                        final stars =
                            campaign.areaEarnedStars(a, hard: _hardMode);
                        final full = a.maxStars > 0 && stars >= a.maxStars;
                        return BaPressable(
                          onTap: () {
                            BaHaptics.selection();
                            setState(() => _areaIndex = i);
                          },
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.skewX(SchaleTokens.skew),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? BaColors.inkPrimary
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: selected
                                      ? SchaleTokens.electricCyan
                                      : BaColors.borderSky,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.skewX(-SchaleTokens.skew),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      a.code,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: selected
                                            ? Colors.white
                                            : BaColors.inkPrimary,
                                      ),
                                    ),
                                    if (full) ...[
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 13,
                                        color: Color(0xFFFFD84D),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Fig 3 Left-Panel Replica: Area Card with < > arrows, scenic banner, red complete! stamp, star bar & 批量扫荡
                  _AreaSummaryCard(
                    area: area,
                    hardMode: _hardMode,
                    earnedStars: earnedStars,
                    maxStars: maxStars,
                    isComplete: isAreaComplete,
                    chestClaimed: chestClaimed,
                    hasSweepableStages: threeStarStages.isNotEmpty,
                    canPrev: safeIdx > 0,
                    canNext: safeIdx < areas.length - 1,
                    onPrev: () {
                      BaHaptics.paging();
                      setState(() => _areaIndex = math.max(0, safeIdx - 1));
                    },
                    onNext: () {
                      BaHaptics.paging();
                      setState(
                        () => _areaIndex =
                            math.min(areas.length - 1, safeIdx + 1),
                      );
                    },
                    onClaimChest: () => _claimAreaChest(area),
                    onBatchSweep: () => _openBatchSweep(area, threeStarStages),
                  ),

                  const SizedBox(height: 14),

                  // Fig 3 Right-Panel Replica: Normal / Hard Skewed Tab Switcher + Stage Rows
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCEBF8),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: BaColors.brandPrimary.withValues(alpha: 0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: BaColors.borderSky, width: 1.4),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: Column(
                      children: [
                        // Normal / Hard dual header tabs (exact Fig 3 navy/white split!)
                        Row(
                          children: [
                            Expanded(
                              child: _DifficultyHeaderTab(
                                label: 'Normal',
                                sub: '认识词条 · 三星闯关',
                                active: !_hardMode,
                                activeBg: const Color(0xFF2B4368),
                                activeFg: const Color(0xFFFFE047),
                                onTap: () {
                                  if (_hardMode) {
                                    BaHaptics.selection();
                                    setState(() => _hardMode = false);
                                  }
                                },
                              ),
                            ),
                            Expanded(
                              child: _DifficultyHeaderTab(
                                label: 'Hard',
                                sub: '易混辨析 · 双倍奖励',
                                active: _hardMode,
                                activeBg: const Color(0xFF9F1239),
                                activeFg: const Color(0xFFFFE4E6),
                                onTap: () {
                                  if (!_hardMode) {
                                    BaHaptics.selection();
                                    setState(() => _hardMode = true);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                          child: Column(
                            children: [
                              for (int i = 0; i < area.stages.length; i++) ...[
                                _StageRowTile(
                                  stage: area.stages[i],
                                  stars: campaign.starsForStage(
                                    area.stages[i].id,
                                    hard: _hardMode,
                                  ),
                                  hardMode: _hardMode,
                                  recommended:
                                      area.stages[i].id == recommendedStageId,
                                  onEnter: () {
                                    BaHaptics.button();
                                    Navigator.of(context).push(
                                      baPageRoute(
                                        StagePlayScreen(
                                          area: area,
                                          stage: area.stages[i],
                                          hard: _hardMode,
                                        ),
                                      ),
                                    );
                                  },
                                )
                                    .animate(delay: (i * 35).ms)
                                    .fadeIn(duration: 180.ms)
                                    .slideX(begin: 0.03, end: 0),
                                if (i < area.stages.length - 1)
                                  const SizedBox(height: 8),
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
          ],
        ),
      ),
    );
  }
}

class _AreaSummaryCard extends StatelessWidget {
  final CampaignArea area;
  final bool hardMode;
  final int earnedStars;
  final int maxStars;
  final bool isComplete;
  final bool chestClaimed;
  final bool hasSweepableStages;
  final bool canPrev;
  final bool canNext;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onClaimChest;
  final VoidCallback onBatchSweep;

  const _AreaSummaryCard({
    required this.area,
    required this.hardMode,
    required this.earnedStars,
    required this.maxStars,
    required this.isComplete,
    required this.chestClaimed,
    required this.hasSweepableStages,
    required this.canPrev,
    required this.canNext,
    required this.onPrev,
    required this.onNext,
    required this.onClaimChest,
    required this.onBatchSweep,
  });

  @override
  Widget build(BuildContext context) {
    final progress = maxStars > 0 ? (earnedStars / maxStars).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: BaColors.borderSky, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: BaColors.brandPrimary.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top header: Area badge + title + < > switchers
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: BaColors.bgCanvas,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: BaColors.borderSky, width: 1.2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Area',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: BaColors.inkSecondary,
                        height: 1.0,
                      ),
                    ),
                    Text(
                      '${area.number}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${area.title} · ${area.themeName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      area.hashtags.join(' '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: canPrev ? onPrev : null,
                icon: const Icon(Icons.chevron_left_rounded, size: 26),
                visualDensity: VisualDensity.compact,
                color: BaColors.inkPrimary,
              ),
              IconButton(
                onPressed: canNext ? onNext : null,
                icon: const Icon(Icons.chevron_right_rounded, size: 26),
                visualDensity: VisualDensity.compact,
                color: BaColors.inkPrimary,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Scenic Banner + Optional Red "complete!" Stamp (exact Fig 3 vibe!)
          Container(
            height: 106,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [area.gradientStart, area.gradientEnd],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _AreaBannerGridPainter(),
                  ),
                ),
                Positioned(
                  right: -12,
                  bottom: -14,
                  child: Icon(
                    area.emblem,
                    size: 112,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 92, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SchaleSkewBadge(
                        text: hardMode
                            ? 'HARD SECTOR 0${area.number}'
                            : 'NORMAL SECTOR 0${area.number}',
                        bg: Colors.black.withValues(alpha: 0.28),
                        fg: Colors.white,
                        fontSize: 9.5,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        area.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isComplete)
                  Positioned(
                    right: 12,
                    bottom: 10,
                    child: Transform.rotate(
                      angle: -0.18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.rectangle,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFE11D48),
                            width: 2.2,
                          ),
                        ),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'complete!',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFE11D48),
                                height: 1.0,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              '★★★',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFFE11D48),
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 11),
          // Star progress + 奖励完成 + 批量扫荡 (exact Fig 3 bottom row!)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: Color(0xFFFFB82E),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '星星获得现况 ($earnedStars/$maxStars)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        height: 6,
                        color: BaColors.bgCanvas,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFFFFD84D), Color(0xFFFFB82E)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Area full-star chest button
              BaPressable(
                onTap: (isComplete && !chestClaimed) ? onClaimChest : null,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.skewX(SchaleTokens.skew),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: chestClaimed
                          ? const Color(0xFFE2E8F0)
                          : isComplete
                              ? const Color(0xFFFFD84D)
                              : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.skewX(-SchaleTokens.skew),
                      child: Text(
                        chestClaimed
                            ? '奖励完成'
                            : isComplete
                                ? '领满星奖'
                                : '满星宝箱',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: isComplete && !chestClaimed
                              ? const Color(0xFF1E293B)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // 批量扫荡 button (cyan skewed, Fig 3 signature!)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: BaPressable(
                  onTap: onBatchSweep,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.skewX(SchaleTokens.skew),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: hasSweepableStages
                              ? const [Color(0xFF66E0FF), Color(0xFF28B5FF)]
                              : const [Color(0xFFCBD5E1), Color(0xFF94A3B8)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: hasSweepableStages
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF28B5FF)
                                      .withValues(alpha: 0.34),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.skewX(-SchaleTokens.skew),
                        child: const Text(
                          '批量扫荡',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F2540),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DifficultyHeaderTab extends StatelessWidget {
  final String label;
  final String sub;
  final bool active;
  final Color activeBg;
  final Color activeFg;
  final VoidCallback onTap;

  const _DifficultyHeaderTab({
    required this.label,
    required this.sub,
    required this.active,
    required this.activeBg,
    required this.activeFg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? activeBg : Colors.white,
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: active ? activeFg : BaColors.inkPrimary,
              ),
            ),
            Text(
              sub,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: active
                    ? Colors.white.withValues(alpha: 0.8)
                    : BaColors.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageRowTile extends StatelessWidget {
  final CampaignStage stage;
  final int stars;
  final bool hardMode;
  final bool recommended;
  final VoidCallback onEnter;

  const _StageRowTile({
    required this.stage,
    required this.stars,
    required this.hardMode,
    required this.recommended,
    required this.onEnter,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: recommended
              ? (hardMode ? SchaleTokens.ssrPink : BaColors.brandPrimary)
              : BaColors.borderSky.withValues(alpha: 0.7),
          width: recommended ? 1.6 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: BaColors.inkPrimary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left Stage Number + 3 Stars (exact Fig 3 layout!)
          SizedBox(
            width: 56,
            child: Column(
              children: [
                Text(
                  stage.id,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w900,
                    color: BaColors.inkPrimary,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    3,
                    (i) => Icon(
                      i < stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 14,
                      color: i < stars
                          ? const Color(0xFFFFB82E)
                          : const Color(0xFFCBD5E1),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Middle Stage Title + term preview
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (recommended) ...[
                      SchaleSkewBadge(
                        text: 'NEXT',
                        bg: hardMode
                            ? SchaleTokens.ssrPink
                            : BaColors.brandPrimary,
                        fg: Colors.white,
                        fontSize: 8.5,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        stage.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${stage.terms.length} 词条 · ${stage.subtitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Right Cyan Skewed 「入场」 button (exact Fig 3 signature!)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: BaPressable(
              onTap: onEnter,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.skewX(SchaleTokens.skew),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: hardMode
                          ? const [Color(0xFFFF85B8), Color(0xFFFF5A9A)]
                          : const [Color(0xFF7BE8FF), Color(0xFF3CCBFF)],
                    ),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: (hardMode
                                ? SchaleTokens.ssrPink
                                : const Color(0xFF3CCBFF))
                            .withValues(alpha: 0.32),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.skewX(-SchaleTokens.skew),
                    child: Text(
                      '入场',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: hardMode ? Colors.white : const Color(0xFF102847),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSweepSheet extends StatefulWidget {
  final CampaignArea area;
  final int stageCount;
  final List<GlossaryTerm> terms;
  final Map<String, TermRichGuide> guides;

  const _QuickSweepSheet({
    required this.area,
    required this.stageCount,
    required this.terms,
    required this.guides,
  });

  @override
  State<_QuickSweepSheet> createState() => _QuickSweepSheetState();
}

class _QuickSweepSheetState extends State<_QuickSweepSheet> {
  int _idx = 0;

  @override
  Widget build(BuildContext context) {
    final t = widget.terms[_idx];
    final guide = widget.guides[t.id];
    final isLast = _idx + 1 >= widget.terms.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: const BoxDecoration(
        color: BaColors.bgSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: BaColors.borderSky, width: 1.5)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SchaleSkewBadge(
                  text: 'SWEEP // 极速闪卡扫荡',
                  bg: BaColors.inkPrimary,
                  fg: SchaleTokens.electricCyan,
                  fontSize: 10,
                ),
                const Spacer(),
                Text(
                  '${_idx + 1} / ${widget.terms.length}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: BaColors.brandPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BaColors.bgCanvas,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: BaColors.borderSky),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${t.term} · ${t.chineseName}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    guide?.plainOneLiner.isNotEmpty == true
                        ? guide!.plainOneLiner
                        : t.oneLiner,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('一键跳过并领奖'),
                ),
                const Spacer(),
                SchaleSkewButton(
                  label: isLast ? '完成扫荡领奖励' : '记住了 · 下一张',
                  icon: isLast
                      ? Icons.check_circle_rounded
                      : Icons.arrow_forward_rounded,
                  fillColor: BaColors.brandPrimary,
                  depthColor: BaColors.brandPrimaryDepth,
                  onPressed: () {
                    BaHaptics.selection();
                    if (isLast) {
                      Navigator.of(context).pop(true);
                    } else {
                      setState(() => _idx++);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaBannerGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 0.9;
    for (double x = 0; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x - 14, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
