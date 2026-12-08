import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import '../widgets/momo_tutor_sheet.dart';
import 'interactive_lab_screen.dart';
import 'mission_stages_screen.dart';
import 'practice_screen.dart';
import 'quiz_screen.dart';
import 'recruit_screen.dart';
import 'story_tracks_screen.dart';
import 'total_assault_screen.dart';

/// 图 2 复刻：「任务」一级作战枢纽（任务室壁纸 + 哼哼~♬ 互动气泡 + 8 大斜切毛玻璃作战面板）
class CampaignHubScreen extends ConsumerStatefulWidget {
  const CampaignHubScreen({super.key});

  @override
  ConsumerState<CampaignHubScreen> createState() => _CampaignHubScreenState();
}

class _CampaignHubScreenState extends ConsumerState<CampaignHubScreen> {
  static const _quotes = [
    '哼哼~♬ 老师今天打算先攻略哪一关词条呢？',
    '主线 31 关全三星会盖上红色 complete! 印章哦！',
    '总力战 4 位面试官 Boss 已就位，冲个白金奖杯吧！',
    '错题本里的「悬赏通缉」清掉能拿双倍踏实感~',
    '学园交流会里藏着 16 个 120Hz 原理动画实验室！',
    '点右上角换图可以把你最喜欢的照片设成任务室背景~',
  ];

  int _quoteIdx = 0;

  void _cycleQuote() {
    BaHaptics.selection();
    setState(() => _quoteIdx = (_quoteIdx + 1) % _quotes.length);
  }

  Future<void> _pickCampaignArt() async {
    final path = await BaHaptics.pickLocalImage('campaign');
    if (path != null && mounted) {
      await ref.read(settingsProvider.notifier).setCustomImage('campaign', path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final campaign = ref.watch(campaignProvider);
    final gacha = ref.watch(gachaProvider);
    final settings = ref.watch(settingsProvider);
    final summary = app.summary;

    final areas = CampaignController.buildAreas(app.glossary);
    final maxNormalStars = areas.fold<int>(0, (s, a) => s + a.maxStars);
    final earnedNormalStars = campaign.totalNormalStars;
    // Find current active Area (first area not yet 3-starred)
    int currentAreaIdx = 0;
    for (int i = 0; i < areas.length; i++) {
      if (campaign.areaEarnedStars(areas[i], hard: false) < areas[i].maxStars) {
        currentAreaIdx = i;
        break;
      }
      currentAreaIdx = i;
    }
    final currentAreaLabel = areas.isNotEmpty
        ? '${areas[currentAreaIdx].code} · ${areas[currentAreaIdx].themeName}'
        : 'Area 1 · 入门基石';

    final totalLessons = summary?.totalLessonsCount ?? 16;
    final doneLessons = summary?.completedLessonsCount ?? 0;
    final mistakesCount = app.mistakes.length;
    final pendingGachaCount = gacha.pendingCounts.length;

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: Stack(
        children: [
          // Full-bleed Campaign Room Backdrop (Custom gallery image OR sunlit classroom vector)
          Positioned.fill(
            child: SchaleArtwork(
              customFilePath: settings.pureTerminalMode
                  ? null
                  : settings.customCampaignImagePath,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              placeholder: const BaClassroomBackdrop(),
            ),
          ),
          // Soft luminous veil toward lower panels for crisp BA readability
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.28, 0.56, 1.0],
                  colors: [
                    Colors.white.withValues(alpha: 0.08),
                    Colors.white.withValues(alpha: 0.16),
                    const Color(0xD8EAF6FF),
                    const Color(0xF2EAF6FF),
                  ],
                ),
              ),
            ),
          ),
          Column(
            children: [
              BaGameTopBar(
                title: '任务',
                energyDone: summary?.dailyGoalDone ?? 0,
                energyTarget: summary?.dailyGoalTarget ?? 3,
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
                  children: [
                    // Upper Showcase Stage (Fig 2 left classroom + speech bubble)
                    SizedBox(
                      height: 152,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: _cycleQuote,
                            ),
                          ),
                          // Top-right quick art swap pill
                          Positioned(
                            top: 2,
                            right: 2,
                            child: BaPressable(
                              onTap: _pickCampaignArt,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xC8102544),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                    color: SchaleTokens.electricCyan
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.photo_library_rounded,
                                      size: 13,
                                      color: SchaleTokens.electricCyan,
                                    ),
                                    SizedBox(width: 5),
                                    Text(
                                      '换任务室壁纸',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Iconic Arona-style speech bubble ("哼哼~♬")
                          Positioned(
                            left: 6,
                            bottom: 10,
                            right: 24,
                            child: GestureDetector(
                              onTap: _cycleQuote,
                              child: Align(
                                alignment: Alignment.bottomLeft,
                                child: Container(
                                  key: ValueKey('quote_$_quoteIdx'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.94),
                                    borderRadius: const BorderRadius.only(
                                      topLeft: Radius.circular(16),
                                      topRight: Radius.circular(16),
                                      bottomRight: Radius.circular(16),
                                      bottomLeft: Radius.circular(4),
                                    ),
                                    border: Border.all(
                                      color: BaColors.borderSky,
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: BaColors.brandPrimary
                                            .withValues(alpha: 0.16),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.music_note_rounded,
                                        size: 16,
                                        color: BaColors.brandPrimary,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _quotes[_quoteIdx],
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ).animate(key: ValueKey('qa_$_quoteIdx')).fadeIn(duration: 180.ms).scale(
                                      begin: const Offset(0.95, 0.95),
                                      end: const Offset(1, 1),
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ROW 1: Two Big Skewed Hero Panels (任务 + 剧情, Fig 2 top row!)
                    Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: _SkewHeroTile(
                            title: '任务',
                            subtitle: currentAreaLabel,
                            badgeText: '★ $earnedNormalStars/$maxNormalStars',
                            gradient: const [
                              Color(0xFF4CC6FF),
                              Color(0xFF128AFA),
                            ],
                            icon: Icons.map_rounded,
                            onTap: () {
                              BaHaptics.button();
                              Navigator.of(context).push(
                                baPageRoute(
                                  MissionStagesScreen(
                                    initialAreaIndex: currentAreaIdx,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: _SkewHeroTile(
                            title: '剧情',
                            subtitle: '系统精讲 $doneLessons/$totalLessons 课',
                            badgeText: '8 大赛道',
                            gradient: const [
                              Color(0xFF7B9CFF),
                              Color(0xFF4F46E5),
                            ],
                            icon: Icons.menu_book_rounded,
                            onTap: () {
                              BaHaptics.button();
                              Navigator.of(context).push(
                                baPageRoute(const StoryTracksScreen()),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // PLATE A: 日常演练 3 条斜切卡 (悬赏通缉 / 特殊任务 / 学园交流会, Fig 2 bottom-left!)
                    _FrostedTacticalGroup(
                      label: 'DAILY OPS // 日常演练',
                      child: Column(
                        children: [
                          _SkewDailyStrip(
                            title: '悬赏通缉',
                            subtitle: mistakesCount > 0
                                ? '清剿 $mistakesCount 道待消灭面试错题'
                                : '当前无待清剿错题 · 前往刷题侦察',
                            icon: Icons.gps_fixed_rounded,
                            accent: const Color(0xFFFF6B4A),
                            badgeText: mistakesCount > 0 ? '$mistakesCount' : null,
                            onTap: () {
                              BaHaptics.button();
                              if (mistakesCount > 0) {
                                Navigator.of(context).push(
                                  baPageRoute(
                                    const QuizScreen(mode: 'mistakes'),
                                  ),
                                );
                              } else {
                                Navigator.of(context).push(
                                  baPageRoute(
                                    const BaGameSubScreen(
                                      title: '悬赏通缉 · 刷题与错题本',
                                      child: PracticeScreen(),
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          _SkewDailyStrip(
                            title: '特殊任务',
                            subtitle: pendingGachaCount > 0
                                ? '消化抽卡待学队列（$pendingGachaCount 张待学档案）'
                                : '前往招募抽卡构建今日学习队列',
                            icon: Icons.auto_awesome_rounded,
                            accent: const Color(0xFF0EA5E9),
                            badgeText: pendingGachaCount > 0
                                ? '$pendingGachaCount'
                                : null,
                            onTap: () {
                              BaHaptics.button();
                              Navigator.of(context).push(
                                baPageRoute(const RecruitScreen()),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          _SkewDailyStrip(
                            title: '学园交流会',
                            subtitle: '16 个 120Hz 交互式 AI 原理动画实验室',
                            icon: Icons.science_rounded,
                            accent: SchaleTokens.ssrPink,
                            eventRibbon: '活动进行中',
                            onTap: () {
                              BaHaptics.button();
                              Navigator.of(context).push(
                                baPageRoute(const InteractiveLabScreen()),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PLATE B: 高难竞技区 (总力战 / 综合战术考试 / 大决战, Fig 2 bottom-right!)
                    _FrostedTacticalGroup(
                      label: 'ENDGAME RAID // 大厂面试高难战区',
                      child: Column(
                        children: [
                          // Featured Full-width Total Assault Card
                          _SkewRaidHeroTile(
                            title: '总力战',
                            englishTag: 'TOTAL ASSAULT · 面试 Boss 战',
                            subtitle:
                                '4 位大厂面试官 Boss · Normal~Insane 五档限时破盾拿白金杯',
                            clearCount: campaign.totalRaidClears,
                            onTap: () {
                              BaHaptics.button();
                              Navigator.of(context).push(
                                baPageRoute(const TotalAssaultScreen()),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _SkewSubRaidTile(
                                  title: '综合战术考试',
                                  subtitle: '5 大岗位专项模考',
                                  icon: Icons.fact_check_rounded,
                                  gradient: const [
                                    Color(0xFF289BFF),
                                    Color(0xFF1D4ED8),
                                  ],
                                  onTap: () {
                                    BaHaptics.button();
                                    Navigator.of(context).push(
                                      baPageRoute(
                                        const BaGameSubScreen(
                                          title: '综合战术考试 · 岗位模考',
                                          child: PracticeScreen(),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _SkewSubRaidTile(
                                  title: '大决战',
                                  subtitle: 'AI 面试官语音追问',
                                  icon: Icons.record_voice_over_rounded,
                                  gradient: const [
                                    Color(0xFFFF6FAE),
                                    Color(0xFF9333EA),
                                  ],
                                  onTap: () {
                                    BaHaptics.button();
                                    showMomoTutorSheet(
                                      context,
                                      contextTitle: '大决战 · DeepSeek 面试官连环追问',
                                      initialPersona: TutorPersona.interviewer,
                                    );
                                  },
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
            ],
          ),
        ],
      ),
    );
  }
}

class _FrostedTacticalGroup extends StatelessWidget {
  final String label;
  final Widget child;

  const _FrostedTacticalGroup({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.9),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: BaColors.brandPrimary.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.9,
                  color: BaColors.inkSecondary,
                ),
              ),
              const Spacer(),
              const Text(
                '△ × + ○',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _SkewHeroTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String badgeText;
  final List<Color> gradient;
  final IconData icon;
  final VoidCallback onTap;

  const _SkewHeroTile({
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.gradient,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.96,
      child: Container(
        height: 112,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: gradient.last.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradient,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -6,
                        bottom: -8,
                        child: Icon(
                          icon,
                          size: 62,
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 10,
                        child: SchaleSkewBadge(
                          text: badgeText,
                          bg: Colors.black.withValues(alpha: 0.28),
                          fg: Colors.white,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(11, 7, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: BaColors.inkSecondary,
                      ),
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
}

class _SkewDailyStrip extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String? badgeText;
  final String? eventRibbon;
  final VoidCallback onTap;

  const _SkewDailyStrip({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    this.badgeText,
    this.eventRibbon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.97,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accent, size: 21),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                      if (eventRibbon != null) ...[
                        const SizedBox(width: 7),
                        SchaleSkewBadge(
                          text: eventRibbon!,
                          bg: SchaleTokens.ssrPink,
                          fg: Colors.white,
                          fontSize: 9,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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
            if (badgeText != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badgeText!,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              color: BaColors.inkSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _SkewRaidHeroTile extends StatelessWidget {
  final String title;
  final String englishTag;
  final String subtitle;
  final int clearCount;
  final VoidCallback onTap;

  const _SkewRaidHeroTile({
    required this.title,
    required this.englishTag,
    required this.subtitle,
    required this.clearCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.97,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF10223E), Color(0xFF1D3B6E)],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: SchaleTokens.electricCyan.withValues(alpha: 0.7),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F2544).withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF4D6D), Color(0xFF00C2FF)],
                ),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.local_fire_department_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SchaleSkewBadge(
                        text: clearCount > 0 ? '已通关 $clearCount 次' : 'HOT',
                        bg: const Color(0xFFFF3B6B),
                        fg: Colors.white,
                        fontSize: 9,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    englishTag,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: SchaleTokens.electricCyan,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: SchaleTokens.electricCyan,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

class _SkewSubRaidTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _SkewSubRaidTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      scaleDown: 0.96,
      child: Container(
        height: 88,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: gradient.last.withValues(alpha: 0.24),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -6,
              bottom: -6,
              child: Icon(
                icon,
                size: 52,
                color: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.85),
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
