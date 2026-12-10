import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../providers/bgm_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/glossary_guide_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import '../widgets/gacha_reveal_overlay.dart';
import 'lesson_screen.dart';
import 'quiz_screen.dart';
import 'term_detail_screen.dart';

/// 碧蓝档案同款「档案招募（抽卡学习）」主页面
class RecruitScreen extends ConsumerStatefulWidget {
  const RecruitScreen({super.key});

  @override
  ConsumerState<RecruitScreen> createState() => _RecruitScreenState();
}

class _RecruitScreenState extends ConsumerState<RecruitScreen> {
  String? _toastText;
  GachaRarity? _albumRarityFilter; // null = 全部
  late final BgmController _bgmCtrl;

  @override
  void initState() {
    super.initState();
    _bgmCtrl = ref.read(bgmProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bgmCtrl.enterScene(BgmScene.recruit);
    });
  }

  @override
  void dispose() {
    _bgmCtrl.enterScene(BgmScene.lobby);
    super.dispose();
  }

  void _showToast(String msg) {
    setState(() => _toastText = msg);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _toastText == msg) {
        setState(() => _toastText = null);
      }
    });
  }

  Future<void> _pickGachaArt() async {
    final path = await BaHaptics.pickLocalImage('gacha');
    if (path != null && mounted) {
      await ref.read(settingsProvider.notifier).setCustomImage('gacha', path);
      _showToast('已更新招募封面的本地自定义立绘！');
    }
  }

  Future<void> _deployCard(GachaCardItem card) async {
    if (!mounted) return;
    switch (card.kind) {
      case GachaCardKind.lesson:
        if (card.lessonId != null) {
          await Navigator.of(context).push(
            baPageRoute(LessonScreen(lessonId: card.lessonId!)),
          );
        }
      case GachaCardKind.term:
        if (card.termId != null) {
          await Navigator.of(context).push(
            baPageRoute(TermDetailScreen(termId: card.termId!)),
          );
        }
      case GachaCardKind.quiz:
        await Navigator.of(context).push(
          baPageRoute(QuizScreen(
            mode: card.roleTag != null ? 'role_drill' : 'daily_sprint',
            trackId: card.trackId,
            roleTag: card.roleTag,
            freq: card.freq,
            gachaCardId: card.id,
          )),
        );
    }
  }

  Future<void> _doPull(int count) async {
    final app = ref.read(appControllerProvider);
    final guides = ref.read(glossaryGuidesProvider).valueOrNull ?? const {};
    final gacha = ref.read(gachaProvider);

    final isFree = count == 1 && gacha.hasFreePullToday;
    final cost = isFree
        ? 0
        : (count == 1 ? GachaController.singleCost : GachaController.multiCost);

    if (gacha.pyroxenes < cost) {
      BaHaptics.quizWrong();
      _showSupplyDialog(cost);
      return;
    }

    final result = ref.read(gachaProvider.notifier).pull(
          count: count,
          tracks: app.tracks,
          glossary: app.glossary,
          guides: guides,
          useFreeIfAvailable: true,
        );
    if (result == null) {
      _showToast('题库正在同步中，请稍候再试');
      return;
    }

    final selectedToDeploy =
        await showGachaRevealCeremony(context, result: result);
    if (selectedToDeploy != null && mounted) {
      await _deployCard(selectedToDeploy);
    }
  }

  void _showPoolInspector(List<GachaCardItem> catalog, GachaPoolType pool) {
    final ssr = catalog.where((c) => c.rarity == GachaRarity.ssr).toList();
    final sr = catalog.where((c) => c.rarity == GachaRarity.sr).toList();
    final r = catalog.where((c) => c.rarity == GachaRarity.r).toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.68,
        maxChildSize: 0.9,
        minChildSize: 0.45,
        expand: false,
        builder: (_, ctrl) => Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          decoration: const BoxDecoration(
            color: BaColors.bgSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: BaColors.borderSky, width: 1.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: BaColors.borderSky,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const SchaleSkewBadge(
                    text: 'DROP RATES',
                    bg: BaColors.inkPrimary,
                    fg: SchaleTokens.electricCyan,
                    fontSize: 10,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${pool.label} · 共 ${catalog.length} 张档案',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BaColors.bgCanvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BaColors.borderSky),
                ),
                child: Text(
                  '★3 SSR 粉彩档案 (${ssr.length}张)：10 抽硬保底，含 35% 蓝转粉反转演出\n'
                  '★2 SR 金彩档案 (${sr.length}张)：高频核心面试词条与精讲微课\n'
                  '★1 R 蔚蓝档案 (${r.length}张)：基础词条与赛道专项刷题\n'
                  '重复抽到同一档案会叠加 ×N 并优先置顶，学完自动消除！',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.55,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  controller: ctrl,
                  children: [
                    Text(
                      'SSR 粉彩王牌列表（${ssr.length}）',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: SchaleTokens.ssrPink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in ssr)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: SchaleTokens.ssrSoft,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: SchaleTokens.ssrPink.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              c.title,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'SR 金彩高频列表（${sr.length}）',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFB45309),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in sr.take(36))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: SchaleTokens.srSoft,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: SchaleTokens.srGold.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              c.title,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: BaColors.inkPrimary,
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
    );
  }

  void _showSupplyDialog(int needed) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BaColors.bgSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: BaColors.borderSky, width: 1.5),
        ),
        title: const Text(
          '青辉石补给站',
          style: TextStyle(
              fontWeight: FontWeight.w900, color: BaColors.inkPrimary),
        ),
        content: Text(
          '本次招募需要 $needed 青辉石。完成微课/刷题会自动发放青辉石，也可以先领取一份夏莱紧急补给继续抽卡学习，永不卡死！',
          style: const TextStyle(
              fontSize: 13.5, height: 1.5, color: BaColors.inkSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('稍后再说'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: BaColors.brandPrimary,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(gachaProvider.notifier).claimEmergencySupply();
              BaHaptics.celebrate();
              _showToast('夏莱紧急补给已到账：+600 青辉石！');
            },
            child: const Text('领取 +600 紧急补给'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final gacha = ref.watch(gachaProvider);
    final settings = ref.watch(settingsProvider);
    final guides = ref.watch(glossaryGuidesProvider).valueOrNull ?? const {};

    final fullCatalog = GachaController.buildCatalog(
      pool: GachaPoolType.mixed,
      tracks: app.tracks,
      glossary: app.glossary,
      guides: guides,
    );
    final activeCatalog = GachaController.buildCatalog(
      pool: gacha.selectedPool,
      tracks: app.tracks,
      glossary: app.glossary,
      guides: guides,
    );
    final catalogById = {for (final c in fullCatalog) c.id: c};
    final recencyRank = <String, int>{
      for (int i = 0; i < gacha.recentIds.length; i++) gacha.recentIds[i]: i,
    };
    final allPendingCards = <GachaCardItem>[];
    for (final entry in gacha.pendingCounts.entries) {
      if (entry.value <= 0) continue;
      final item = catalogById[entry.key];
      if (item != null) {
        allPendingCards.add(item.copyWith(stackCount: entry.value));
      }
    }
    // Sort by duplicate count DESC (more pulls = closer to front!), then most recently pulled
    allPendingCards.sort((a, b) {
      final byCount = b.stackCount.compareTo(a.stackCount);
      if (byCount != 0) return byCount;
      final ra = recencyRank[a.id] ?? 99999;
      final rb = recencyRank[b.id] ?? 99999;
      return ra.compareTo(rb);
    });
    final ssrCount =
        allPendingCards.where((c) => c.rarity == GachaRarity.ssr).length;
    final srCount =
        allPendingCards.where((c) => c.rarity == GachaRarity.sr).length;
    final rCount =
        allPendingCards.where((c) => c.rarity == GachaRarity.r).length;
    final visibleCards = _albumRarityFilter == null
        ? allPendingCards
        : allPendingCards
            .where((c) => c.rarity == _albumRarityFilter)
            .toList();

    final ssrShowcase = activeCatalog
        .where((c) => c.rarity == GachaRarity.ssr)
        .take(4)
        .toList();

    final collectedCount = gacha.collectedIds.length;
    final totalCatalogCount = fullCatalog.isEmpty ? 1 : fullCatalog.length;
    final hasCustomArt = !settings.pureTerminalMode &&
        hasValidCustomImage(settings.customGachaImagePath);

    final summary = app.summary;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: BaFacetedSkyBackground(
        animated: settings.animatedSky && !settings.reducedMotion,
        child: Column(
          children: [
            BaGameTopBar(
              title: '招募',
              onHelp: () => _showPoolInspector(activeCatalog, gacha.selectedPool),
              energyDone: summary?.dailyGoalDone ?? 0,
              energyTarget: summary?.dailyGoalTarget ?? 3,
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                    children: [
                      // 1. Fig 4 Top Strip: Daily Check-In + Pool Inspector Quick Row
                      Row(
                        children: [
                          const SchaleSkewBadge(
                            text: 'PICK UP // 特选招募',
                            bg: BaColors.inkPrimary,
                            fg: SchaleTokens.electricCyan,
                          ),
                          const Spacer(),
                          if (gacha.canClaimDailyCheckIn) ...[
                            BaSpringTap(
                              onTap: () async {
                                final r = await ref
                                    .read(gachaProvider.notifier)
                                    .claimDailyCheckIn();
                                if (r > 0) {
                                  BaHaptics.celebrate();
                                  _showToast('每日报到成功！获得 +$r 青辉石');
                                }
                              },
                              scaleTo: 0.94,
                              child: const SchaleSkewBadge(
                                text: '签到 +240',
                                icon: Icons.card_giftcard_rounded,
                                bg: BaColors.sparkYellow,
                                fg: BaColors.sparkYellowInk,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          BaSpringTap(
                            onTap: () => _showPoolInspector(
                              activeCatalog,
                              gacha.selectedPool,
                            ),
                            scaleTo: 0.94,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: BaColors.borderSky),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    size: 15,
                                    color: BaColors.inkPrimary,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    '概率/卡池',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: BaColors.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                  if (_toastText != null) ...[
                    const SizedBox(height: 10),
                    SchaleSkewBox(
                      color: BaColors.correctSoft,
                      borderColor: BaColors.correctBorder,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              size: 16, color: BaColors.correct),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _toastText!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: BaColors.correct,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 200.ms).slideY(begin: -0.1),
                  ],

                  const SizedBox(height: 14),

                  // 2. Switchable 3 Skewed Banner Pool Tabs
                  Row(
                    children: [
                      for (int i = 0; i < GachaPoolType.values.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _PoolTab(
                            pool: GachaPoolType.values[i],
                            active: gacha.selectedPool == GachaPoolType.values[i],
                            onTap: () {
                              BaHaptics.selection();
                              ref
                                  .read(gachaProvider.notifier)
                                  .selectPool(GachaPoolType.values[i]);
                            },
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 3. Hero Banner Card (Custom Artwork OR Schale Blueprint + 1-Tap Upload)
                  BaCardShell(
                    radius: 24,
                    borderWidth: 1.8,
                    borderColor: BaColors.borderStrong,
                    child: Column(
                      children: [
                        SizedBox(
                          height: 226,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (hasCustomArt)
                                SchaleArtwork(
                                  customFilePath: settings.customGachaImagePath,
                                  fit: BoxFit.cover,
                                )
                              else
                                const SchaleHaloBackdrop(pinkGlow: true),

                              // Subtle readability scrim at bottom
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white.withValues(
                                          alpha: hasCustomArt ? 0.08 : 0.0),
                                      Colors.white.withValues(
                                          alpha: hasCustomArt ? 0.25 : 0.08),
                                      BaColors.inkPrimary.withValues(
                                          alpha: hasCustomArt ? 0.72 : 0.06),
                                    ],
                                  ),
                                ),
                              ),

                              // Top-left Rate-Up tag + Top-right Custom Image Button
                              Positioned(
                                left: 14,
                                top: 12,
                                right: 14,
                                child: Row(
                                  children: [
                                    const SchaleSkewBadge(
                                      text: 'PICK UP ★★★ SSR',
                                      bg: SchaleTokens.ssrPink,
                                      fg: Colors.white,
                                    ),
                                    const Spacer(),
                                    BaSpringTap(
                                      onTap: _pickGachaArt,
                                      scaleTo: 0.94,
                                      child: SchaleSkewBox(
                                        color: BaColors.bgSurface
                                            .withValues(alpha: 0.92),
                                        borderColor: BaColors.borderSky,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                                Icons.add_photo_alternate_rounded,
                                                size: 14,
                                                color: BaColors.brandPrimary),
                                            const SizedBox(width: 4),
                                            Text(
                                              hasCustomArt ? '换封面' : '传封面图',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: BaColors.inkPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Bottom Banner Title Overlay
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: 14,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      gacha.selectedPool.label,
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: hasCustomArt
                                            ? Colors.white
                                            : BaColors.inkPrimary,
                                        shadows: hasCustomArt
                                            ? [
                                                Shadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.45),
                                                  blurRadius: 8,
                                                ),
                                              ]
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      gacha.selectedPool.subtitle,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: hasCustomArt
                                            ? Colors.white
                                                .withValues(alpha: 0.92)
                                            : BaColors.inkSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        for (final s in ssrShowcase)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 9, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: hasCustomArt
                                                  ? Colors.white
                                                      .withValues(alpha: 0.9)
                                                  : BaColors.bgSurface
                                                      .withValues(alpha: 0.92),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                  color: SchaleTokens.ssrPink
                                                      .withValues(alpha: 0.55)),
                                            ),
                                            child: Text(
                                              '★ ${s.title}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: BaColors.inkPrimary,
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
                        const SchaleHazardStripe(
                          height: 5,
                          color: SchaleTokens.ssrPink,
                          opacity: 0.25,
                        ),

                        // Pity Counter + Rates Strip
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.auto_awesome_rounded,
                                      size: 15, color: SchaleTokens.ssrPink),
                                  const SizedBox(width: 6),
                                  const Text(
                                    '10 抽必出粉彩王牌 (SSR)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: BaColors.inkPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '保底 ${gacha.pityCount} / ${GachaController.pityHardCap}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: SchaleTokens.ssrPink,
                                      fontFeatures: BaColors.tabular,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              BaAnimatedProgressBar(
                                progress:
                                    gacha.pityCount / GachaController.pityHardCap,
                                height: 7,
                                trackColor: SchaleTokens.ssrSoft,
                                fillColor: SchaleTokens.ssrPink,
                              ),
                              const SizedBox(height: 14),

                              // Pull Buttons Row
                              Row(
                                children: [
                                  Expanded(
                                    child: SchaleSkewButton(
                                      label: gacha.hasFreePullToday
                                          ? '免费单抽'
                                          : '招募 1 次',
                                      subLabel: gacha.hasFreePullToday
                                          ? '今日首次免费'
                                          : '${GachaController.singleCost} 青辉石',
                                      icon: Icons.mail_rounded,
                                      fillColor: gacha.hasFreePullToday
                                          ? BaColors.correct
                                          : BaColors.brandPrimary,
                                      depthColor: gacha.hasFreePullToday
                                          ? BaColors.correctDepth
                                          : BaColors.brandPrimaryDepth,
                                      expand: true,
                                      onPressed: () => _doPull(1),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: SchaleSkewButton(
                                      label: '五连招募',
                                      subLabel:
                                          '${GachaController.multiCost} 青辉石 · 保底金/彩',
                                      icon: Icons.auto_awesome_rounded,
                                      fillColor: SchaleTokens.ssrPink,
                                      depthColor: BaColors.momoPinkDepth,
                                      showChevrons: true,
                                      expand: true,
                                      onPressed: () => _doPull(5),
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

                  const SizedBox(height: 18),

                  // 4. Priority Pending Study Queue (more duplicates = further forward, clears on completion!)
                  SchaleTechHeader(
                    code: 'QUEUE',
                    title: '待学档案队列',
                    trailing:
                        '待学 ${allPendingCards.length} · 图鉴 $collectedCount/$totalCatalogCount',
                  ),
                  if (allPendingCards.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _AlbumFilterChip(
                            label: '全部 ${allPendingCards.length}',
                            active: _albumRarityFilter == null,
                            color: BaColors.brandPrimary,
                            onTap: () =>
                                setState(() => _albumRarityFilter = null),
                          ),
                          const SizedBox(width: 7),
                          _AlbumFilterChip(
                            label: 'SSR 粉彩 $ssrCount',
                            active: _albumRarityFilter == GachaRarity.ssr,
                            color: SchaleTokens.ssrPink,
                            onTap: () => setState(
                                () => _albumRarityFilter = GachaRarity.ssr),
                          ),
                          const SizedBox(width: 7),
                          _AlbumFilterChip(
                            label: 'SR 金 $srCount',
                            active: _albumRarityFilter == GachaRarity.sr,
                            color: SchaleTokens.srGold,
                            onTap: () => setState(
                                () => _albumRarityFilter = GachaRarity.sr),
                          ),
                          const SizedBox(width: 7),
                          _AlbumFilterChip(
                            label: 'R 蓝 $rCount',
                            active: _albumRarityFilter == GachaRarity.r,
                            color: SchaleTokens.rBlue,
                            onTap: () => setState(
                                () => _albumRarityFilter = GachaRarity.r),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),

                  if (allPendingCards.isEmpty)
                    BaCardShell(
                      radius: 20,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Icon(Icons.task_alt_rounded,
                              size: 34, color: BaColors.correct),
                          const SizedBox(height: 8),
                          Text(
                            collectedCount > 0
                                ? '当前待学档案已全部清空！'
                                : '还没有拆封过档案信封',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            '点击上方「免费单抽」或「五连招募」获取学习卡；重复抽到会叠加次数自动置顶，学完即自动消卡！',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: BaColors.inkSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (visibleCards.isEmpty)
                    BaCardShell(
                      radius: 18,
                      padding: const EdgeInsets.all(18),
                      child: const Center(
                        child: Text(
                          '当前稀有度暂未收录档案，继续招募试试吧！',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: BaColors.inkSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: visibleCards.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        mainAxisExtent: 128,
                      ),
                      itemBuilder: (_, idx) {
                        final card = visibleCards[idx];
                        return _CollectedMiniCard(
                          card: card,
                          onTap: () {
                            BaHaptics.button();
                            _deployCard(card);
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
          ],
        ),
      ),
    );
  }
}

class _AlbumFilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _AlbumFilterChip({
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaSpringTap(
      onTap: () {
        BaHaptics.selection();
        onTap();
      },
      scaleTo: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
        decoration: BoxDecoration(
          color: active ? color : BaColors.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? color : BaColors.borderSky,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: active ? Colors.white : BaColors.inkSecondary,
            fontFeatures: BaColors.tabular,
          ),
        ),
      ),
    );
  }
}

class _PoolTab extends StatelessWidget {
  final GachaPoolType pool;
  final bool active;
  final VoidCallback onTap;

  const _PoolTab({
    required this.pool,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (g1, g2, tag) = switch (pool) {
      GachaPoolType.mixed => (
          const Color(0xFFFF7DB4),
          const Color(0xFFFF589A),
          '★3 综合特选',
        ),
      GachaPoolType.glossary => (
          const Color(0xFF42C3FF),
          const Color(0xFF128AFA),
          '★3 交互词典',
        ),
      GachaPoolType.quiz => (
          const Color(0xFF8B7BFF),
          const Color(0xFF5B45E0),
          '★3 面试刷题',
        ),
    };

    return BaSpringTap(
      onTap: onTap,
      scaleTo: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: active ? [g1, g2] : [Colors.white, const Color(0xFFF3F9FF)],
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFFFFE047) : BaColors.borderSky,
            width: active ? 2.0 : 1.1,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: g2.withValues(alpha: 0.34),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tag,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: active ? const Color(0xFFFFF3B0) : g2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              pool.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: active ? Colors.white : BaColors.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectedMiniCard extends StatelessWidget {
  final GachaCardItem card;
  final VoidCallback onTap;

  const _CollectedMiniCard({required this.card, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (main, soft) = switch (card.rarity) {
      GachaRarity.ssr => (SchaleTokens.ssrPink, SchaleTokens.ssrSoft),
      GachaRarity.sr => (SchaleTokens.srGold, SchaleTokens.srSoft),
      GachaRarity.r => (SchaleTokens.rBlue, SchaleTokens.rSoft),
    };

    return BaSpringTap(
      onTap: onTap,
      scaleTo: 0.96,
      child: BaCardShell(
        radius: 16,
        borderColor: main.withValues(alpha: 0.55),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SchaleSkewBadge(
                  text: card.rarity.code,
                  bg: main,
                  fg: Colors.white,
                  fontSize: 9.5,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    card.tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: main,
                    ),
                  ),
                ),
                if (card.stackCount > 1) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: BaColors.sparkYellow,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '×${card.stackCount}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        fontFeatures: BaColors.tabular,
                        color: BaColors.sparkYellowInk,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              card.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: BaColors.inkPrimary,
                height: 1.25,
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: soft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '去学习并消卡 »',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: main,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
