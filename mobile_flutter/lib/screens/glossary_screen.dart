import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/glossary_guide_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_flashcard.dart';
import '../widgets/ba_motion.dart';
import '../widgets/momo_tutor_sheet.dart';
import 'term_detail_screen.dart';

class GlossaryScreen extends ConsumerStatefulWidget {
  const GlossaryScreen({super.key});

  @override
  ConsumerState<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends ConsumerState<GlossaryScreen> {
  static const _categories = [
    '全部',
    '入门基石',
    '大模型原理',
    '训练与微调',
    '推理与部署',
    'RAG 与检索',
    'Agent 架构',
    '主流技术栈',
  ];

  String _category = '全部';
  String _query = '';
  bool _onlyUnmastered = false;
  bool _onlyInteractive = false;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glossary = ref.watch(appControllerProvider).glossary;
    final settings = ref.watch(settingsProvider);
    final guides = ref.watch(glossaryGuidesProvider).valueOrNull ?? const {};
    final masteredCount = glossary.where((t) => t.mastered).length;
    final ratio = glossary.isNotEmpty ? masteredCount / glossary.length : 0.0;

    final q = _query.trim().toLowerCase();
    final filtered = glossary.where((t) {
      final g = guides[t.id];
      if (_category != '全部' && t.category != _category) return false;
      if (_onlyUnmastered && t.mastered) return false;
      if (_onlyInteractive && !(g?.hasInteractiveDemo ?? false)) return false;
      if (q.isNotEmpty) {
        final hay =
            '${t.term} ${t.chineseName} ${t.oneLiner} ${g?.plainOneLiner ?? ''} ${g?.analogyTitle ?? ''} ${t.interviewPitch}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return SafeArea(
      top: false,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '专业名词 & 技术栈词典',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          color: BaColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${glossary.length} 个高频术语 · 人话类比 + 交互图解 + 30 秒面试答法',
                        style: const TextStyle(fontSize: 13, color: BaColors.inkSecondary),
                      ),
                      const SizedBox(height: 14),

                      // Mastery Card
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: BaColors.bgSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: BaColors.borderSky, width: 1.5),
                          boxShadow: BaColors.cardShadow,
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  '面试名词掌握度',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: BaColors.inkPrimary,
                                  ),
                                ),
                                Text(
                                  '$masteredCount / ${glossary.length}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: BaColors.brandPrimary,
                                    fontFeatures: BaColors.tabular,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            BaAnimatedProgressBar(
                              progress: masteredCount > 0 ? ratio.clamp(0.04, 1.0) : 0,
                              fillColor: BaColors.brandPrimary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Search Field
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        style: const TextStyle(fontSize: 14, color: BaColors.inkPrimary),
                        decoration: InputDecoration(
                          hintText: '搜索 KV Cache、GRPO、MCP、LangGraph、HNSW...',
                          hintStyle: const TextStyle(
                              color: BaColors.inkTertiary, fontSize: 13.5),
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: BaColors.brandAccent, size: 20),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(Icons.close_rounded,
                                      size: 18, color: BaColors.inkTertiary),
                                )
                              : null,
                          filled: true,
                          fillColor: BaColors.bgSurface,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                                color: BaColors.borderSky, width: 1.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                                color: BaColors.brandPrimary, width: 1.8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Category Pills
                      SizedBox(
                        height: 36,
                        child: BaHorizontalFade(
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.only(right: 28),
                            itemCount: _categories.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final cat = _categories[idx];
                              final active = _category == cat;
                              return GestureDetector(
                                onTap: () {
                                  BaHaptics.selection();
                                  setState(() => _category = cat);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 13),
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
                                    cat,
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
                      const SizedBox(height: 12),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '当前显示 ${filtered.length} 个词条',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: BaColors.inkSecondary,
                              fontFeatures: BaColors.tabular,
                            ),
                          ),
                          Wrap(
                            spacing: 7,
                            children: [
                              GestureDetector(
                                onTap: () {
                                  BaHaptics.selection();
                                  setState(() => _onlyInteractive = !_onlyInteractive);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _onlyInteractive
                                        ? BaColors.brandSoft
                                        : BaColors.bgSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _onlyInteractive
                                          ? BaColors.borderSky
                                          : BaColors.borderSubtle,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.touch_app_rounded,
                                        size: 13,
                                        color: _onlyInteractive
                                            ? BaColors.brandPrimary
                                            : BaColors.inkSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '交互动画',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _onlyInteractive
                                              ? BaColors.brandPrimary
                                              : BaColors.inkSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  BaHaptics.selection();
                                  setState(() => _onlyUnmastered = !_onlyUnmastered);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _onlyUnmastered
                                        ? BaColors.brandSoft
                                        : BaColors.bgSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _onlyUnmastered
                                          ? BaColors.borderSky
                                          : BaColors.borderSubtle,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (_onlyUnmastered) ...[
                                        const Icon(Icons.check_rounded,
                                            size: 13.5, color: BaColors.brandPrimary),
                                        const SizedBox(width: 4),
                                      ],
                                      Text(
                                        '仅看未掌握',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _onlyUnmastered
                                              ? BaColors.brandPrimary
                                              : BaColors.inkSecondary,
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
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (filtered.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 44),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: BaColors.bgSurface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: BaColors.borderSky, width: 1.5),
                      ),
                      child: const Column(
                        children: [
                          Text(
                            '没有匹配的名词词条',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: BaColors.inkPrimary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '换个关键词或切换全部分类试试',
                            style: TextStyle(
                                fontSize: 13, color: BaColors.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 44),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  final term = filtered[i];
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 13),
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(
                            textScaler: TextScaler.linear(settings.readingTextScale),
                          ),
                          child: BaGlossaryFlashcard(
                            key: ValueKey(term.id),
                            term: term,
                            guide: guides[term.id],
                            onToggleMaster: () => ref
                                .read(appControllerProvider.notifier)
                                .toggleTermMaster(term.id),
                            onAskInterviewer: () => showMomoTutorSheet(
                              context,
                              termId: term.id,
                              contextTitle: '名词追问：${term.term}',
                              initialPersona: TutorPersona.interviewer,
                            ),
                            onOpenDetail: () => Navigator.of(context).push(
                              baPageRoute(TermDetailScreen(termId: term.id)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
