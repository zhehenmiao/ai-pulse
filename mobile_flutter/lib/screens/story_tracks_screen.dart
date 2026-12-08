import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import 'lesson_screen.dart';
import 'quiz_screen.dart';

/// 图 2「剧情」面板对应页面：8 大 AI 赛道 · 16 节系统精讲微课（学园与技术的故事）
class StoryTracksScreen extends ConsumerStatefulWidget {
  const StoryTracksScreen({super.key});

  @override
  ConsumerState<StoryTracksScreen> createState() => _StoryTracksScreenState();
}

class _StoryTracksScreenState extends ConsumerState<StoryTracksScreen> {
  static const _roles = ['全部', 'Agent工程', '算法底层', '推理部署', 'RAG实战', '系统设计'];
  String _roleFilter = '全部';

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final summary = app.summary;
    final visibleTracks = _roleFilter == '全部'
        ? app.tracks
        : app.tracks.where((t) => t.roleFocus == _roleFilter).toList();

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: BaFacetedSkyBackground(
        animated: false,
        child: Column(
          children: [
            BaGameTopBar(
              title: '剧情 · 系统精讲课',
              energyDone: summary?.dailyGoalDone ?? 0,
              energyTarget: summary?.dailyGoalTarget ?? 3,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _roles.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final role = _roles[i];
                        final active = _roleFilter == role;
                        return BaPressable(
                          onTap: () {
                            BaHaptics.selection();
                            setState(() => _roleFilter = role);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? BaColors.inkPrimary
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: active
                                    ? SchaleTokens.electricCyan
                                    : BaColors.borderSky,
                              ),
                            ),
                            child: Text(
                              role,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: active
                                    ? Colors.white
                                    : BaColors.inkPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (int idx = 0; idx < visibleTracks.length; idx++) ...[
                    _StoryTrackCard(
                      chapterNum: idx + 1,
                      track: visibleTracks[idx],
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryTrackCard extends StatelessWidget {
  final int chapterNum;
  final dynamic track;

  const _StoryTrackCard({
    required this.chapterNum,
    required this.track,
  });

  @override
  Widget build(BuildContext context) {
    final lessons = track.lessons as List;
    final doneCount = lessons.where((l) => l.status == 'completed').length;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BaColors.borderSky, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: BaColors.brandPrimary.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SchaleSkewBadge(
                text: 'VOL.0$chapterNum · ${track.roleFocus}',
                bg: BaColors.inkPrimary,
                fg: SchaleTokens.electricCyan,
                fontSize: 9.5,
              ),
              const Spacer(),
              Text(
                '$doneCount / ${lessons.length} 话已读',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: BaColors.brandPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            track.title as String,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: BaColors.inkPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            track.subtitle as String,
            style: const TextStyle(
              fontSize: 12.5,
              color: BaColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < lessons.length; i++) ...[
            _StoryEpisodeRow(
              index: i + 1,
              lesson: lessons[i],
            ),
            if (i < lessons.length - 1) const SizedBox(height: 8),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                BaHaptics.selection();
                Navigator.of(context).push(
                  baPageRoute(
                    QuizScreen(
                      mode: 'role_drill',
                      trackId: track.id as String,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.bolt_rounded, size: 16),
              label: const Text(
                '本章赛道专项演练',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoryEpisodeRow extends StatelessWidget {
  final int index;
  final dynamic lesson;

  const _StoryEpisodeRow({required this.index, required this.lesson});

  @override
  Widget build(BuildContext context) {
    final completed = lesson.status == 'completed';
    return BaPressable(
      onTap: () {
        BaHaptics.button();
        Navigator.of(context).push(
          baPageRoute(LessonScreen(lessonId: lesson.id as String)),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: BaColors.bgCanvas,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: completed ? const Color(0xFF34D399) : BaColors.borderSky,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: completed
                    ? const Color(0xFF10B981)
                    : BaColors.brandPrimary,
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: completed
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 17)
                  : Text(
                      '0$index',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.title as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: BaColors.inkPrimary,
                    ),
                  ),
                  Text(
                    '${lesson.estimatedMinutes} 分钟 · ${lesson.questionCount} 道随堂测 · +${lesson.xpReward} XP',
                    style: const TextStyle(
                      fontSize: 11,
                      color: BaColors.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.play_circle_fill_rounded,
              color: BaColors.brandPrimary,
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}
