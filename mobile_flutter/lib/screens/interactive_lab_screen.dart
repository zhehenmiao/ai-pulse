import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_provider.dart';
import '../providers/glossary_guide_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import 'term_detail_screen.dart';

/// 图 2「学园交流会」面板对应页面：16 个 120Hz 交互式 AI 原理动画实验室直达
class InteractiveLabScreen extends ConsumerWidget {
  const InteractiveLabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final guides = ref.watch(glossaryGuidesProvider).valueOrNull ?? const {};
    final summary = app.summary;

    final demoTerms = app.glossary
        .where((t) => guides[t.id]?.hasInteractiveDemo ?? false)
        .toList();

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: BaFacetedSkyBackground(
        animated: false,
        child: Column(
          children: [
            BaGameTopBar(
              title: '学园交流会 · 交互实验室',
              energyDone: summary?.dailyGoalDone ?? 0,
              energyTarget: summary?.dailyGoalTarget ?? 3,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF102849), Color(0xFF19457A)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: SchaleTokens.electricCyan.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: SchaleTokens.ssrPink.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: SchaleTokens.ssrPink),
                          ),
                          child: const Icon(
                            Icons.auto_awesome_motion_rounded,
                            color: SchaleTokens.ssrPink,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SchaleSkewBadge(
                                text: '120Hz INTERACTIVE LAB',
                                bg: SchaleTokens.ssrPink,
                                fg: Colors.white,
                                fontSize: 9.5,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '收录 ${demoTerms.length} 个可动手调参的底层原理交互演示',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      mainAxisExtent: 126,
                    ),
                    itemCount: demoTerms.length,
                    itemBuilder: (_, i) {
                      final term = demoTerms[i];
                      return BaPressable(
                        onTap: () {
                          BaHaptics.button();
                          Navigator.of(context).push(
                            baPageRoute(TermDetailScreen(termId: term.id)),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: term.mastered
                                  ? const Color(0xFF34D399)
                                  : SchaleTokens.ssrPink.withValues(alpha: 0.45),
                              width: 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: SchaleTokens.ssrPink
                                    .withValues(alpha: 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const SchaleSkewBadge(
                                    text: 'SSR DEMO',
                                    bg: SchaleTokens.ssrPink,
                                    fg: Colors.white,
                                    fontSize: 8.5,
                                  ),
                                  const Spacer(),
                                  if (term.mastered)
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 16,
                                      color: Color(0xFF10B981),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                term.term,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w900,
                                  color: BaColors.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                term.chineseName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: BaColors.inkSecondary,
                                ),
                              ),
                              const Spacer(),
                              const Row(
                                children: [
                                  Icon(
                                    Icons.touch_app_rounded,
                                    size: 13,
                                    color: BaColors.brandPrimary,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    '进入交互实验 »',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: BaColors.brandPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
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
