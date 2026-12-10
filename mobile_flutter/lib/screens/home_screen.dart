import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/update_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import '../widgets/momo_tutor_sheet.dart';
import '../widgets/schale_bgm_sheet.dart';
import 'campaign_hub_screen.dart';
import 'glossary_screen.dart';
import 'mission_stages_screen.dart';
import 'practice_screen.dart';
import 'profile_screen.dart';
import 'recruit_screen.dart';
import 'settings_screen.dart';
import 'total_assault_screen.dart';

/// 图 1 复刻：竖屏沉浸式《碧蓝档案》夏莱（SCHALE）大厅主界面
/// - 全屏自定义相册壁纸（未上传时展示 120Hz 矢量夏莱光环天穹）
/// - 左上角深蓝斜切 Lv.xx 老师名片 + 黄色 EXP 进度条
/// - 右上角今日精力 / 青辉石 / 设置 + 一键隐藏 HUD 纯赏壁纸切换
/// - 左中 2×2 快捷悬浮图标（MomoTalk / 签到簿 / 每日任务 / 壁纸换装）
/// - 底部毛玻璃斜切 4 键停靠栏（图鉴 / 招募 / 错题 / 我的）+ 右下角大号青色「任务」文件夹入口
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hideHud = false;
  int _greetingIdx = 0;
  String? _lastPinnedCapsuleSig;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(updateProvider.notifier).checkOnStartupIfNeeded();
      }
    });
  }

  void _pushPinnedStudyCapsule({
    required AppSettings settings,
    required SenseiLevelInfo levelInfo,
    required int doneCount,
    required int totalCount,
    required int pyroxenes,
    required int stars,
  }) {
    final expLabel = levelInfo.isMax
        ? 'MAX'
        : 'EXP ${levelInfo.currentLevelXp}/${levelInfo.xpNeededForNext}';
    final lvTag = levelInfo.level < 10 ? 'Lv${levelInfo.level}' : 'L${levelInfo.level}';
    BaHaptics.updateFluidCloud(
      title: 'Lv.${levelInfo.level} ${settings.senseiName} · 夏莱执勤 $doneCount/$totalCount',
      body: '$expLabel · 青辉石 $pyroxenes · ★$stars/93',
      shortChip: '$lvTag $doneCount/$totalCount',
      subText: 'SCHALE 蔚蓝智档',
      progress: (doneCount * 25).clamp(5, 100),
      maxProgress: 100,
      accentHex: '#128AFA',
      mode: 'duty',
      preferredStyle: settings.liveCardStyle,
      hyperOsFocusEnabled: settings.hyperOsFocusEnabled,
    );
  }

  static const _greetings = [
    '欢迎回到夏莱！点右下角「任务」开始今天的学习作战吧~',
    '主线 31 关词条已就绪，3 分钟轻松拿下 ★★★ 三星！',
    '总力战大厂面试 Boss 已开启，试试冲击一档白金杯！',
    '点左上角名片可以修改你的老师昵称哦~',
    '点左中「壁纸换装」可把相册里的最爱立绘设为全屏大厅！',
  ];

  ({
    bool checkInDone,
    bool stageDone,
    bool raidDone,
    bool freePullDone,
    int doneCount,
    int totalCount,
  }) _computeDailyMissions(
    AppState app,
    CampaignState campaign,
    GachaState gacha,
  ) {
    final checkInDone = !gacha.canClaimDailyCheckIn;
    final stageDone =
        campaign.stagesClearedToday >= 1 || (app.summary?.dailyGoalDone ?? 0) >= 1;
    final raidDone =
        campaign.raidsClearedToday >= 1 || (app.summary?.dailyGoalDone ?? 0) >= 2;
    final freePullDone = !gacha.hasFreePullToday;
    final doneCount = (checkInDone ? 1 : 0) +
        (stageDone ? 1 : 0) +
        (raidDone ? 1 : 0) +
        (freePullDone ? 1 : 0);
    return (
      checkInDone: checkInDone,
      stageDone: stageDone,
      raidDone: raidDone,
      freePullDone: freePullDone,
      doneCount: doneCount,
      totalCount: 4,
    );
  }

  void _openDailyMissionSheet() {
    BaHaptics.selection();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final app = ref.watch(appControllerProvider);
          final campaign = ref.watch(campaignProvider);
          final gacha = ref.watch(gachaProvider);
          final m = _computeDailyMissions(app, campaign, gacha);
          final allDone = m.doneCount >= m.totalCount;
          final canClaimChest =
              allDone && ref.read(campaignProvider.notifier).canClaimDailyAllClear;
          final chestClaimed =
              !ref.read(campaignProvider.notifier).canClaimDailyAllClear;
          final maxH = MediaQuery.of(context).size.height * 0.86;

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
              decoration: const BoxDecoration(
                color: BaColors.bgSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                border:
                    Border(top: BorderSide(color: BaColors.borderSky, width: 1.5)),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: BaColors.borderSky,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const SchaleSkewBadge(
                        text: 'DAILY MISSION',
                        bg: BaColors.inkPrimary,
                        fg: SchaleTokens.electricCyan,
                        fontSize: 10,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '今日夏莱执勤清单',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${m.doneCount} / ${m.totalCount}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: BaColors.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _DailyTaskRow(
                    title: '每日报到领取青辉石补给',
                    reward: m.checkInDone ? '今日已领 +240 青辉石' : '+240 青辉石',
                    done: m.checkInDone,
                    onGo: () async {
                      Navigator.of(ctx).pop();
                      await _handleCheckIn();
                    },
                  ),
                  const SizedBox(height: 8),
                  _DailyTaskRow(
                    title: '主线词条关卡推进 1 关',
                    reward: m.stageDone
                        ? '今日已完成 · 累计 ${campaign.totalNormalStars} ★'
                        : '累计 ${campaign.totalNormalStars} ★ · 拿三星领青辉石',
                    done: m.stageDone,
                    onGo: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        baPageRoute(const MissionStagesScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _DailyTaskRow(
                    title: '挑战 1 场「总力战」面试 Boss',
                    reward: m.raidDone
                        ? '今日已出击 · 累计通关 ${campaign.totalRaidClears} 次'
                        : '累计通关 ${campaign.totalRaidClears} 次 · 冲白金杯',
                    done: m.raidDone,
                    onGo: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        baPageRoute(const TotalAssaultScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  _DailyTaskRow(
                    title: '使用今日免费单抽扩充待学队列',
                    reward: m.freePullDone ? '今日已抽' : '今日首次免费可用',
                    done: m.freePullDone,
                    onGo: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        baPageRoute(const RecruitScreen()),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: canClaimChest
                          ? const Color(0xFFFFFBEB)
                          : BaColors.bgCanvas,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: canClaimChest
                            ? SchaleTokens.srGold
                            : BaColors.borderSky,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.card_giftcard_rounded,
                          size: 20,
                          color: canClaimChest
                              ? const Color(0xFFD97706)
                              : BaColors.inkSecondary,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            chestClaimed
                                ? '今日全勤已领 +150 💎 · +60 EXP'
                                : '全勤 4/4 可领 +150 青辉石',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                        ),
                        FilledButton(
                          onPressed: canClaimChest
                              ? () async {
                                  final backendXp =
                                      app.summary?.user.xp ?? 0;
                                  final ok = await ref
                                      .read(campaignProvider.notifier)
                                      .claimDailyAllClearReward(
                                        backendXp: backendXp,
                                      );
                                  if (ok) {
                                    await ref
                                        .read(gachaProvider.notifier)
                                        .grantStudyReward(150);
                                    BaHaptics.celebrate();
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    if (mounted) {
                                      ScaffoldMessenger.of(this.context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            '今日全勤达成！获得 +150 青辉石 · +60 EXP 💎',
                                          ),
                                          backgroundColor:
                                              BaColors.brandPrimary,
                                        ),
                                      );
                                    }
                                  }
                                }
                              : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: SchaleTokens.srGold,
                            foregroundColor: const Color(0xFF1E293B),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            chestClaimed ? '已领取' : '领全勤奖',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // One-tap ColorOS 17 Fluid Cloud Level & Daily Mission Capsule Toggle
                  Consumer(
                    builder: (_, ref2, __) {
                      final st = ref2.watch(settingsProvider);
                      final lvl = SenseiLevelInfo.fromXp(
                        (app.summary?.user.xp ?? 0) + campaign.bonusXp,
                      );
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF8FF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: st.fluidCloudStudyPinned
                                ? BaColors.brandPrimary
                                : BaColors.borderSky,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.cloud_done_rounded,
                              size: 19,
                              color: BaColors.brandPrimary,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '系统实况胶囊常驻（含等级）',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w900,
                                      color: BaColors.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    '状态栏实况显示「Lv.${lvl.level} ${m.doneCount}/${m.totalCount}」+ 锁屏四色进度卡',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: BaColors.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: st.fluidCloudStudyPinned,
                              activeThumbColor: BaColors.brandPrimary,
                              onChanged: (v) async {
                                if (v) {
                                  await BaHaptics.requestNotifPermission();
                                  await ref2
                                      .read(settingsProvider.notifier)
                                      .setFluidCloudStudyPinned(true);
                                  _pushPinnedStudyCapsule(
                                    settings: st,
                                    levelInfo: lvl,
                                    doneCount: m.doneCount,
                                    totalCount: m.totalCount,
                                    pyroxenes: gacha.pyroxenes,
                                    stars: campaign.totalNormalStars,
                                  );
                                } else {
                                  await ref2
                                      .read(settingsProvider.notifier)
                                      .setFluidCloudStudyPinned(false);
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            ),
          ),
          );
        },
      ),
    );
  }

  Future<void> _handleCheckIn() async {
    final gacha = ref.read(gachaProvider);
    if (!gacha.canClaimDailyCheckIn) {
      BaHaptics.selection();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('今日已报到领取 +240 青辉石，明天再来哦！')),
      );
      return;
    }
    final reward = await ref.read(gachaProvider.notifier).claimDailyCheckIn();
    if (reward > 0 && mounted) {
      BaHaptics.celebrate();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('签到簿报到成功！获得 +$reward 青辉石 💎'),
          backgroundColor: BaColors.brandPrimary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final settings = ref.watch(settingsProvider);
    final gacha = ref.watch(gachaProvider);
    final campaign = ref.watch(campaignProvider);
    final updateState = ref.watch(updateProvider);
    final summary = app.summary;

    final totalXp = (summary?.user.xp ?? 0) + campaign.bonusXp;
    final levelInfo = SenseiLevelInfo.fromXp(totalXp);
    final missions = _computeDailyMissions(app, campaign, gacha);
    final dailyDone = missions.doneCount;
    final dailyTarget = missions.totalCount;
    final mistakesCount = app.mistakes.length;

    // Live-sync pinned ColorOS 17 Fluid Cloud capsule whenever level / XP / missions change
    if (settings.fluidCloudStudyPinned) {
      final sig =
          '${settings.senseiName}:${levelInfo.level}:${levelInfo.currentLevelXp}:$dailyDone:${gacha.pyroxenes}:${campaign.totalNormalStars}';
      if (sig != _lastPinnedCapsuleSig) {
        _lastPinnedCapsuleSig = sig;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _pushPinnedStudyCapsule(
            settings: settings,
            levelInfo: levelInfo,
            doneCount: dailyDone,
            totalCount: dailyTarget,
            pyroxenes: gacha.pyroxenes,
            stars: campaign.totalNormalStars,
          );
        });
      }
    } else {
      _lastPinnedCapsuleSig = null;
    }
    final hasCustomLobby = !settings.pureTerminalMode &&
        hasValidCustomImage(settings.customLobbyImagePath);

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Full-Screen Immersive Lobby Wallpaper (Custom Photo OR 120Hz Schale Halo Sky)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                BaHaptics.selection();
                if (_hideHud) {
                  setState(() => _hideHud = false);
                } else {
                  setState(
                    () => _greetingIdx = (_greetingIdx + 1) % _greetings.length,
                  );
                }
              },
              child: SchaleArtwork(
                customFilePath: settings.pureTerminalMode
                    ? null
                    : settings.customLobbyImagePath,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                placeholder: const SchaleHaloBackdrop(),
              ),
            ),
          ),

          // Soft top & bottom contrast scrims (keeps HUD razor-sharp on any wallpaper)
          if (!_hideHud) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 150,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        (hasCustomLobby ? Colors.black : const Color(0xFF0F2544))
                            .withValues(alpha: hasCustomLobby ? 0.34 : 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 220,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        (hasCustomLobby ? Colors.black : const Color(0xFFD6EEFF))
                            .withValues(alpha: hasCustomLobby ? 0.45 : 0.72),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],

          // 2. Main Floating Game HUD Layer
          SafeArea(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: _hideHud ? 0.0 : 1.0,
              child: IgnorePointer(
                ignoring: _hideHud,
                child: Stack(
                  children: [
                    // TOP BAR: Top-Left Lv Card + Top-Right Resource Strip
                    Positioned(
                      top: 8,
                      left: 12,
                      right: 12,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Fig 1 Top-Left: Skewed Navy Lv.xx Card
                          Flexible(
                            child: BaSenseiLevelCard(
                              levelInfo: levelInfo,
                              senseiName: settings.senseiName,
                              onTap: () => showSenseiRenameDialog(context, ref),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Fig 1 Top-Right: Resource Strip + Hide-HUD Toggle
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _LobbyResourcePill(
                                    icon: Icons.bolt_rounded,
                                    iconColor: const Color(0xFF22C55E),
                                    text: '$dailyDone/$dailyTarget',
                                    onTap: _openDailyMissionSheet,
                                  ),
                                  const SizedBox(width: 6),
                                  _LobbyResourcePill(
                                    icon: Icons.diamond_rounded,
                                    iconColor: const Color(0xFF00B4FF),
                                    text: '${gacha.pyroxenes}',
                                    onTap: () {
                                      BaHaptics.selection();
                                      Navigator.of(context).push(
                                        baPageRoute(const RecruitScreen()),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  BaPressable(
                                    onTap: () {
                                      BaHaptics.selection();
                                      Navigator.of(context).push(
                                        baPageRoute(const SettingsScreen()),
                                      );
                                    },
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 30,
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.92),
                                            borderRadius: BorderRadius.circular(9),
                                            border: Border.all(
                                              color: BaColors.borderSky,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.settings_rounded,
                                            size: 17,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                        if (updateState.shouldShowBadge)
                                          Positioned(
                                            top: -2,
                                            right: -2,
                                            child: Container(
                                              width: 9,
                                              height: 9,
                                              decoration: BoxDecoration(
                                                color: SchaleTokens.ssrPink,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: Colors.white,
                                                  width: 1.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Fig 1 Iconic Top-Right Wallpaper Showcase Toggle (↗↙)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (app.error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xCC991B1B),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          '离线缓存',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  const Padding(
                                    padding: EdgeInsets.only(right: 6),
                                    child: SchaleLobbyBgmPill(),
                                  ),
                                  BaPressable(
                                    onTap: () {
                                      BaHaptics.selection();
                                      setState(() => _hideHud = true);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.88),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: BaColors.borderSky,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.open_in_full_rounded,
                                        size: 15,
                                        color: BaColors.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // LEFT-MID FLOATING 2x2 ACTION CLUSTER (Fig 1 MomoTalk / 签到簿 / 每日任务 / 换壁纸)
                    Positioned(
                      top: 94,
                      left: 14,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _LobbyFloatingIcon(
                                icon: Icons.chat_bubble_rounded,
                                label: 'MomoTalk',
                                iconColor: SchaleTokens.ssrPink,
                                badgeText: 'AI',
                                badgeColor: SchaleTokens.ssrPink,
                                onTap: () {
                                  BaHaptics.button();
                                  showMomoTutorSheet(
                                    context,
                                    contextTitle: 'MomoTalk · DeepSeek 随堂导师',
                                  );
                                },
                              ),
                              const SizedBox(width: 14),
                              _LobbyFloatingIcon(
                                icon: Icons.event_available_rounded,
                                label: '签到簿',
                                iconColor: const Color(0xFF0EA5E9),
                                showRedDot: gacha.canClaimDailyCheckIn,
                                onTap: _handleCheckIn,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _LobbyFloatingIcon(
                                icon: Icons.assignment_turned_in_rounded,
                                label: '每日任务',
                                iconColor: const Color(0xFF2563EB),
                                badgeText: '$dailyDone/$dailyTarget',
                                badgeColor: const Color(0xFF0284C7),
                                onTap: _openDailyMissionSheet,
                              ),
                              const SizedBox(width: 14),
                              _LobbyFloatingIcon(
                                icon: Icons.photo_library_rounded,
                                label: '壁纸换装',
                                iconColor: const Color(0xFF8B5CF6),
                                onTap: () {
                                  BaHaptics.selection();
                                  showCustomWallpaperSheet(context, ref);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // LOWER FLOATING AREA: Speech greeting + Fig 1 Mini Event Banner (总力战直达)
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 124,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Clickable Sensei greeting bubble
                          GestureDetector(
                            onTap: () {
                              BaHaptics.selection();
                              setState(
                                () => _greetingIdx =
                                    (_greetingIdx + 1) % _greetings.length,
                              );
                            },
                            child: Container(
                              key: ValueKey('lobby_g_$_greetingIdx'),
                              constraints: const BoxConstraints(maxWidth: 270),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(14),
                                  topRight: Radius.circular(14),
                                  bottomRight: Radius.circular(14),
                                  bottomLeft: Radius.circular(4),
                                ),
                                border: Border.all(
                                  color: BaColors.borderSky,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                _greetings[_greetingIdx],
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                            ).animate(key: ValueKey('lga_$_greetingIdx')).fadeIn(duration: 180.ms),
                          ),
                          const SizedBox(height: 10),
                          // Fig 1 Lower-Left Mini Event Banner Card
                          Row(
                            children: [
                              BaPressable(
                                onTap: () {
                                  BaHaptics.button();
                                  Navigator.of(context).push(
                                    baPageRoute(const TotalAssaultScreen()),
                                  );
                                },
                                child: Container(
                                  width: 196,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xE6102544),
                                        Color(0xE61D4ED8),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: SchaleTokens.electricCyan
                                          .withValues(alpha: 0.7),
                                      width: 1.3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withValues(alpha: 0.22),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.local_fire_department_rounded,
                                        color: Color(0xFFFF5C8A),
                                        size: 24,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              '总力战 · 面试 Boss',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                              ),
                                            ),
                                            Text(
                                              '4 大面试官限时冲白金 »',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: Colors.white
                                                    .withValues(alpha: 0.8),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Quick Area Progress Mini Pill
                              BaPressable(
                                onTap: () {
                                  BaHaptics.button();
                                  Navigator.of(context).push(
                                    baPageRoute(const MissionStagesScreen()),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: BaColors.borderSky,
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        '词条关卡',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: BaColors.brandPrimary,
                                        ),
                                      ),
                                      Text(
                                        '★ ${campaign.totalNormalStars} / 93',
                                        style: const TextStyle(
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
                        ],
                      ),
                    ),

                    // BOTTOM DOCK (4 Skewed Buttons) + BOTTOM-RIGHT GIANT 「任务」 FOLDER BUTTON (Exact Fig 1!)
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // Left Frosted White Dock (图鉴 / 招募 / 错题 / 我的)
                          Expanded(
                            child: Container(
                              height: 68,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.6,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: BaColors.inkPrimary
                                        .withValues(alpha: 0.16),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  _DockIconButton(
                                    icon: Icons.menu_book_rounded,
                                    label: '图鉴',
                                    color: const Color(0xFF128AFA),
                                    onTap: () {
                                      BaHaptics.selection();
                                      Navigator.of(context).push(
                                        baPageRoute(
                                          const BaGameSubScreen(
                                            title: '词典图鉴',
                                            child: GlossaryScreen(),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  _DockIconButton(
                                    icon: Icons.auto_awesome_rounded,
                                    label: '招募',
                                    color: SchaleTokens.ssrPink,
                                    showDot: gacha.hasFreePullToday,
                                    badgeCount: gacha.pendingCounts.length,
                                    onTap: () {
                                      BaHaptics.selection();
                                      Navigator.of(context).push(
                                        baPageRoute(const RecruitScreen()),
                                      );
                                    },
                                  ),
                                  _DockIconButton(
                                    icon: Icons.bolt_rounded,
                                    label: '错题',
                                    color: const Color(0xFFFF7A45),
                                    badgeCount: mistakesCount,
                                    onTap: () {
                                      BaHaptics.selection();
                                      Navigator.of(context).push(
                                        baPageRoute(
                                          const BaGameSubScreen(
                                            title: '面试刷题库',
                                            child: PracticeScreen(),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  _DockIconButton(
                                    icon: Icons.person_rounded,
                                    label: '我的',
                                    color: const Color(0xFF334155),
                                    onTap: () {
                                      BaHaptics.selection();
                                      Navigator.of(context).push(
                                        baPageRoute(
                                          const BaGameSubScreen(
                                            title: '老师档案',
                                            child: ProfileScreen(),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Bottom-Right Iconic Giant Cyan 「任务」 Folder Button (Exact Fig 1!)
                          _GiantCampaignFolderButton(
                            onTap: () {
                              BaHaptics.button();
                              Navigator.of(context).push(
                                baPageRoute(const CampaignHubScreen()),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Restore HUD floating pill when user is admiring full wallpaper
          if (_hideHud)
            Positioned(
              right: 16,
              bottom: 24,
              child: SafeArea(
                child: BaPressable(
                  onTap: () {
                    BaHaptics.selection();
                    setState(() => _hideHud = false);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC102544),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: SchaleTokens.electricCyan.withValues(alpha: 0.7),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.close_fullscreen_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                        SizedBox(width: 6),
                        Text(
                          '恢复界面',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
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

class _LobbyResourcePill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String text;
  final VoidCallback onTap;

  const _LobbyResourcePill({
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.95,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.skewX(SchaleTokens.skew),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: BaColors.borderSky, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(-SchaleTokens.skew),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: iconColor),
                const SizedBox(width: 4),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: BaColors.inkPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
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

class _LobbyFloatingIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final String? badgeText;
  final Color? badgeColor;
  final bool showRedDot;
  final VoidCallback onTap;

  const _LobbyFloatingIcon({
    required this.icon,
    required this.label,
    required this.iconColor,
    this.badgeText,
    this.badgeColor,
    this.showRedDot = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.92,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: BaColors.inkPrimary.withValues(alpha: 0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: iconColor, size: 24),
                ),
                if (badgeText != null)
                  Positioned(
                    right: -6,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5.5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor ?? const Color(0xFFFF3B6B),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white, width: 1.2),
                      ),
                      child: Text(
                        badgeText!,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                else if (showRedDot)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3B6B),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0x990F2544),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool showDot;
  final int badgeCount;
  final VoidCallback onTap;

  const _DockIconButton({
    required this.icon,
    required this.label,
    required this.color,
    this.showDot = false,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: BaPressable(
        onTap: onTap,
        scaleDown: 0.92,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 25, color: color),
                if (badgeCount > 0)
                  Positioned(
                    right: -9,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4.5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3B6B),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white, width: 1.1),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                else if (showDot)
                  Positioned(
                    right: -3,
                    top: -2,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3B6B),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: BaColors.inkPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 图 1 右下角标志性大号渐变青色「任务」文件夹按钮（带「活动进行中」粉条 + S 徽章）
class _GiantCampaignFolderButton extends StatelessWidget {
  final VoidCallback onTap;

  const _GiantCampaignFolderButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.94,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Floating pink ribbon ("活动进行中", Fig 1!)
          Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(SchaleTokens.skew),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF9CC9), Color(0xFFFF6FAE)],
                ),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Colors.white, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: SchaleTokens.ssrPink.withValues(alpha: 0.38),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.skewX(-SchaleTokens.skew),
                child: const Text(
                  '总力战开放中',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          // Cyan folder + dark navy bottom "任务" strip (buffered padding + foreground border = zero corner clip!)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.skewX(-0.12),
              child: Container(
                width: 98,
                height: 76,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF128AFA).withValues(alpha: 0.45),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white, width: 2.2),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF7BE8FF), Color(0xFF18A6FF)],
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.skewX(0.12),
                            child: const Text(
                              'S',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                fontStyle: FontStyle.italic,
                                color: Colors.white,
                                height: 1.0,
                                shadows: [
                                  Shadow(
                                    color: Color(0x440F2544),
                                    blurRadius: 6,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 4.5),
                        color: const Color(0xFF18335C),
                        alignment: Alignment.center,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.skewX(0.12),
                          child: const Text(
                            '任务',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _DailyTaskRow extends StatelessWidget {
  final String title;
  final String reward;
  final bool done;
  final VoidCallback onGo;

  const _DailyTaskRow({
    required this.title,
    required this.reward,
    required this.done,
    required this.onGo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: BaColors.bgCanvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: done ? const Color(0xFF34D399) : BaColors.borderSky,
        ),
      ),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 20,
            color: done ? const Color(0xFF10B981) : BaColors.brandPrimary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: BaColors.inkPrimary,
                  ),
                ),
                Text(
                  reward,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: BaColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.tonal(
            onPressed: onGo,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              done ? '查看' : '前往',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
