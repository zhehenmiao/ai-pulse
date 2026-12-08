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
import '../widgets/ba_schale_ui.dart';
import '../widgets/momo_tutor_sheet.dart';
import 'lesson_screen.dart';
import 'quiz_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final ValueChanged<int> onSwitchTab;
  const HomeScreen({super.key, required this.onSwitchTab});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _roles = ['全部', 'Agent工程', '算法底层', '推理部署', 'RAG实战', '系统设计'];
  String _roleFilter = '全部';

  Future<void> _pickLobbyArt() async {
    final path = await BaHaptics.pickLocalImage('lobby');
    if (path != null && mounted) {
      await ref.read(settingsProvider.notifier).setCustomImage('lobby', path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final settings = ref.watch(settingsProvider);
    final gacha = ref.watch(gachaProvider);
    final summary = app.summary;
    final tracks = app.tracks;

    final visibleTracks = _roleFilter == '全部'
        ? tracks
        : tracks.where((t) => t.roleFocus == _roleFilter).toList();

    final totalQuestions = tracks.fold<int>(
      0,
      (sum, t) => sum + t.lessons.fold<int>(0, (s, l) => s + l.questionCount),
    );

    ({TrackItem track, LessonSummary lesson})? nextPair;
    final targetId = summary?.nextRecommendedLessonId;
    for (final t in tracks) {
      for (final l in t.lessons) {
        if (targetId != null && l.id == targetId) {
          nextPair = (track: t, lesson: l);
          break;
        }
      }
      if (nextPair != null) break;
    }
    if (nextPair == null && tracks.isNotEmpty && tracks.first.lessons.isNotEmpty) {
      nextPair = (track: tracks.first, lesson: tracks.first.lessons.first);
    }

    final dailyDone = summary?.dailyGoalDone ?? 0;
    final dailyTarget = summary?.dailyGoalTarget ?? 3;
    final dailyProgress =
        dailyTarget > 0 ? (dailyDone / dailyTarget).clamp(0.0, 1.0) : 0.0;

    return BaFacetedSkyBackground(
      animated: settings.animatedSky,
      child: Stack(
        children: [
          SafeArea(
            child: RefreshIndicator(
              color: BaColors.brandPrimary,
              onRefresh: () => ref.read(appControllerProvider.notifier).refreshAll(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 96),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Schale Terminal Header HUD
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        SchaleSkewBadge(
                                          text: 'SCHALE',
                                          bg: BaColors.inkPrimary,
                                          fg: SchaleTokens.electricCyan,
                                          fontSize: 9.5,
                                        ),
                                        SizedBox(width: 7),
                                        Text(
                                          '智阶',
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            color: BaColors.inkPrimary,
                                            letterSpacing: -0.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${totalQuestions > 0 ? totalQuestions : 105} 题 · ${summary?.totalTermsCount ?? 66} 词条 · ${summary?.user.xp ?? 0} XP',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: BaColors.inkSecondary,
                                        fontFeatures: BaColors.tabular,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _StatPill(
                                icon: Icons.local_fire_department_rounded,
                                value: '${summary?.user.streakDays ?? 0}',
                                bg: BaColors.sparkYellowSoft,
                                border: BaColors.sparkYellowBorder,
                                fg: BaColors.sparkYellowInk,
                              ),
                              const SizedBox(width: 7),
                              SchalePyroxenePill(
                                amount: gacha.pyroxenes,
                                compact: true,
                                onTap: () => widget.onSwitchTab(1),
                              ),
                            ],
                          ),

                          if (app.error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: BaColors.wrongSoft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: BaColors.wrongBorder),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      app.error!,
                                      style: const TextStyle(
                                          fontSize: 12.5, color: BaColors.wrong),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => widget.onSwitchTab(4),
                                    child: const Text('联调设置'),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 14),

                          // Vertical Schale Lobby Visual Card + Quick Gacha Recruitment Entry
                          if (!settings.pureTerminalMode) ...[
                            _buildLobbyShowcase(
                              context,
                              settings: settings,
                              gacha: gacha,
                            )
                                .animate()
                                .fadeIn(duration: 260.ms)
                                .slideY(
                                    begin: 0.05,
                                    end: 0,
                                    curve: Curves.easeOutCubic),
                            const SizedBox(height: 14),
                          ],

                          // Daily Focus Hero Card
                          if (nextPair != null)
                            _buildHeroCard(
                              context,
                              nextPair.track,
                              nextPair.lesson,
                              dailyDone,
                              dailyTarget,
                              dailyProgress,
                            )
                                .animate()
                                .fadeIn(duration: 320.ms)
                                .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic)
                          else if (app.loading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(
                                child: CircularProgressIndicator(
                                    color: BaColors.brandPrimary),
                              ),
                            ),

                          const SizedBox(height: 14),

                          // Glossary Quick Access Banner
                          BaSpringTap(
                            onTap: () => widget.onSwitchTab(3),
                            child: BaCardShell(
                              radius: 20,
                              padding: const EdgeInsets.all(15),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: BaColors.brandSoft,
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(color: BaColors.borderSky),
                                    ),
                                    child: const Icon(Icons.style_rounded,
                                        color: BaColors.brandPrimary, size: 21),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'AI / Agent 专业名词 3D 翻卡词典',
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            color: BaColors.inkPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'KV Cache · GRPO · MCP · A2A · LangGraph（已掌握 ${summary?.masteredTermsCount ?? 0}/${summary?.totalTermsCount ?? 66}）',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: BaColors.inkSecondary,
                                            fontFeatures: BaColors.tabular,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_rounded,
                                      size: 18, color: BaColors.brandAccent),
                                ],
                              ),
                            ),
                          )
                              .animate()
                              .fadeIn(delay: 90.ms, duration: 300.ms)
                              .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),

                          const SizedBox(height: 22),

                          SchaleTechHeader(
                            code: 'SECTORS',
                            title: '8 大面试进阶赛道',
                            trailing:
                                '${summary?.completedLessonsCount ?? 0}/${summary?.totalLessonsCount ?? 16} 课已通关',
                          ),
                          const SizedBox(height: 10),

                          // Role Filter Chips
                          SizedBox(
                            height: 38,
                            child: BaHorizontalFade(
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.only(right: 26),
                                itemCount: _roles.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 8),
                                itemBuilder: (_, idx) {
                                  final r = _roles[idx];
                                  final active = _roleFilter == r;
                                  return GestureDetector(
                                    onTap: () {
                                      BaHaptics.selection();
                                      setState(() => _roleFilter = r);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? BaColors.brandPrimary
                                            : BaColors.bgSurface,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: active
                                              ? BaColors.brandPrimary
                                              : BaColors.borderSky,
                                        ),
                                      ),
                                      child: Text(
                                        r,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: active
                                              ? BaColors.inkInverse
                                              : BaColors.inkSecondary,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Track Cards
                          for (int i = 0; i < visibleTracks.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _buildTrackCard(context, visibleTracks[i])
                                  .animate(key: ValueKey('${_roleFilter}_${visibleTracks[i].id}'))
                                  .fadeIn(delay: (55 * i.clamp(0, 6)).ms, duration: 280.ms)
                                  .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Gently Floating MomoTalk Pink FAB (isolated repaint boundary for 120fps)
          Positioned(
            right: 18,
            bottom: 18,
            child: RepaintBoundary(
              child: BaSpringTap(
                scaleTo: 0.94,
                onTap: () => showMomoTutorSheet(
                  context,
                  contextTitle: 'AI Agent 面试规划与模拟一面',
                  initialPersona: settings.defaultPersona,
                ),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: BaColors.momoPink,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: BaColors.floatingShadow,
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.favorite_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 7),
                      Text(
                        'MomoTalk 助教',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .moveY(begin: 0, end: -5, duration: 1800.ms, curve: Curves.easeInOutSine),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLobbyShowcase(
    BuildContext context, {
    required AppSettings settings,
    required GachaState gacha,
  }) {
    final hasArt = hasValidCustomImage(settings.customLobbyImagePath);
    return BaCardShell(
      radius: 24,
      borderColor: BaColors.borderStrong,
      borderWidth: 1.6,
      child: Column(
        children: [
          SizedBox(
            height: 204,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasArt)
                  SchaleArtwork(
                    customFilePath: settings.customLobbyImagePath,
                    fit: BoxFit.cover,
                  )
                else
                  const SchaleHaloBackdrop(),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        BaColors.inkPrimary
                            .withValues(alpha: hasArt ? 0.68 : 0.08),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  top: 12,
                  right: 14,
                  child: Row(
                    children: [
                      const SchaleSkewBadge(
                        text: 'LOBBY // 指挥大厅',
                        bg: BaColors.inkPrimary,
                        fg: SchaleTokens.electricCyan,
                        fontSize: 9.5,
                      ),
                      const Spacer(),
                      BaSpringTap(
                        onTap: _pickLobbyArt,
                        scaleTo: 0.94,
                        child: SchaleSkewBox(
                          color: BaColors.bgSurface.withValues(alpha: 0.92),
                          borderColor: BaColors.borderSky,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add_photo_alternate_rounded,
                                  size: 14, color: BaColors.brandPrimary),
                              const SizedBox(width: 4),
                              Text(
                                hasArt ? '换看板图' : '上传看板图',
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
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: BaColors.bgSurface
                          .withValues(alpha: hasArt ? 0.92 : 0.96),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BaColors.borderSky),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                gacha.hasFreePullToday
                                    ? '老师，今日免费档案招募信封已送达！'
                                    : '不知道先学什么？抽一张考点档案直接出击！',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hasArt
                                    ? '手写签字拆封蓝/金/粉彩档案卡 · 抽到哪张学哪张'
                                    : '支持右上角从手机相册上传你喜欢的看板立绘',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: BaColors.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        SchaleSkewButton(
                          label: gacha.hasFreePullToday ? '免费抽卡' : '去招募',
                          icon: Icons.auto_awesome_rounded,
                          fillColor: SchaleTokens.ssrPink,
                          depthColor: BaColors.momoPinkDepth,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 13, vertical: 9),
                          onPressed: () => widget.onSwitchTab(1),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SchaleHazardStripe(height: 5, opacity: 0.22),
        ],
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    TrackItem track,
    LessonSummary lesson,
    int dailyDone,
    int dailyTarget,
    double dailyProgress,
  ) {
    return BaCardShell(
      radius: 26,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SchaleSkewBadge(
                      text: 'DAILY MISSION',
                      bg: BaColors.brandPrimary,
                      fg: Colors.white,
                      fontSize: 10.5,
                    ),
                    Text(
                      '已完成 $dailyDone/$dailyTarget 单元',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: BaColors.inkSecondary,
                        fontFeatures: BaColors.tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                BaAnimatedProgressBar(
                  progress: dailyDone > 0 ? dailyProgress.clamp(0.08, 1.0) : 0,
                  fillColor: BaColors.brandAccent,
                ),
                const SizedBox(height: 16),
                Text(
                  '${track.roleFocus} · ${track.title}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: BaColors.brandAccent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lesson.title,
                  style: const TextStyle(
                    fontSize: 20,
                    height: 1.35,
                    fontWeight: FontWeight.w900,
                    color: BaColors.inkPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  lesson.subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: BaColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MetaChip(
                      icon: Icons.schedule_rounded,
                      text: '${lesson.estimatedMinutes} 分钟精读',
                    ),
                    _MetaChip(
                      text: '${lesson.questionCount} 道面试题 · +${lesson.xpReward} XP',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: BaTactileButton(
                    label: lesson.status == 'reading_done'
                        ? '进入随堂面试测验'
                        : '开始今日微课学习',
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () {
                      Navigator.of(context).push(
                        baPageRoute(
                          lesson.status == 'reading_done'
                              ? QuizScreen(mode: 'lesson', lessonId: lesson.id)
                              : LessonScreen(lessonId: lesson.id),
                        ),
                      );
                    },
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildTrackCard(BuildContext context, TrackItem track) {
    final isHot = track.level == '面试高频';
    return BaCardShell(
      radius: 24,
      child: Column(
        children: [
          Container(
            color: BaColors.bgSubtle,
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: BaColors.bgSurface,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: BaColors.borderSky),
                  ),
                  child: Icon(baTrackIcon(track.icon),
                      color: BaColors.brandAccent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              track.title,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isHot
                                  ? BaColors.sparkYellowSoft
                                  : BaColors.bgSurface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isHot
                                    ? BaColors.sparkYellowBorder
                                    : BaColors.borderSky,
                              ),
                            ),
                            child: Text(
                              track.level,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: isHot
                                    ? BaColors.sparkYellowInk
                                    : BaColors.brandPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        track.subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          color: BaColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: BaColors.borderSubtle),
          for (int i = 0; i < track.lessons.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: BaColors.borderSubtle),
            _buildLessonRow(context, track.lessons[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildLessonRow(BuildContext context, LessonSummary lesson) {
    final isCompleted = lesson.status == 'completed';
    final isReading = lesson.status == 'reading_done';

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        splashColor: BaColors.brandSoft,
        highlightColor: BaColors.bgSubtle,
        onTap: () {
          BaHaptics.button();
          Navigator.of(context).push(
            baPageRoute(LessonScreen(lessonId: lesson.id)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? BaColors.correct
                      : isReading
                          ? BaColors.sparkYellowSoft
                          : BaColors.brandSoft,
                  border: Border.all(
                    color: isCompleted
                        ? BaColors.correct
                        : isReading
                            ? BaColors.sparkYellow
                            : BaColors.borderSky,
                    width: 1.5,
                  ),
                ),
                child: isCompleted
                    ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                    : Text(
                        '${lesson.order}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          fontFeatures: BaColors.tabular,
                          color: isReading
                              ? BaColors.sparkYellowInk
                              : BaColors.brandPrimary,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${lesson.estimatedMinutes} 分钟 · ${lesson.questionCount} 道面试题'
                      '${isCompleted && lesson.bestScore != null ? ' · 最高 ${lesson.bestScore}%' : isReading ? ' · 已读完，去测验' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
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
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color bg;
  final Color border;
  final Color fg;

  const _StatPill({
    required this.icon,
    required this.value,
    required this.bg,
    required this.border,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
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

class _MetaChip extends StatelessWidget {
  final IconData? icon;
  final String text;
  const _MetaChip({this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: BaColors.bgSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: BaColors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: BaColors.brandAccent),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: BaColors.inkSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
