import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/api_models.dart';
import '../providers/app_provider.dart';
import '../providers/bgm_provider.dart';
import '../providers/campaign_provider.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import '../widgets/ba_game_chrome.dart';
import '../widgets/ba_motion.dart';
import '../widgets/ba_schale_ui.dart';
import '../widgets/ba_speak_button.dart';
import '../widgets/momo_tutor_sheet.dart';

/// 总力战（Total Assault）—— 碧蓝档案高燃暗黑战术 UI · 大厂面试模拟 Boss 战
class TotalAssaultScreen extends ConsumerStatefulWidget {
  const TotalAssaultScreen({super.key});

  @override
  ConsumerState<TotalAssaultScreen> createState() => _TotalAssaultScreenState();
}

class _TotalAssaultScreenState extends ConsumerState<TotalAssaultScreen> {
  // 0 = Boss & Difficulty Lobby, 1 = Active Boss Raid, 2 = Raid Result
  int _phase = 0;
  int _selectedBossIdx = 0;
  RaidDifficulty _difficulty = RaidDifficulty.hard;
  bool _loadingRaid = false;

  // Live battle state
  List<QuizQuestion> _questions = const [];
  int _qIndex = 0;
  int _bossMaxHp = 1000;
  int _bossHp = 1000;
  int _hearts = 4;
  int _combo = 0;
  int _maxCombo = 0;
  int _correctCount = 0;
  int _secondsLeft = 240;
  Timer? _timer;

  String? _selectedOptionId;
  QuizQuestionResult? _currentResult;
  String? _damageBanner;
  bool _lastHitCorrect = true;
  final Map<String, String> _submittedAnswers = {};
  final List<({QuizQuestion q, QuizQuestionResult r})> _missed = [];

  // Result state
  int _finalScore = 0;
  String _finalTier = 'Bronze';
  bool _victory = false;
  int _xpAwarded = 0;
  int _pyroAwarded = 0;
  bool _isNewRecord = false;
  late final BgmController _bgmCtrl;

  @override
  void initState() {
    super.initState();
    _bgmCtrl = ref.read(bgmProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bgmCtrl.enterScene(BgmScene.raid);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bgmCtrl.enterScene(BgmScene.lobby);
    if (_phase == 1 && !ref.read(settingsProvider).fluidCloudStudyPinned) {
      BaHaptics.stopFluidCloud();
    }
    super.dispose();
  }

  void _syncRaidFluidCloud() {
    final settings = ref.read(settingsProvider);
    if (!settings.fluidCloudAutoRaid) return;
    final app = ref.read(appControllerProvider);
    final campaign = ref.read(campaignProvider);
    final lvl = SenseiLevelInfo.fromXp((app.summary?.user.xp ?? 0) + campaign.bonusXp);
    final hpPct = _bossMaxHp > 0 ? ((_bossHp * 100) / _bossMaxHp).round() : 0;
    final dealt = (_bossMaxHp - _bossHp).clamp(0, _bossMaxHp);
    final lvTag = lvl.level < 10 ? 'Lv${lvl.level}' : 'L${lvl.level}';
    final hpTag = hpPct >= 100 ? '99%' : '$hpPct%';
    BaHaptics.updateFluidCloud(
      title: 'Lv.${lvl.level} ${settings.senseiName} · ${_boss.name}',
      body: '${_difficulty.label} · Q${_qIndex + 1}/${_questions.length} · ${_combo}x连击 · HP $hpPct%',
      shortChip: '$lvTag $hpTag',
      subText: '总力战 · 面试战区',
      progress: dealt == 0 ? 1 : dealt,
      maxProgress: math.max(1, _bossMaxHp),
      accentHex: '#FF3B6B',
      mode: 'raid',
      countdownEndMillis:
          DateTime.now().millisecondsSinceEpoch + _secondsLeft * 1000,
      preferredStyle: settings.liveCardStyle,
      hyperOsFocusEnabled: settings.hyperOsFocusEnabled,
    );
  }

  TotalAssaultBoss get _boss =>
      CampaignController.totalAssaultBosses[_selectedBossIdx];

  Future<void> _startRaid() async {
    if (_loadingRaid) return;
    BaHaptics.button();
    setState(() => _loadingRaid = true);

    try {
      final repo = ref.read(apiRepositoryProvider);
      final targetCount = _difficulty.questionCount;
      final collected = <QuizQuestion>[];
      final seenIds = <String>{};

      Future<void> addFromRole(String? role, int n) async {
        final fast = repo.tryGetFastSprintSync(count: n, roleTag: role);
        final resp =
            fast ?? await repo.getDailySprint(count: n, roleTag: role);
        for (final q in resp.questions) {
          if (seenIds.add(q.id)) collected.add(q);
        }
      }

      if (_boss.roleTags.isEmpty) {
        await addFromRole(null, targetCount);
      } else if (_boss.roleTags.length == 1) {
        await addFromRole(_boss.roleTags.first, targetCount);
      } else {
        final each = (targetCount / _boss.roleTags.length).ceil() + 2;
        for (final tag in _boss.roleTags) {
          await addFromRole(tag, each);
        }
      }

      // Top up from full pool if a specific role has fewer questions than Insane 15
      if (collected.length < targetCount) {
        await addFromRole(null, targetCount + 5);
      }

      collected.shuffle(math.Random());
      final raidQs = collected.take(targetCount).toList();

      if (!mounted) return;
      if (raidQs.isEmpty) {
        setState(() => _loadingRaid = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('题库尚未就绪，请稍候再试')),
        );
        return;
      }

      final maxHp = raidQs.length * 100;
      _timer?.cancel();
      setState(() {
        _loadingRaid = false;
        _questions = raidQs;
        _qIndex = 0;
        _bossMaxHp = maxHp;
        _bossHp = maxHp;
        _hearts = _difficulty.maxHearts;
        _combo = 0;
        _maxCombo = 0;
        _correctCount = 0;
        _secondsLeft = _difficulty.timeLimitSeconds;
        _selectedOptionId = null;
        _currentResult = null;
        _damageBanner = null;
        _submittedAnswers.clear();
        _missed.clear();
        _phase = 1;
      });
      _syncRaidFluidCloud();

      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _phase != 1) {
          _timer?.cancel();
          return;
        }
        if (_secondsLeft <= 1) {
          setState(() => _secondsLeft = 0);
          _finishRaid(timedOut: true);
        } else {
          setState(() => _secondsLeft--);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingRaid = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('总力战初始化失败：$e')),
      );
    }
  }

  Future<void> _answerOption(QuizOption opt) async {
    if (_selectedOptionId != null || _phase != 1) return;
    final q = _questions[_qIndex];
    final repo = ref.read(apiRepositoryProvider);

    setState(() => _selectedOptionId = opt.id);
    _submittedAnswers[q.id] = opt.id;

    final result = repo.tryCheckQuestionSync(
          questionId: q.id,
          selectedOptionId: opt.id,
          question: q,
        ) ??
        await repo.checkQuestion(
          questionId: q.id,
          selectedOptionId: opt.id,
        );

    if (!mounted) return;

    if (result.isCorrect) {
      BaHaptics.quizCorrect();
      final nextCombo = _combo + 1;
      final dmg = 100 + (nextCombo >= 3 ? 20 : 0);
      setState(() {
        _currentResult = result;
        _correctCount++;
        _combo = nextCombo;
        _maxCombo = math.max(_maxCombo, nextCombo);
        _bossHp = math.max(0, _bossHp - dmg);
        _lastHitCorrect = true;
        _damageBanner = nextCombo >= 3
            ? 'CRIT -$dmg HP · ${nextCombo}x COMBO!'
            : 'HIT -$dmg HP';
      });
      _syncRaidFluidCloud();
    } else {
      BaHaptics.quizWrong();
      _missed.add((q: q, r: result));
      // Insane 模式下答错 Boss 还会微幅回护盾
      final bossHeal = _difficulty == RaidDifficulty.insane ? 40 : 0;
      setState(() {
        _currentResult = result;
        _combo = 0;
        _hearts = math.max(0, _hearts - 1);
        _bossHp = math.min(_bossMaxHp, _bossHp + bossHeal);
        _lastHitCorrect = false;
        _damageBanner = bossHeal > 0
            ? 'GUARD BREAK! 护盾 -1 · Boss 回血 +$bossHeal'
            : 'GUARD BREAK! 面试信心 -1';
      });
      _syncRaidFluidCloud();
    }
  }

  Future<void> _nextOrFinish() async {
    BaHaptics.selection();
    if (_hearts <= 0 || _bossHp <= 0 || _qIndex + 1 >= _questions.length) {
      await _finishRaid(timedOut: false);
      return;
    }
    setState(() {
      _qIndex++;
      _selectedOptionId = null;
      _currentResult = null;
      _damageBanner = null;
    });
  }

  Future<void> _finishRaid({required bool timedOut}) async {
    _timer?.cancel();
    if (!ref.read(settingsProvider).fluidCloudStudyPinned) {
      BaHaptics.stopFluidCloud();
    }
    final total = math.max(1, _questions.length);
    final accuracy = _correctCount / total;
    final victory = !timedOut && _hearts > 0 && (accuracy >= 0.6 || _bossHp <= 0);

    final baseScore = (_correctCount * 1200) + (_secondsLeft * 18) + (_maxCombo * 450);
    final score = (baseScore * _difficulty.scoreMultiplier).round();
    final tier = computeRaidTier(
      accuracy: accuracy,
      victory: victory,
      difficulty: _difficulty,
    );

    // Sync submitted answers to backend in background so mistakes enter 悬赏通缉
    if (_submittedAnswers.isNotEmpty) {
      final repo = ref.read(apiRepositoryProvider);
      unawaited(
        repo
            .submitQuiz(
              mode: 'daily_sprint',
              lessonId: null,
              answers: _submittedAnswers.entries
                  .map(
                    (e) => {
                      'question_id': e.key,
                      'selected_option_id': e.value,
                    },
                  )
                  .toList(),
            )
            .then((_) => ref.read(appControllerProvider.notifier).refreshProgress())
            .catchError((_) {}),
      );
    }

    final backendXp = ref.read(appControllerProvider).summary?.user.xp ?? 0;
    final oldLevel = SenseiLevelInfo.fromXp(
      backendXp + ref.read(campaignProvider).bonusXp,
    ).level;

    final rec = await ref.read(campaignProvider.notifier).recordRaidResult(
          bossId: _boss.id,
          difficulty: _difficulty,
          score: score,
          tier: tier,
          victory: victory,
          backendXp: backendXp,
        );
    await ref
        .read(gachaProvider.notifier)
        .grantStudyReward(rec.pyroxeneAwarded);

    if (!mounted) return;
    setState(() {
      _finalScore = score;
      _finalTier = tier;
      _victory = victory;
      _xpAwarded = rec.xpAwarded;
      _pyroAwarded = rec.pyroxeneAwarded;
      _isNewRecord = rec.isNewRecord;
      _phase = 2;
    });

    if (victory) {
      BaHaptics.celebrate();
    }

    final pendingLvl = ref.read(campaignProvider).pendingLevelUpTo;
    if (pendingLvl != null && pendingLvl > oldLevel && mounted) {
      final gained = (pendingLvl - oldLevel).clamp(1, 10);
      final bonus = gained * 120;
      await ref.read(gachaProvider.notifier).grantStudyReward(bonus);
      await ref.read(campaignProvider.notifier).acknowledgeLevelUp(pendingLvl);
      if (mounted) {
        await showSenseiLevelUpDialog(
          context,
          oldLevel: oldLevel,
          newLevel: pendingLvl,
          pyroxeneBonus: bonus,
        );
      }
    }
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(appControllerProvider).summary;
    return Scaffold(
      backgroundColor: const Color(0xFF0B1426),
      body: Stack(
        children: [
          // Dark Tactical Total Assault Background
          Positioned.fill(
            child: CustomPaint(
              painter: _RaidBackdropPainter(accent: _boss.accent),
            ),
          ),
          Column(
            children: [
              BaGameTopBar(
                title: '总力战',
                darkMode: true,
                energyDone: summary?.dailyGoalDone ?? 0,
                energyTarget: summary?.dailyGoalTarget ?? 3,
                onBack: () {
                  if (_phase == 1) {
                    _timer?.cancel();
                    setState(() => _phase = 0);
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
              ),
              Expanded(
                child: switch (_phase) {
                  0 => _buildBossLobby(),
                  1 => _buildActiveRaid(),
                  _ => _buildRaidResult(),
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBossLobby() {
    final campaign = ref.watch(campaignProvider);
    final boss = _boss;
    final rec = campaign.bossRecords[boss.id] ?? const BossRaidRecord();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        // Top Hazard Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF13223D),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: boss.accent.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              SchaleSkewBadge(
                text: 'TOTAL ASSAULT',
                bg: const Color(0xFFFF3B6B),
                fg: Colors.white,
                fontSize: 10,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  '大厂面试真题 · 限时破盾冲白金',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4 Boss Horizontal Selector Cards
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: CampaignController.totalAssaultBosses.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final b = CampaignController.totalAssaultBosses[i];
              final selected = i == _selectedBossIdx;
              final bRec = campaign.bossRecords[b.id];
              return BaPressable(
                onTap: () {
                  BaHaptics.selection();
                  setState(() => _selectedBossIdx = i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 162,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    gradient: selected
                        ? LinearGradient(
                            colors: [
                              b.accent.withValues(alpha: 0.28),
                              const Color(0xFF142442),
                            ],
                          )
                        : null,
                    color: selected ? null : const Color(0xFF111E36),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected
                          ? b.accent
                          : Colors.white.withValues(alpha: 0.14),
                      width: selected ? 1.8 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(b.emblem, size: 18, color: b.accent),
                          const Spacer(),
                          if (bRec != null && bRec.bestTier != 'NONE')
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: raidTierColor(bRec.bestTier)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                bRec.bestTier,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: raidTierColor(bRec.bestTier),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        b.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        b.roleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withValues(alpha: 0.68),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Selected Boss Dossier Hero Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF162746),
                boss.accent.withValues(alpha: 0.22),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: boss.accent.withValues(alpha: 0.6), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: boss.accent.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: boss.accent, width: 1.5),
                    ),
                    child: Icon(boss.emblem, color: boss.accent, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          boss.codename,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            color: boss.accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          boss.name,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '${boss.title} · ${boss.terrainLabel}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                boss.description,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.86),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _DarkStatChip(
                    label: '最高分',
                    value: rec.bestScore > 0 ? '${rec.bestScore}' : '--',
                    accent: boss.accent,
                  ),
                  const SizedBox(width: 10),
                  _DarkStatChip(
                    label: '最高档位',
                    value: rec.bestTier == 'NONE'
                        ? '未挑战'
                        : raidTierZh(rec.bestTier),
                    accent: raidTierColor(rec.bestTier),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          '选择难度档位 // DIFFICULTY TIER',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
            color: Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 10),

        for (final diff in RaidDifficulty.values) ...[
          _DifficultyTierCard(
            difficulty: diff,
            selected: _difficulty == diff,
            cleared: rec.clearedDifficulties.contains(diff.label),
            onTap: () {
              BaHaptics.selection();
              setState(() => _difficulty = diff);
            },
          ),
          const SizedBox(height: 8),
        ],

        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SchaleSkewButton(
            label: _loadingRaid
                ? '正在部署面试官战区...'
                : '出击总力战（${_difficulty.label} · ${_difficulty.questionCount} 题）',
            icon: Icons.local_fire_department_rounded,
            fillColor: _difficulty.color,
            depthColor: const Color(0xFF0A1324),
            textColor: const Color(0xFF0B1426),
            expand: true,
            onPressed: _loadingRaid ? null : _startRaid,
          ),
        ),
      ],
    );
  }

  Widget _buildActiveRaid() {
    final q = _questions[_qIndex];
    final answered = _currentResult != null;
    final hpRatio = _bossMaxHp > 0 ? (_bossHp / _bossMaxHp).clamp(0.0, 1.0) : 0.0;

    return Column(
      children: [
        // Live Boss HP & Timer Tactical HUD
        Container(
          margin: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFF13223D),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _boss.accent.withValues(alpha: 0.55),
              width: 1.3,
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(_boss.emblem, color: _boss.accent, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_boss.name} · ${_difficulty.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _secondsLeft <= 30
                          ? const Color(0xFFFF3B6B)
                          : Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.timer_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatTime(_secondsLeft),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Boss HP Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  height: 11,
                  color: Colors.white.withValues(alpha: 0.12),
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    widthFactor: hpRatio,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [const Color(0xFFFF3B6B), _boss.accent],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Text(
                    'BOSS HP $_bossHp / $_bossMaxHp',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFF94B2),
                    ),
                  ),
                  const Spacer(),
                  if (_combo >= 2) ...[
                    SchaleSkewBadge(
                      text: '${_combo}x COMBO',
                      bg: const Color(0xFFFFD84D),
                      fg: const Color(0xFF0B1426),
                      fontSize: 9.5,
                    ),
                    const SizedBox(width: 8),
                  ],
                  // Sensei Shield Hearts
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      _difficulty.maxHearts,
                      (i) => Padding(
                        padding: const EdgeInsets.only(left: 2),
                        child: Icon(
                          i < _hearts
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 15,
                          color: i < _hearts
                              ? const Color(0xFFFF5C8A)
                              : Colors.white24,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (_damageBanner != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _lastHitCorrect
                    ? const Color(0xFF10B981).withValues(alpha: 0.2)
                    : const Color(0xFFF43F5E).withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _lastHitCorrect
                      ? const Color(0xFF34D399)
                      : const Color(0xFFFB7185),
                ),
              ),
              child: Text(
                _damageBanner!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: _lastHitCorrect
                      ? const Color(0xFF6EE7B7)
                      : const Color(0xFFFDA4AF),
                ),
              ),
            ).animate().fadeIn(duration: 140.ms).shakeX(hz: 3, amount: _lastHitCorrect ? 0 : 4),
          ),

        // Question & Options
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13223D),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SchaleSkewBadge(
                            text: 'Q${_qIndex + 1}/${_questions.length} · ${q.roleTag}',
                            bg: _boss.accent.withValues(alpha: 0.22),
                            fg: _boss.accent,
                            fontSize: 10,
                          ),
                          const SizedBox(width: 6),
                          SchaleSkewBadge(
                            text: q.interviewFreq,
                            bg: const Color(0xFFFFB82E).withValues(alpha: 0.22),
                            fg: const Color(0xFFFFD84D),
                            fontSize: 10,
                          ),
                          const Spacer(),
                          BaSpeakButton(
                            id: 'raid_q_${q.id}',
                            text: q.prompt,
                            compact: true,
                            accentColor: _boss.accent,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        q.prompt,
                        style: const TextStyle(
                          fontSize: 15.5,
                          height: 1.55,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (q.contextSnippet != null &&
                          q.contextSnippet!.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A1324),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Text(
                            q.contextSnippet!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: Color(0xFF93C5FD),
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final opt in q.options) ...[
                  _RaidOptionCard(
                    opt: opt,
                    answered: answered,
                    isSelected: _selectedOptionId == opt.id,
                    isCorrectOption:
                        answered && _currentResult!.correctOptionId == opt.id,
                    onTap: answered ? null : () => _answerOption(opt),
                  ),
                  const SizedBox(height: 9),
                ],
                if (answered) ...[
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF15284A),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _currentResult!.isCorrect
                            ? const Color(0xFF34D399)
                            : const Color(0xFFFB7185),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentResult!.isCorrect
                              ? '解析 · 完美命中面试要点'
                              : '解析 · 面试官扣分点',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: _currentResult!.isCorrect
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFFFDA4AF),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _currentResult!.explanation,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        if (answered)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1A30),
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: SchaleSkewButton(
                  label: (_hearts <= 0 ||
                          _bossHp <= 0 ||
                          _qIndex + 1 >= _questions.length)
                      ? '结束战斗 · 查看总力战战报'
                      : '继续下一击 (${_qIndex + 2}/${_questions.length})',
                  icon: Icons.bolt_rounded,
                  fillColor: _boss.accent,
                  depthColor: const Color(0xFF08101E),
                  textColor: const Color(0xFF0B1426),
                  expand: true,
                  onPressed: _nextOrFinish,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRaidResult() {
    final tierColor = raidTierColor(_finalTier);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF152747),
                tierColor.withValues(alpha: 0.2),
              ],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: tierColor.withValues(alpha: 0.7), width: 1.8),
          ),
          child: Column(
            children: [
              SchaleSkewBadge(
                text: _victory ? 'TOTAL ASSAULT CLEAR!' : 'RAID FINISHED',
                bg: tierColor,
                fg: const Color(0xFF0B1426),
                fontSize: 11,
              ),
              const SizedBox(height: 14),
              Icon(
                Icons.emoji_events_rounded,
                size: 58,
                color: tierColor,
              ).animate().scale(
                    begin: const Offset(0.5, 0.5),
                    end: const Offset(1, 1),
                    curve: Curves.elasticOut,
                    duration: 500.ms,
                  ),
              const SizedBox(height: 6),
              Text(
                raidTierZh(_finalTier),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: tierColor,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$_finalScore PT',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: Colors.white,
                    ),
                  ),
                  if (_isNewRecord) ...[
                    const SizedBox(width: 8),
                    const SchaleSkewBadge(
                      text: 'NEW RECORD',
                      bg: Color(0xFFFF3B6B),
                      fg: Colors.white,
                      fontSize: 9.5,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '答对 $_correctCount / ${_questions.length} · 最高连击 ${_maxCombo}x · 剩余时间 ${_formatTime(_secondsLeft)}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _DarkStatChip(
                    label: '获得经验',
                    value: '+$_xpAwarded EXP',
                    accent: const Color(0xFF4ADE80),
                  ),
                  const SizedBox(width: 10),
                  _DarkStatChip(
                    label: '青辉石奖励',
                    value: '+$_pyroAwarded 💎',
                    accent: SchaleTokens.electricCyan,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Post-Raid AI Interviewer Follow-up!
              SizedBox(
                width: double.infinity,
                child: SchaleSkewButton(
                  label: _missed.isNotEmpty
                      ? '呼出 AI 面试官语音/文字追问 ${_missed.length} 道错题'
                      : '呼出 AI 面试官进行终面深度加试',
                  icon: Icons.record_voice_over_rounded,
                  fillColor: SchaleTokens.ssrPink,
                  depthColor: BaColors.momoPinkDepth,
                  textColor: Colors.white,
                  expand: true,
                  onPressed: () {
                    BaHaptics.button();
                    final firstMissed = _missed.firstOrNull;
                    showMomoTutorSheet(
                      context,
                      questionId: firstMissed?.q.id,
                      selectedOptionId: firstMissed != null
                          ? _submittedAnswers[firstMissed.q.id]
                          : null,
                      contextTitle: '总力战复盘 · ${_boss.name}',
                      initialPersona: TutorPersona.interviewer,
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        BaHaptics.selection();
                        setState(() => _phase = 0);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.3),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('换 Boss / 换难度'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _startRaid,
                      style: FilledButton.styleFrom(
                        backgroundColor: _boss.accent,
                        foregroundColor: const Color(0xFF0B1426),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        '再战一局',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_missed.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            '战损复盘（已自动收录进「悬赏通缉」错题本 · ${_missed.length} 题）',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: Color(0xFFFDA4AF),
            ),
          ),
          const SizedBox(height: 10),
          for (final item in _missed)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF13223D),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFFFB7185).withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.q.prompt,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.r.explanation,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _DifficultyTierCard extends StatelessWidget {
  final RaidDifficulty difficulty;
  final bool selected;
  final bool cleared;
  final VoidCallback onTap;

  const _DifficultyTierCard({
    required this.difficulty,
    required this.selected,
    required this.cleared,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return BaPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? difficulty.color.withValues(alpha: 0.18)
              : const Color(0xFF111E36),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? difficulty.color
                : Colors.white.withValues(alpha: 0.12),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            SchaleSkewBadge(
              text: difficulty.label.toUpperCase(),
              bg: difficulty.color,
              fg: const Color(0xFF0B1426),
              fontSize: 10,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${difficulty.zhLabel} · ${difficulty.questionCount} 题 · 限时 ${difficulty.timeLimitSeconds ~/ 60} 分钟',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    '容错 ${difficulty.maxHearts} 心 · 奖励 +${difficulty.baseXp} EXP / +${difficulty.basePyroxene} 💎',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            if (cleared)
              const Icon(
                Icons.verified_rounded,
                color: Color(0xFF4ADE80),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}

class _RaidOptionCard extends StatelessWidget {
  final QuizOption opt;
  final bool answered;
  final bool isSelected;
  final bool isCorrectOption;
  final VoidCallback? onTap;

  const _RaidOptionCard({
    required this.opt,
    required this.answered,
    required this.isSelected,
    required this.isCorrectOption,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color bg = const Color(0xFF13223D);
    Color border = Colors.white.withValues(alpha: 0.15);
    if (answered) {
      if (isCorrectOption) {
        bg = const Color(0xFF064E3B);
        border = const Color(0xFF34D399);
      } else if (isSelected) {
        bg = const Color(0xFF4C0519);
        border = const Color(0xFFFB7185);
      }
    }

    return BaPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: answered && (isCorrectOption || isSelected) ? 1.8 : 1.1),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: answered && isCorrectOption
                    ? const Color(0xFF10B981)
                    : answered && isSelected
                        ? const Color(0xFFF43F5E)
                        : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(
                opt.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                opt.text,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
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

class _DarkStatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color accent;

  const _DarkStatChip({
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RaidBackdropPainter extends CustomPainter {
  final Color accent;
  const _RaidBackdropPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A1324), Color(0xFF0F1E38), Color(0xFF08101E)],
        ).createShader(rect),
    );
    final grid = Paint()
      ..color = accent.withValues(alpha: 0.06)
      ..strokeWidth = 0.8;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    // Top-right neon hazard beam
    final beam = Path()
      ..moveTo(size.width * 0.55, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width * 0.72, size.height * 0.45)
      ..lineTo(size.width * 0.28, size.height * 0.45)
      ..close();
    canvas.drawPath(
      beam,
      Paint()..color = accent.withValues(alpha: 0.06),
    );
  }

  @override
  bool shouldRepaint(covariant _RaidBackdropPainter oldDelegate) =>
      oldDelegate.accent != accent;
}
