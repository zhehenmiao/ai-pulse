import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';
import 'glossary_guide_provider.dart';

enum GachaPoolType {
  mixed('mixed', '综合全能池', '微课 · 动画词条 · 必考刷题全覆盖'),
  glossary('glossary', '交互词典池', '16 大 120Hz 交互动画词条 UP！'),
  quiz('quiz', '面试刷题池', '大厂必考题 & 岗位专场直出');

  final String key;
  final String label;
  final String subtitle;
  const GachaPoolType(this.key, this.label, this.subtitle);

  static GachaPoolType fromKey(String? raw) => GachaPoolType.values
      .firstWhere((e) => e.key == raw, orElse: () => GachaPoolType.mixed);
}

enum GachaRarity {
  r('R', '★', '基础档案'),
  sr('SR', '★★', '高频档案'),
  ssr('SSR', '★★★', '必考王牌');

  final String code;
  final String stars;
  final String label;
  const GachaRarity(this.code, this.stars, this.label);
}

enum GachaCardKind { lesson, term, quiz }

class GachaCardItem {
  final String id;
  final GachaCardKind kind;
  final GachaRarity rarity;
  final String title;
  final String subtitle;
  final String tag;
  final String? lessonId;
  final String? termId;
  final String? trackId;
  final String? roleTag;
  final String? freq;
  final bool hasDemo;
  final bool isNew;
  final int stackCount;

  const GachaCardItem({
    required this.id,
    required this.kind,
    required this.rarity,
    required this.title,
    required this.subtitle,
    required this.tag,
    this.lessonId,
    this.termId,
    this.trackId,
    this.roleTag,
    this.freq,
    this.hasDemo = false,
    this.isNew = false,
    this.stackCount = 1,
  });

  GachaCardItem copyWith({bool? isNew, int? stackCount}) => GachaCardItem(
        id: id,
        kind: kind,
        rarity: rarity,
        title: title,
        subtitle: subtitle,
        tag: tag,
        lessonId: lessonId,
        termId: termId,
        trackId: trackId,
        roleTag: roleTag,
        freq: freq,
        hasDemo: hasDemo,
        isNew: isNew ?? this.isNew,
        stackCount: stackCount ?? this.stackCount,
      );
}

class GachaPullResult {
  final List<GachaCardItem> cards;
  final bool hasSsr;
  final bool isFakeoutUpgrade;
  final GachaPoolType pool;

  const GachaPullResult({
    required this.cards,
    required this.hasSsr,
    required this.isFakeoutUpgrade,
    required this.pool,
  });
}

class GachaState {
  final int pyroxenes;
  final int totalPulls;
  final int pityCount; // 0..9, 10th pull guaranteed SSR
  final String? lastFreePullDate;
  final String? lastCheckInDate;
  final Set<String> collectedIds;
  final List<String> recentIds;
  final Map<String, int> pendingCounts; // 待学队列：cardId -> 累计抽到次数（学完即消）
  final GachaPoolType selectedPool;

  const GachaState({
    this.pyroxenes = 1200,
    this.totalPulls = 0,
    this.pityCount = 0,
    this.lastFreePullDate,
    this.lastCheckInDate,
    this.collectedIds = const {},
    this.recentIds = const [],
    this.pendingCounts = const {},
    this.selectedPool = GachaPoolType.mixed,
  });

  static String todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  bool get hasFreePullToday => lastFreePullDate != todayKey();
  bool get canClaimDailyCheckIn => lastCheckInDate != todayKey();

  GachaState copyWith({
    int? pyroxenes,
    int? totalPulls,
    int? pityCount,
    String? lastFreePullDate,
    String? lastCheckInDate,
    Set<String>? collectedIds,
    List<String>? recentIds,
    Map<String, int>? pendingCounts,
    GachaPoolType? selectedPool,
  }) =>
      GachaState(
        pyroxenes: pyroxenes ?? this.pyroxenes,
        totalPulls: totalPulls ?? this.totalPulls,
        pityCount: pityCount ?? this.pityCount,
        lastFreePullDate: lastFreePullDate ?? this.lastFreePullDate,
        lastCheckInDate: lastCheckInDate ?? this.lastCheckInDate,
        collectedIds: collectedIds ?? this.collectedIds,
        recentIds: recentIds ?? this.recentIds,
        pendingCounts: pendingCounts ?? this.pendingCounts,
        selectedPool: selectedPool ?? this.selectedPool,
      );

  Map<String, dynamic> toJson() => {
        'pyroxenes': pyroxenes,
        'totalPulls': totalPulls,
        'pityCount': pityCount,
        'lastFreePullDate': lastFreePullDate,
        'lastCheckInDate': lastCheckInDate,
        'collectedIds': collectedIds.toList(),
        'recentIds': recentIds,
        'pendingCounts': pendingCounts,
        'selectedPool': selectedPool.key,
      };

  factory GachaState.fromJson(Map<String, dynamic> json) {
    final collected = ((json['collectedIds'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    final rawPending = json['pendingCounts'];
    final Map<String, int> pending = {};
    if (rawPending is Map) {
      rawPending.forEach((k, v) {
        final cnt = (v as num?)?.toInt() ?? 0;
        if (cnt > 0) pending[k.toString()] = cnt;
      });
    } else if (collected.isNotEmpty) {
      // Seamless migration for cards already pulled before pendingCounts existed
      for (final id in collected) {
        pending[id] = 1;
      }
    }
    return GachaState(
      pyroxenes: (json['pyroxenes'] as num?)?.toInt() ?? 1200,
      totalPulls: (json['totalPulls'] as num?)?.toInt() ?? 0,
      pityCount: (json['pityCount'] as num?)?.toInt() ?? 0,
      lastFreePullDate: json['lastFreePullDate'] as String?,
      lastCheckInDate: json['lastCheckInDate'] as String?,
      collectedIds: collected,
      recentIds: ((json['recentIds'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      pendingCounts: pending,
      selectedPool: GachaPoolType.fromKey(json['selectedPool'] as String?),
    );
  }
}

class GachaController extends StateNotifier<GachaState> {
  static const _storageKey = 'ai_pulse_gacha_v1';
  static const int singleCost = 120;
  static const int multiCost = 500; // 5-pull bundle
  static const int pityHardCap = 10;

  final Random _rng = Random();

  GachaController() : super(const GachaState()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        state = GachaState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (_) {}
  }

  Future<void> _save(GachaState next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  void selectPool(GachaPoolType pool) {
    _save(state.copyWith(selectedPool: pool));
  }

  Future<int> claimDailyCheckIn() async {
    if (!state.canClaimDailyCheckIn) return 0;
    const reward = 240;
    await _save(state.copyWith(
      pyroxenes: state.pyroxenes + reward,
      lastCheckInDate: GachaState.todayKey(),
    ));
    return reward;
  }

  Future<void> grantStudyReward(int amount) async {
    if (amount <= 0) return;
    await _save(state.copyWith(pyroxenes: state.pyroxenes + amount));
  }

  /// 永不卡死学习：青辉石不足时可随时一键领取紧急补给
  Future<void> claimEmergencySupply() async {
    await _save(state.copyWith(pyroxenes: state.pyroxenes + 600));
  }

  /// 学完对应卡片后从「待学队列」中消除（图鉴收集记录永久保留）
  Future<bool> completeCard(String cardId, {int bonusPyroxenes = 0}) async {
    if (!state.pendingCounts.containsKey(cardId)) return false;
    final nextPending = Map<String, int>.from(state.pendingCounts)
      ..remove(cardId);
    await _save(state.copyWith(
      pendingCounts: nextPending,
      pyroxenes: state.pyroxenes + bonusPyroxenes,
    ));
    return true;
  }

  /// 匹配测验结束条件自动消卡
  Future<void> completeQuizByContext({
    String? gachaCardId,
    String? lessonId,
    String? trackId,
    String? roleTag,
    String? freq,
  }) async {
    final idsToClear = <String>{};
    if (gachaCardId != null) idsToClear.add(gachaCardId);
    if (lessonId != null) idsToClear.add('lesson:$lessonId');
    if (trackId != null) idsToClear.add('quiz:track:$trackId');
    if (freq == '必考') idsToClear.add('quiz:must');
    if (roleTag == 'Agent工程') idsToClear.add('quiz:role_agent');
    if (roleTag == '算法岗') idsToClear.add('quiz:role_algo');
    if (roleTag == 'Infra岗') idsToClear.add('quiz:role_infra');
    if (lessonId == null && trackId == null && roleTag == null && freq == null) {
      idsToClear.add('quiz:daily');
    }

    final nextPending = Map<String, int>.from(state.pendingCounts);
    bool changed = false;
    for (final id in idsToClear) {
      if (nextPending.remove(id) != null) changed = true;
    }
    if (changed) {
      await _save(state.copyWith(pendingCounts: nextPending));
    }
  }

  /// 动态从最新课程/词典/图解构建全量档案卡池（云端加课加词条自动入池）
  static List<GachaCardItem> buildCatalog({
    required GachaPoolType pool,
    required List<TrackItem> tracks,
    required List<GlossaryTerm> glossary,
    required Map<String, TermRichGuide> guides,
  }) {
    final items = <GachaCardItem>[];

    if (pool == GachaPoolType.mixed || pool == GachaPoolType.glossary) {
      for (final term in glossary) {
        final guide = guides[term.id];
        final hasDemo = guide?.hasInteractiveDemo ?? false;
        final rarity = hasDemo
            ? GachaRarity.ssr
            : (term.hotLevel == '必考' || term.hotLevel == '高频')
                ? GachaRarity.sr
                : GachaRarity.r;
        items.add(GachaCardItem(
          id: 'term:${term.id}',
          kind: GachaCardKind.term,
          rarity: rarity,
          title: term.term,
          subtitle: '${term.chineseName} · ${guide?.plainOneLiner ?? term.oneLiner}',
          tag: hasDemo ? '120Hz 交互动画' : term.category,
          termId: term.id,
          hasDemo: hasDemo,
        ));
      }
    }

    if (pool == GachaPoolType.mixed) {
      for (final track in tracks) {
        for (final lesson in track.lessons) {
          final isCore = lesson.order == 1 || lesson.xpReward >= 100;
          items.add(GachaCardItem(
            id: 'lesson:${lesson.id}',
            kind: GachaCardKind.lesson,
            rarity: isCore ? GachaRarity.ssr : GachaRarity.sr,
            title: lesson.title,
            subtitle: '${track.title} · ${lesson.questionCount} 道面试题',
            tag: '核心微课',
            lessonId: lesson.id,
            trackId: track.id,
          ));
        }
      }
    }

    if (pool == GachaPoolType.mixed || pool == GachaPoolType.quiz) {
      items.addAll(const [
        GachaCardItem(
          id: 'quiz:must',
          kind: GachaCardKind.quiz,
          rarity: GachaRarity.ssr,
          title: '大厂必考题 · 极限突击',
          subtitle: '精选面试官必问红线考点，直接开刷',
          tag: '必考冲刺',
          freq: '必考',
        ),
        GachaCardItem(
          id: 'quiz:role_agent',
          kind: GachaCardKind.quiz,
          rarity: GachaRarity.ssr,
          title: 'Agent 工程 · 岗位模拟战',
          subtitle: 'ReAct / MCP / LangGraph / Multi-Agent 实战',
          tag: 'Agent 专场',
          roleTag: 'Agent工程',
        ),
        GachaCardItem(
          id: 'quiz:role_algo',
          kind: GachaCardKind.quiz,
          rarity: GachaRarity.sr,
          title: '大模型算法 · 深度追问',
          subtitle: 'Attention / RoPE / LoRA / GRPO 核心机制',
          tag: '算法专场',
          roleTag: '算法岗',
        ),
        GachaCardItem(
          id: 'quiz:role_infra',
          kind: GachaCardKind.quiz,
          rarity: GachaRarity.sr,
          title: 'AI Infra · 推理加速演习',
          subtitle: 'KV Cache / PagedAttention / 量化 / 投机解码',
          tag: 'Infra 专场',
          roleTag: 'Infra岗',
        ),
        GachaCardItem(
          id: 'quiz:daily',
          kind: GachaCardKind.quiz,
          rarity: GachaRarity.r,
          title: '综合高频 · 每日快刷',
          subtitle: '错题优先 + 全赛道随机高含金量抽考',
          tag: '综合演习',
        ),
      ]);

      for (final track in tracks) {
        items.add(GachaCardItem(
          id: 'quiz:track:${track.id}',
          kind: GachaCardKind.quiz,
          rarity: track.order <= 4 ? GachaRarity.sr : GachaRarity.r,
          title: '${track.title} · 专项刷题',
          subtitle: track.subtitle,
          tag: '赛道专练',
          trackId: track.id,
        ));
      }
    }

    return items;
  }

  GachaPullResult? pull({
    required int count,
    required List<TrackItem> tracks,
    required List<GlossaryTerm> glossary,
    required Map<String, TermRichGuide> guides,
    bool useFreeIfAvailable = true,
  }) {
    final isFree =
        count == 1 && useFreeIfAvailable && state.hasFreePullToday;
    final cost = isFree ? 0 : (count == 1 ? singleCost : multiCost);
    if (state.pyroxenes < cost) return null;

    final catalog = buildCatalog(
      pool: state.selectedPool,
      tracks: tracks,
      glossary: glossary,
      guides: guides,
    );
    if (catalog.isEmpty) return null;

    final ssrPool = catalog.where((c) => c.rarity == GachaRarity.ssr).toList();
    final srPool = catalog.where((c) => c.rarity == GachaRarity.sr).toList();
    final rPool = catalog.where((c) => c.rarity == GachaRarity.r).toList();

    final picked = <GachaCardItem>[];
    var pity = state.pityCount;
    final newCollected = Set<String>.from(state.collectedIds);
    final newRecent = List<String>.from(state.recentIds);
    final newPending = Map<String, int>.from(state.pendingCounts);

    // Allow duplicates naturally! Repeated pulls stack count & float higher in study queue.
    GachaCardItem drawFrom(List<GachaCardItem> bucket) {
      final effective = bucket.isNotEmpty ? bucket : catalog;
      return effective[_rng.nextInt(effective.length)];
    }

    for (int i = 0; i < count; i++) {
      pity++;
      GachaRarity rolled;
      if (pity >= pityHardCap) {
        rolled = GachaRarity.ssr;
      } else {
        final roll = _rng.nextDouble();
        // Generous learning-friendly rates: 18% SSR, 42% SR, 40% R (5th pull of multi at least SR!)
        if (roll < 0.18) {
          rolled = GachaRarity.ssr;
        } else if (roll < 0.60 || (count >= 5 && i == count - 1)) {
          rolled = GachaRarity.sr;
        } else {
          rolled = GachaRarity.r;
        }
      }

      if (rolled == GachaRarity.ssr) {
        pity = 0;
      }

      final bucket = switch (rolled) {
        GachaRarity.ssr => ssrPool,
        GachaRarity.sr => srPool,
        GachaRarity.r => rPool,
      };
      final rawCard = drawFrom(bucket);
      final isNew = !newCollected.contains(rawCard.id);
      final nextStack = (newPending[rawCard.id] ?? 0) + 1;
      newPending[rawCard.id] = nextStack;
      newCollected.add(rawCard.id);
      newRecent.remove(rawCard.id);
      newRecent.insert(0, rawCard.id);
      picked.add(rawCard.copyWith(isNew: isNew, stackCount: nextStack));
    }

    final hasSsr = picked.any((c) => c.rarity == GachaRarity.ssr);
    // Iconic Blue Archive "blue -> pink fake-out upgrade" 35% of the time on SSR pulls!
    final isFakeout = hasSsr && _rng.nextDouble() < 0.35;

    _save(state.copyWith(
      pyroxenes: state.pyroxenes - cost,
      totalPulls: state.totalPulls + count,
      pityCount: pity,
      lastFreePullDate: isFree ? GachaState.todayKey() : state.lastFreePullDate,
      collectedIds: newCollected,
      recentIds: newRecent,
      pendingCounts: newPending,
    ));

    return GachaPullResult(
      cards: picked,
      hasSsr: hasSsr,
      isFakeoutUpgrade: isFakeout,
      pool: state.selectedPool,
    );
  }
}

final gachaProvider = StateNotifierProvider<GachaController, GachaState>((ref) {
  return GachaController();
});
