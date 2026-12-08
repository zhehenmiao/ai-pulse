import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/api_models.dart';
import '../widgets/ba_schale_ui.dart';

/// 碧蓝档案同款 Sensei 等级计算结果（Lv.1 ~ Lv.90 MAX）
class SenseiLevelInfo {
  static const int maxLevel = 90;

  final int level;
  final int totalXp;
  final int currentLevelXp;
  final int xpNeededForNext;

  const SenseiLevelInfo({
    required this.level,
    required this.totalXp,
    required this.currentLevelXp,
    required this.xpNeededForNext,
  });

  bool get isMax => level >= maxLevel;

  double get progress => isMax
      ? 1.0
      : (xpNeededForNext > 0 ? (currentLevelXp / xpNeededForNext).clamp(0.0, 1.0) : 1.0);

  /// 第 level 级升到下一级所需经验（前期顺滑，逐步进阶）
  static int xpForLevel(int level) => 100 + (level - 1) * 25;

  factory SenseiLevelInfo.fromXp(int rawTotalXp) {
    final xp = math.max(0, rawTotalXp);
    int lvl = 1;
    int remaining = xp;
    while (lvl < maxLevel) {
      final need = xpForLevel(lvl);
      if (remaining < need) {
        return SenseiLevelInfo(
          level: lvl,
          totalXp: xp,
          currentLevelXp: remaining,
          xpNeededForNext: need,
        );
      }
      remaining -= need;
      lvl++;
    }
    return SenseiLevelInfo(
      level: maxLevel,
      totalXp: xp,
      currentLevelXp: xpForLevel(maxLevel),
      xpNeededForNext: xpForLevel(maxLevel),
    );
  }
}

/// 关卡数据模型（例如 1-1、1-2、6-3）
class CampaignStage {
  final String id; // e.g. "1-1"
  final int areaNumber;
  final int stageIndex; // 1-based
  final String title;
  final String subtitle;
  final List<GlossaryTerm> terms;

  const CampaignStage({
    required this.id,
    required this.areaNumber,
    required this.stageIndex,
    required this.title,
    required this.subtitle,
    required this.terms,
  });
}

/// 区域数据模型（Area 1 ~ Area 8）
class CampaignArea {
  final int number;
  final String code; // "Area 1"
  final String title; // "第1任务"
  final String themeName; // "入门基石 · 启程"
  final String category;
  final String description;
  final List<String> hashtags;
  final Color accent;
  final Color gradientStart;
  final Color gradientEnd;
  final IconData emblem;
  final List<CampaignStage> stages;

  const CampaignArea({
    required this.number,
    required this.code,
    required this.title,
    required this.themeName,
    required this.category,
    required this.description,
    required this.hashtags,
    required this.accent,
    required this.gradientStart,
    required this.gradientEnd,
    required this.emblem,
    required this.stages,
  });

  int get maxStars => stages.length * 3;
}

/// 总力战 Boss 定义
class TotalAssaultBoss {
  final String id;
  final String codename;
  final String name;
  final String title;
  final String roleLabel;
  final List<String> roleTags; // 空列表代表全库综合
  final String description;
  final String terrainLabel;
  final Color accent;
  final Color secondary;
  final IconData emblem;

  const TotalAssaultBoss({
    required this.id,
    required this.codename,
    required this.name,
    required this.title,
    required this.roleLabel,
    required this.roleTags,
    required this.description,
    required this.terrainLabel,
    required this.accent,
    required this.secondary,
    required this.emblem,
  });
}

/// 总力战难度档位（Normal ~ Insane）
enum RaidDifficulty {
  normal,
  hard,
  veryHard,
  hardcore,
  insane,
}

extension RaidDifficultySpec on RaidDifficulty {
  String get label => switch (this) {
        RaidDifficulty.normal => 'Normal',
        RaidDifficulty.hard => 'Hard',
        RaidDifficulty.veryHard => 'Very Hard',
        RaidDifficulty.hardcore => 'Hardcore',
        RaidDifficulty.insane => 'Insane',
      };

  String get zhLabel => switch (this) {
        RaidDifficulty.normal => '热身一面',
        RaidDifficulty.hard => '实习标准',
        RaidDifficulty.veryHard => '暑期转正',
        RaidDifficulty.hardcore => '高压深挖',
        RaidDifficulty.insane => '大厂终面',
      };

  int get questionCount => switch (this) {
        RaidDifficulty.normal => 5,
        RaidDifficulty.hard => 8,
        RaidDifficulty.veryHard => 10,
        RaidDifficulty.hardcore => 12,
        RaidDifficulty.insane => 15,
      };

  int get timeLimitSeconds => switch (this) {
        RaidDifficulty.normal => 180,
        RaidDifficulty.hard => 240,
        RaidDifficulty.veryHard => 300,
        RaidDifficulty.hardcore => 300,
        RaidDifficulty.insane => 360,
      };

  int get maxHearts => switch (this) {
        RaidDifficulty.normal => 5,
        RaidDifficulty.hard => 4,
        RaidDifficulty.veryHard => 4,
        RaidDifficulty.hardcore => 3,
        RaidDifficulty.insane => 2,
      };

  double get scoreMultiplier => switch (this) {
        RaidDifficulty.normal => 1.0,
        RaidDifficulty.hard => 1.5,
        RaidDifficulty.veryHard => 2.2,
        RaidDifficulty.hardcore => 3.2,
        RaidDifficulty.insane => 4.8,
      };

  int get basePyroxene => switch (this) {
        RaidDifficulty.normal => 60,
        RaidDifficulty.hard => 100,
        RaidDifficulty.veryHard => 140,
        RaidDifficulty.hardcore => 200,
        RaidDifficulty.insane => 300,
      };

  int get baseXp => switch (this) {
        RaidDifficulty.normal => 55,
        RaidDifficulty.hard => 90,
        RaidDifficulty.veryHard => 130,
        RaidDifficulty.hardcore => 180,
        RaidDifficulty.insane => 260,
      };

  Color get color => switch (this) {
        RaidDifficulty.normal => const Color(0xFF38BDF8),
        RaidDifficulty.hard => const Color(0xFF22C55E),
        RaidDifficulty.veryHard => const Color(0xFFFFB82E),
        RaidDifficulty.hardcore => const Color(0xFFFF5C8A),
        RaidDifficulty.insane => const Color(0xFFA855F7),
      };
}

/// 总力战单 Boss 战绩记录
class BossRaidRecord {
  final int bestScore;
  final String bestTier; // Platinum | Gold | Silver | Bronze
  final List<String> clearedDifficulties;
  final int clearCount;

  const BossRaidRecord({
    this.bestScore = 0,
    this.bestTier = 'NONE',
    this.clearedDifficulties = const [],
    this.clearCount = 0,
  });

  BossRaidRecord copyWith({
    int? bestScore,
    String? bestTier,
    List<String>? clearedDifficulties,
    int? clearCount,
  }) =>
      BossRaidRecord(
        bestScore: bestScore ?? this.bestScore,
        bestTier: bestTier ?? this.bestTier,
        clearedDifficulties: clearedDifficulties ?? this.clearedDifficulties,
        clearCount: clearCount ?? this.clearCount,
      );

  Map<String, dynamic> toJson() => {
        'bestScore': bestScore,
        'bestTier': bestTier,
        'clearedDifficulties': clearedDifficulties,
        'clearCount': clearCount,
      };

  factory BossRaidRecord.fromJson(Map<String, dynamic> j) => BossRaidRecord(
        bestScore: (j['bestScore'] as num?)?.toInt() ?? 0,
        bestTier: j['bestTier'] as String? ?? 'NONE',
        clearedDifficulties: ((j['clearedDifficulties'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        clearCount: (j['clearCount'] as num?)?.toInt() ?? 0,
      );
}

class CampaignState {
  final Map<String, int> normalStars; // "1-1" -> 0..3
  final Map<String, int> hardStars; // "1-1" -> 0..3
  final Set<String> claimedAreaChests; // "area_1_normal"
  final int bonusXp;
  final String? lastSweepDate;
  final int sweepsToday;
  final int stagesClearedToday;
  final int raidsClearedToday;
  final String? dailyAllClearClaimedDate;
  final Map<String, BossRaidRecord> bossRecords;
  final int lastAcknowledgedLevel;
  final int? pendingLevelUpTo; // 非空时弹出 LEVEL UP! 庆典

  const CampaignState({
    this.normalStars = const {},
    this.hardStars = const {},
    this.claimedAreaChests = const {},
    this.bonusXp = 0,
    this.lastSweepDate,
    this.sweepsToday = 0,
    this.stagesClearedToday = 0,
    this.raidsClearedToday = 0,
    this.dailyAllClearClaimedDate,
    this.bossRecords = const {},
    this.lastAcknowledgedLevel = 1,
    this.pendingLevelUpTo,
  });

  int starsForStage(String stageId, {required bool hard}) =>
      (hard ? hardStars[stageId] : normalStars[stageId]) ?? 0;

  int areaEarnedStars(CampaignArea area, {required bool hard}) {
    int sum = 0;
    for (final s in area.stages) {
      sum += starsForStage(s.id, hard: hard);
    }
    return sum;
  }

  bool isAreaChestClaimed(int areaNumber, {required bool hard}) =>
      claimedAreaChests.contains('area_${areaNumber}_${hard ? 'hard' : 'normal'}');

  int get totalNormalStars =>
      normalStars.values.fold<int>(0, (sum, v) => sum + v.clamp(0, 3));

  int get totalHardStars =>
      hardStars.values.fold<int>(0, (sum, v) => sum + v.clamp(0, 3));

  int get totalRaidClears =>
      bossRecords.values.fold<int>(0, (sum, r) => sum + r.clearCount);

  CampaignState copyWith({
    Map<String, int>? normalStars,
    Map<String, int>? hardStars,
    Set<String>? claimedAreaChests,
    int? bonusXp,
    String? lastSweepDate,
    int? sweepsToday,
    int? stagesClearedToday,
    int? raidsClearedToday,
    String? dailyAllClearClaimedDate,
    Map<String, BossRaidRecord>? bossRecords,
    int? lastAcknowledgedLevel,
    int? pendingLevelUpTo,
    bool clearPendingLevelUp = false,
  }) =>
      CampaignState(
        normalStars: normalStars ?? this.normalStars,
        hardStars: hardStars ?? this.hardStars,
        claimedAreaChests: claimedAreaChests ?? this.claimedAreaChests,
        bonusXp: bonusXp ?? this.bonusXp,
        lastSweepDate: lastSweepDate ?? this.lastSweepDate,
        sweepsToday: sweepsToday ?? this.sweepsToday,
        stagesClearedToday: stagesClearedToday ?? this.stagesClearedToday,
        raidsClearedToday: raidsClearedToday ?? this.raidsClearedToday,
        dailyAllClearClaimedDate:
            dailyAllClearClaimedDate ?? this.dailyAllClearClaimedDate,
        bossRecords: bossRecords ?? this.bossRecords,
        lastAcknowledgedLevel:
            lastAcknowledgedLevel ?? this.lastAcknowledgedLevel,
        pendingLevelUpTo: clearPendingLevelUp
            ? null
            : (pendingLevelUpTo ?? this.pendingLevelUpTo),
      );

  Map<String, dynamic> toJson() => {
        'normalStars': normalStars,
        'hardStars': hardStars,
        'claimedAreaChests': claimedAreaChests.toList(),
        'bonusXp': bonusXp,
        'lastSweepDate': lastSweepDate,
        'sweepsToday': sweepsToday,
        'stagesClearedToday': stagesClearedToday,
        'raidsClearedToday': raidsClearedToday,
        'dailyAllClearClaimedDate': dailyAllClearClaimedDate,
        'bossRecords': bossRecords.map((k, v) => MapEntry(k, v.toJson())),
        'lastAcknowledgedLevel': lastAcknowledgedLevel,
      };

  factory CampaignState.fromJson(Map<String, dynamic> j) {
    final normal = <String, int>{};
    if (j['normalStars'] is Map) {
      (j['normalStars'] as Map).forEach((k, v) {
        normal[k.toString()] = (v as num?)?.toInt() ?? 0;
      });
    }
    final hard = <String, int>{};
    if (j['hardStars'] is Map) {
      (j['hardStars'] as Map).forEach((k, v) {
        hard[k.toString()] = (v as num?)?.toInt() ?? 0;
      });
    }
    final chests = ((j['claimedAreaChests'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    final bosses = <String, BossRaidRecord>{};
    if (j['bossRecords'] is Map) {
      (j['bossRecords'] as Map).forEach((k, v) {
        if (v is Map<String, dynamic>) {
          bosses[k.toString()] = BossRaidRecord.fromJson(v);
        }
      });
    }
    return CampaignState(
      normalStars: normal,
      hardStars: hard,
      claimedAreaChests: chests,
      bonusXp: (j['bonusXp'] as num?)?.toInt() ?? 0,
      lastSweepDate: j['lastSweepDate'] as String?,
      sweepsToday: (j['sweepsToday'] as num?)?.toInt() ?? 0,
      stagesClearedToday: (j['stagesClearedToday'] as num?)?.toInt() ?? 0,
      raidsClearedToday: (j['raidsClearedToday'] as num?)?.toInt() ?? 0,
      dailyAllClearClaimedDate: j['dailyAllClearClaimedDate'] as String?,
      bossRecords: bosses,
      lastAcknowledgedLevel: (j['lastAcknowledgedLevel'] as num?)?.toInt() ?? 1,
    );
  }
}

class CampaignController extends StateNotifier<CampaignState> {
  static const _storageKey = 'ai_pulse_campaign_state_v1';

  /// 4 位大厂面试总力战 Boss
  static const List<TotalAssaultBoss> totalAssaultBosses = [
    TotalAssaultBoss(
      id: 'boss-llm-core',
      codename: 'RAID-01 // ATTENTION CORE',
      name: 'LLM 底层原理一面官',
      title: '大厂算法初筛守门员',
      roleLabel: '算法底层',
      roleTags: ['算法底层'],
      description: '专盯 Transformer、注意力复杂度、Tokenizer 与 LoRA/RLHF 底层原理，容错率低但套路清晰。',
      terrainLabel: '室内 · 白板手推',
      accent: Color(0xFF00C2FF),
      secondary: Color(0xFF128AFA),
      emblem: Icons.psychology_alt_rounded,
    ),
    TotalAssaultBoss(
      id: 'boss-agent-arch',
      codename: 'RAID-02 // ORCHESTRATOR',
      name: 'Agent 架构二面官',
      title: '多智能体与工具链主考官',
      roleLabel: 'Agent工程',
      roleTags: ['Agent工程'],
      description: '连环拷打 ReAct、Function Calling、MCP 协议、状态机回滚与长短期记忆设计。',
      terrainLabel: '市街 · 工程实战',
      accent: Color(0xFFFF6FAE),
      secondary: Color(0xFF9C7BFF),
      emblem: Icons.hub_rounded,
    ),
    TotalAssaultBoss(
      id: 'boss-rag-infra',
      codename: 'RAID-03 // HYPER RETRIEVAL',
      name: 'RAG 与推理部署实战官',
      title: '高并发检索与显存压榨专家',
      roleLabel: 'RAG实战 · 推理部署',
      roleTags: ['RAG实战', '推理部署'],
      description: '深挖 Hybrid Search、RRF、重排幻觉治理，以及 KV Cache、PagedAttention 与 INT4 量化。',
      terrainLabel: '屋外 · 压测集群',
      accent: Color(0xFFFFB82E),
      secondary: Color(0xFFFF7A45),
      emblem: Icons.memory_rounded,
    ),
    TotalAssaultBoss(
      id: 'boss-system-final',
      codename: 'RAID-04 // OMEGA DIRECTOR',
      name: '大厂系统设计终面总监',
      title: '全栈混合高压终极 Boss',
      roleLabel: '全岗位综合 + 系统设计',
      roleTags: [], // 空数组 = 全题库综合抽取
      description: '横跨系统设计、LLM-as-a-Judge 评测、可观测性与线上故障兜底，通关即拿白金战绩！',
      terrainLabel: '终局 · 全域联考',
      accent: Color(0xFFA855F7),
      secondary: Color(0xFFFF4D6D),
      emblem: Icons.shield_rounded,
    ),
  ];

  CampaignController() : super(const CampaignState()) {
    _load();
  }

  static String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final loaded =
            CampaignState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        final today = _todayStr();
        state = loaded.lastSweepDate == today
            ? loaded
            : loaded.copyWith(
                lastSweepDate: today,
                sweepsToday: 0,
                stagesClearedToday: 0,
                raidsClearedToday: 0,
              );
      }
    } catch (_) {
      // Keep clean default state
    }
  }

  Future<void> _save(CampaignState next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  /// 将 100 词条稳定切分为 Area 1 ~ Area 8（共 31 关，每关 3~4 词条）
  static List<CampaignArea> buildAreas(List<GlossaryTerm> glossary) {
    if (glossary.isEmpty) return const [];

    List<GlossaryTerm> byCategory(String cat) =>
        glossary.where((t) => t.category == cat).toList();

    final basics = byCategory('入门基石');
    final basicsHalf = (basics.length / 2).ceil();
    final basicsPart1 = basics.take(basicsHalf).toList();
    final basicsPart2 = basics.skip(basicsHalf).toList();

    final specs = <({
      int number,
      String themeName,
      String category,
      String desc,
      Color accent,
      Color g1,
      Color g2,
      IconData emblem,
      List<GlossaryTerm> terms,
      int stageSize,
    })>[
      (
        number: 1,
        themeName: '入门基石 · 启程',
        category: '入门基石',
        desc: '从零建立大模型与深度学习直觉，彻底打通 Token、向量与参数概念',
        accent: const Color(0xFF128AFA),
        g1: const Color(0xFF67C6FF),
        g2: const Color(0xFF128AFA),
        emblem: Icons.auto_awesome_rounded,
        terms: basicsPart1,
        stageSize: 4,
      ),
      (
        number: 2,
        themeName: '入门基石 · 进阶',
        category: '入门基石',
        desc: '打通推理采样、上下文窗口、评估指标与常见 AI 工程基础术语',
        accent: const Color(0xFF00B4D8),
        g1: const Color(0xFF5CE1E6),
        g2: const Color(0xFF0096C7),
        emblem: Icons.explore_rounded,
        terms: basicsPart2,
        stageSize: 4,
      ),
      (
        number: 3,
        themeName: '大模型核心原理',
        category: '大模型原理',
        desc: '攻克 Transformer、Attention、位置编码与 MoE 混合专家底层架构',
        accent: const Color(0xFF3B82F6),
        g1: const Color(0xFF7CB7FF),
        g2: const Color(0xFF2563EB),
        emblem: Icons.psychology_rounded,
        terms: byCategory('大模型原理'),
        stageSize: 3,
      ),
      (
        number: 4,
        themeName: '训练、微调与对齐',
        category: '训练与微调',
        desc: '掌握预训练、SFT、LoRA/QLoRA、DPO 与 RLHF 价值观对齐链路',
        accent: const Color(0xFFFF8F3F),
        g1: const Color(0xFFFFC966),
        g2: const Color(0xFFFF7A3D),
        emblem: Icons.tune_rounded,
        terms: byCategory('训练与微调'),
        stageSize: 4,
      ),
      (
        number: 5,
        themeName: '推理优化与部署',
        category: '推理与部署',
        desc: '搞懂 KV Cache、PagedAttention、FlashAttention、投机解码与量化',
        accent: const Color(0xFF14B8A6),
        g1: const Color(0xFF5EEAD4),
        g2: const Color(0xFF0D9488),
        emblem: Icons.speed_rounded,
        terms: byCategory('推理与部署'),
        stageSize: 4,
      ),
      (
        number: 6,
        themeName: 'RAG 与企业检索',
        category: 'RAG 与检索',
        desc: '构建工业级检索增强：Embedding、HNSW、Hybrid+RRF 与 Rerank 排坑',
        accent: const Color(0xFF0EA5E9),
        g1: const Color(0xFF7DD3FC),
        g2: const Color(0xFF0284C7),
        emblem: Icons.travel_explore_rounded,
        terms: byCategory('RAG 与检索'),
        stageSize: 4,
      ),
      (
        number: 7,
        themeName: 'Agent 架构与编排',
        category: 'Agent 架构',
        desc: '精通 ReAct、Function Calling、MCP 协议、记忆系统与 Multi-Agent',
        accent: SchaleTokens.ssrPink,
        g1: const Color(0xFFFF9CC9),
        g2: const Color(0xFFFF5F9E),
        emblem: Icons.smart_toy_rounded,
        terms: byCategory('Agent 架构'),
        stageSize: 3,
      ),
      (
        number: 8,
        themeName: '主流开源技术栈',
        category: '主流技术栈',
        desc: '紧贴大厂面试高频工具：vLLM、LangGraph、DeepSeek、LLM-as-a-Judge',
        accent: const Color(0xFF8B5CF6),
        g1: const Color(0xFFC4B5FD),
        g2: const Color(0xFF7C3AED),
        emblem: Icons.layers_rounded,
        terms: byCategory('主流技术栈'),
        stageSize: 3,
      ),
    ];

    final areas = <CampaignArea>[];
    for (final spec in specs) {
      if (spec.terms.isEmpty) continue;
      final chunks = _splitIntoStages(spec.terms, spec.stageSize);
      final stages = <CampaignStage>[];
      for (int i = 0; i < chunks.length; i++) {
        final chunk = chunks[i];
        final stageIdx = i + 1;
        final id = '${spec.number}-$stageIdx';
        final previewNames = chunk.map((t) => t.term).take(3).join(' · ');
        stages.add(
          CampaignStage(
            id: id,
            areaNumber: spec.number,
            stageIndex: stageIdx,
            title: _stageTitleFor(spec.themeName, stageIdx, chunk),
            subtitle: previewNames,
            terms: chunk,
          ),
        );
      }
      final hashtags =
          spec.terms.take(4).map((t) => '#${t.term.split(' ').first}').toList();
      areas.add(
        CampaignArea(
          number: spec.number,
          code: 'Area ${spec.number}',
          title: '第${spec.number}任务',
          themeName: spec.themeName,
          category: spec.category,
          description: spec.desc,
          hashtags: hashtags,
          accent: spec.accent,
          gradientStart: spec.g1,
          gradientEnd: spec.g2,
          emblem: spec.emblem,
          stages: stages,
        ),
      );
    }
    return areas;
  }

  static List<List<GlossaryTerm>> _splitIntoStages(
    List<GlossaryTerm> items,
    int preferredSize,
  ) {
    if (items.isEmpty) return const [];
    final total = items.length;
    final stageCount = math.max(1, (total / preferredSize).ceil());
    final base = total ~/ stageCount;
    final extra = total % stageCount;
    final out = <List<GlossaryTerm>>[];
    int cursor = 0;
    for (int i = 0; i < stageCount; i++) {
      final size = base + (i < extra ? 1 : 0);
      out.add(items.sublist(cursor, cursor + size));
      cursor += size;
    }
    return out;
  }

  static String _stageTitleFor(
    String themeName,
    int stageIdx,
    List<GlossaryTerm> chunk,
  ) {
    if (chunk.isEmpty) return '$themeName 演练 $stageIdx';
    if (chunk.length == 1) return chunk.first.chineseName;
    final first = chunk.first.term;
    final last = chunk.last.term;
    return '$first → $last';
  }

  /// 同步检查当前总经验是否升级，若升级则标记弹出 LEVEL UP!
  Future<int> checkAndNotifyLevelUp(int backendXp) async {
    final info = SenseiLevelInfo.fromXp(backendXp + state.bonusXp);
    if (info.level > state.lastAcknowledgedLevel) {
      final gainedLevels = info.level - state.lastAcknowledgedLevel;
      await _save(state.copyWith(pendingLevelUpTo: info.level));
      return gainedLevels;
    }
    return 0;
  }

  Future<void> acknowledgeLevelUp(int newLevel) async {
    await _save(
      state.copyWith(
        lastAcknowledgedLevel: math.max(state.lastAcknowledgedLevel, newLevel),
        clearPendingLevelUp: true,
      ),
    );
  }

  /// 记录词条关卡成绩（返回新获得的 XP 与是否首次满 3 星）
  Future<({int xpAwarded, int pyroxeneAwarded, bool improvedStars})>
      recordStageResult({
    required String stageId,
    required bool hard,
    required int stars,
    required int backendXp,
  }) async {
    final clamped = stars.clamp(0, 3);
    final prev = state.starsForStage(stageId, hard: hard);
    final improved = clamped > prev;
    final nextNormal = Map<String, int>.from(state.normalStars);
    final nextHard = Map<String, int>.from(state.hardStars);
    if (hard) {
      nextHard[stageId] = math.max(prev, clamped);
    } else {
      nextNormal[stageId] = math.max(prev, clamped);
    }

    final baseXp = hard ? 45 : 30;
    final firstBonusXp = improved ? (clamped - prev) * (hard ? 25 : 15) : 0;
    final xpAwarded = clamped == 0 ? 10 : baseXp + firstBonusXp;
    final pyroAwarded = clamped == 0
        ? 10
        : (improved ? (clamped - prev) * (hard ? 40 : 25) + 20 : 15);

    final nextBonusXp = state.bonusXp + xpAwarded;
    final nextInfo = SenseiLevelInfo.fromXp(backendXp + nextBonusXp);
    final leveledUp = nextInfo.level > state.lastAcknowledgedLevel;
    final today = _todayStr();
    final prevStagesToday =
        state.lastSweepDate == today ? state.stagesClearedToday : 0;

    await _save(
      state.copyWith(
        normalStars: nextNormal,
        hardStars: nextHard,
        bonusXp: nextBonusXp,
        lastSweepDate: today,
        stagesClearedToday: prevStagesToday + (clamped > 0 ? 1 : 0),
        pendingLevelUpTo: leveledUp ? nextInfo.level : state.pendingLevelUpTo,
      ),
    );
    return (
      xpAwarded: xpAwarded,
      pyroxeneAwarded: pyroAwarded,
      improvedStars: improved,
    );
  }

  /// 领取某 Area 满星宝箱
  Future<bool> claimAreaFullStarChest({
    required int areaNumber,
    required bool hard,
    required int backendXp,
  }) async {
    final key = 'area_${areaNumber}_${hard ? 'hard' : 'normal'}';
    if (state.claimedAreaChests.contains(key)) return false;
    final nextChests = Set<String>.from(state.claimedAreaChests)..add(key);
    final nextBonusXp = state.bonusXp + (hard ? 120 : 80);
    final nextInfo = SenseiLevelInfo.fromXp(backendXp + nextBonusXp);
    final leveledUp = nextInfo.level > state.lastAcknowledgedLevel;
    await _save(
      state.copyWith(
        claimedAreaChests: nextChests,
        bonusXp: nextBonusXp,
        pendingLevelUpTo: leveledUp ? nextInfo.level : state.pendingLevelUpTo,
      ),
    );
    return true;
  }

  /// 执行批量扫荡复习（极速回顾已三星关卡，发放 XP）
  Future<({int xpAwarded, int pyroxeneAwarded})> recordSweep({
    required int stageCount,
    required int backendXp,
  }) async {
    final today = _todayStr();
    final sweeps = state.lastSweepDate == today ? state.sweepsToday + 1 : 1;
    final xp = (stageCount * 15).clamp(20, 60);
    final pyro = (stageCount * 15).clamp(25, 60);
    final nextBonusXp = state.bonusXp + xp;
    final nextInfo = SenseiLevelInfo.fromXp(backendXp + nextBonusXp);
    final leveledUp = nextInfo.level > state.lastAcknowledgedLevel;
    await _save(
      state.copyWith(
        lastSweepDate: today,
        sweepsToday: sweeps,
        bonusXp: nextBonusXp,
        pendingLevelUpTo: leveledUp ? nextInfo.level : state.pendingLevelUpTo,
      ),
    );
    return (xpAwarded: xp, pyroxeneAwarded: pyro);
  }

  /// 记录总力战面试 Boss 结算战绩
  Future<({int xpAwarded, int pyroxeneAwarded, bool isNewRecord})>
      recordRaidResult({
    required String bossId,
    required RaidDifficulty difficulty,
    required int score,
    required String tier,
    required bool victory,
    required int backendXp,
  }) async {
    final prev = state.bossRecords[bossId] ?? const BossRaidRecord();
    final isNewRecord = score > prev.bestScore;
    final nextCleared = Set<String>.from(prev.clearedDifficulties);
    if (victory) {
      nextCleared.add(difficulty.label);
    }

    const tierRank = {
      'NONE': 0,
      'Bronze': 1,
      'Silver': 2,
      'Gold': 3,
      'Platinum': 4,
    };
    final bestTier =
        (tierRank[tier] ?? 0) >= (tierRank[prev.bestTier] ?? 0)
            ? tier
            : prev.bestTier;

    final nextRecords = Map<String, BossRaidRecord>.from(state.bossRecords);
    nextRecords[bossId] = prev.copyWith(
      bestScore: math.max(prev.bestScore, score),
      bestTier: bestTier,
      clearedDifficulties: nextCleared.toList(),
      clearCount: prev.clearCount + (victory ? 1 : 0),
    );

    final xp = victory
        ? difficulty.baseXp
        : (difficulty.baseXp * 0.4).round();
    final pyro = victory
        ? difficulty.basePyroxene
        : (difficulty.basePyroxene * 0.35).round();

    final nextBonusXp = state.bonusXp + xp;
    final nextInfo = SenseiLevelInfo.fromXp(backendXp + nextBonusXp);
    final leveledUp = nextInfo.level > state.lastAcknowledgedLevel;
    final today = _todayStr();
    final prevRaidsToday =
        state.lastSweepDate == today ? state.raidsClearedToday : 0;

    await _save(
      state.copyWith(
        bossRecords: nextRecords,
        bonusXp: nextBonusXp,
        lastSweepDate: today,
        raidsClearedToday: prevRaidsToday + 1,
        pendingLevelUpTo: leveledUp ? nextInfo.level : state.pendingLevelUpTo,
      ),
    );
    return (xpAwarded: xp, pyroxeneAwarded: pyro, isNewRecord: isNewRecord);
  }

  bool get canClaimDailyAllClear =>
      state.dailyAllClearClaimedDate != _todayStr();

  Future<bool> claimDailyAllClearReward({required int backendXp}) async {
    final today = _todayStr();
    if (state.dailyAllClearClaimedDate == today) return false;
    final nextBonusXp = state.bonusXp + 60;
    final nextInfo = SenseiLevelInfo.fromXp(backendXp + nextBonusXp);
    final leveledUp = nextInfo.level > state.lastAcknowledgedLevel;
    await _save(
      state.copyWith(
        dailyAllClearClaimedDate: today,
        bonusXp: nextBonusXp,
        pendingLevelUpTo: leveledUp ? nextInfo.level : state.pendingLevelUpTo,
      ),
    );
    return true;
  }
}

final campaignProvider =
    StateNotifierProvider<CampaignController, CampaignState>((ref) {
  return CampaignController();
});

/// 计算总力战奖杯档位
String computeRaidTier({
  required double accuracy,
  required bool victory,
  required RaidDifficulty difficulty,
}) {
  if (!victory && accuracy < 0.4) return 'Bronze';
  if (victory && accuracy >= 0.9 && difficulty.index >= RaidDifficulty.hard.index) {
    return 'Platinum';
  }
  if (victory && accuracy >= 0.8) return 'Gold';
  if (accuracy >= 0.6) return 'Silver';
  return 'Bronze';
}

Color raidTierColor(String tier) => switch (tier) {
      'Platinum' => const Color(0xFF7CE8FF),
      'Gold' => SchaleTokens.srGold,
      'Silver' => const Color(0xFFCBD5E1),
      _ => const Color(0xFFD97706),
    };

String raidTierZh(String tier) => switch (tier) {
      'Platinum' => '一档 · 白金奖杯',
      'Gold' => '二档 · 黄金奖杯',
      'Silver' => '三档 · 白银奖杯',
      _ => '铜杯参与奖',
    };
