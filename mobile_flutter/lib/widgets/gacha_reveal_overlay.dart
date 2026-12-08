import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/gacha_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_motion.dart';
import 'ba_schale_ui.dart';

/// 碧蓝档案同款全屏招募演出：
/// 阶段 1: 递交档案信封（蓝光 / 粉彩光）
/// 阶段 2: 老师手写签字板批复（支持蓝转粉逆转彩光彩蛋 + 一加 X 轴马达递进震动）
/// 阶段 3: 120Hz 粒子拆封爆发 + 蓝/金/粉彩档案卡 3D 翻牌 → 点击卡片「立即出击学习」
Future<GachaCardItem?> showGachaRevealCeremony(
  BuildContext context, {
  required GachaPullResult result,
}) {
  return Navigator.of(context, rootNavigator: true).push<GachaCardItem?>(
    PageRouteBuilder<GachaCardItem?>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (_, __, ___) => _GachaCeremonyScreen(result: result),
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    ),
  );
}

enum _CeremonyPhase { envelope, sign, upgradeFlash, reveal }

class _GachaCeremonyScreen extends ConsumerStatefulWidget {
  final GachaPullResult result;
  const _GachaCeremonyScreen({required this.result});

  @override
  ConsumerState<_GachaCeremonyScreen> createState() =>
      _GachaCeremonyScreenState();
}

class _GachaCeremonyScreenState extends ConsumerState<_GachaCeremonyScreen>
    with TickerProviderStateMixin {
  _CeremonyPhase _phase = _CeremonyPhase.envelope;
  late final AnimationController _ambientCtrl;
  late final AnimationController _burstCtrl;

  // Signature pad strokes
  final List<List<Offset>> _strokes = [];
  double _strokeDistance = 0;
  int _lastTickBucket = 0;
  bool _signApproved = false;

  // Revealed folder indices in Phase 3
  final Set<int> _flippedIndices = {};
  Timer? _phaseTimer;

  bool get _initialPink =>
      widget.result.hasSsr && !widget.result.isFakeoutUpgrade;

  bool get _currentlyPink =>
      _initialPink ||
      (_phase == _CeremonyPhase.upgradeFlash || _phase == _CeremonyPhase.reveal) &&
          widget.result.hasSsr;

  @override
  void initState() {
    super.initState();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();

    _burstCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );

    if (_initialPink) {
      BaHaptics.celebrate();
    } else {
      BaHaptics.button();
    }

    // Auto-advance from brief envelope entrance into Sensei signature pad
    _phaseTimer = Timer(
      Duration(milliseconds: BaHaptics.reducedMotion ? 320 : 900),
      () {
        if (mounted && _phase == _CeremonyPhase.envelope) {
          setState(() => _phase = _CeremonyPhase.sign);
        }
      },
    );
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _ambientCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  void _skipAll() {
    _phaseTimer?.cancel();
    BaHaptics.selection();
    setState(() {
      _phase = _CeremonyPhase.reveal;
      for (int i = 0; i < widget.result.cards.length; i++) {
        _flippedIndices.add(i);
      }
    });
    if (widget.result.hasSsr) {
      BaHaptics.gachaSsrBurst();
    }
  }

  void _completeSignature() {
    if (_signApproved) return;
    _signApproved = true;
    _phaseTimer?.cancel();

    if (widget.result.isFakeoutUpgrade) {
      // Iconic Blue -> Pink reversal flash!!
      BaHaptics.gachaSsrBurst();
      setState(() => _phase = _CeremonyPhase.upgradeFlash);
      _burstCtrl.forward(from: 0);
      _phaseTimer = Timer(const Duration(milliseconds: 920), () {
        if (!mounted) return;
        setState(() => _phase = _CeremonyPhase.reveal);
        if (widget.result.cards.length == 1) {
          _flipCard(0);
        }
      });
    } else {
      if (widget.result.hasSsr) {
        BaHaptics.gachaSsrBurst();
      } else {
        BaHaptics.celebrate();
      }
      _burstCtrl.forward(from: 0);
      setState(() => _phase = _CeremonyPhase.reveal);
      if (widget.result.cards.length == 1) {
        Timer(const Duration(milliseconds: 220), () {
          if (mounted) _flipCard(0);
        });
      }
    }
  }

  void _flipCard(int idx) {
    if (_flippedIndices.contains(idx)) return;
    final card = widget.result.cards[idx];
    if (card.rarity == GachaRarity.ssr) {
      BaHaptics.gachaSsrBurst();
    } else if (card.rarity == GachaRarity.sr) {
      BaHaptics.quizCorrect();
    } else {
      BaHaptics.paging();
    }
    setState(() => _flippedIndices.add(idx));
  }

  void _flipAll() {
    if (_flippedIndices.length >= widget.result.cards.length) return;
    if (widget.result.hasSsr) {
      BaHaptics.gachaSsrBurst();
    } else {
      BaHaptics.celebrate();
    }
    setState(() {
      for (int i = 0; i < widget.result.cards.length; i++) {
        _flippedIndices.add(i);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final showArt = !settings.pureTerminalMode &&
        hasValidCustomImage(settings.customGachaImagePath);

    return Scaffold(
      backgroundColor: BaColors.bgCanvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Dynamic Background (User's custom gacha artwork OR Schale Halo Backdrop)
          if (showArt)
            Stack(
              fit: StackFit.expand,
              children: [
                SchaleArtwork(
                  customFilePath: settings.customGachaImagePath,
                  fit: BoxFit.cover,
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 350),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: _currentlyPink
                          ? [
                              SchaleTokens.ssrPink.withValues(alpha: 0.24),
                              const Color(0xCCFFFFFF),
                              const Color(0xECFFF0F7),
                            ]
                          : [
                              BaColors.brandPrimary.withValues(alpha: 0.18),
                              const Color(0xC8EAF6FF),
                              const Color(0xECEAF6FF),
                            ],
                    ),
                  ),
                ),
              ],
            )
          else
            AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              child: SchaleHaloBackdrop(pinkGlow: _currentlyPink),
            ),

          // 2. Rotating 120Hz Sunbeam / Particle Aura
          if (!BaHaptics.reducedMotion)
            AnimatedBuilder(
              animation: _ambientCtrl,
              builder: (_, __) => CustomPaint(
                painter: _GachaAuraPainter(
                  t: _ambientCtrl.value,
                  isPink: _currentlyPink,
                  burst: _burstCtrl.value,
                ),
                size: Size.infinite,
              ),
            ),

          // 3. Foreground Ceremony Phases
          SafeArea(
            child: Column(
              children: [
                // Top Telemetry + Skip Button
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    children: [
                      SchaleSkewBadge(
                        text: _currentlyPink
                            ? 'SCHALE // SSR SIGNAL'
                            : 'SCHALE // RECRUITMENT',
                        bg: _currentlyPink
                            ? SchaleTokens.ssrPink
                            : BaColors.inkPrimary,
                        fg: _currentlyPink
                            ? Colors.white
                            : SchaleTokens.electricCyan,
                      ),
                      const Spacer(),
                      if (_phase != _CeremonyPhase.reveal ||
                          _flippedIndices.length < widget.result.cards.length)
                        BaSpringTap(
                          onTap: _skipAll,
                          scaleTo: 0.94,
                          child: SchaleSkewBox(
                            color: BaColors.bgSurface.withValues(alpha: 0.92),
                            borderColor: BaColors.borderSky,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 13, vertical: 6),
                            child: const Text(
                              '跳过演出 »',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: BaColors.inkPrimary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Main Stage
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    child: switch (_phase) {
                      _CeremonyPhase.envelope => _buildEnvelopePhase(),
                      _CeremonyPhase.sign => _buildSignPhase(),
                      _CeremonyPhase.upgradeFlash => _buildUpgradeFlashPhase(),
                      _CeremonyPhase.reveal => _buildRevealPhase(),
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnvelopePhase() {
    final isPink = _initialPink;
    return GestureDetector(
      key: const ValueKey('phase_envelope'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _phaseTimer?.cancel();
        setState(() => _phase = _CeremonyPhase.sign);
      },
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SchaleEnvelopeArt(isPink: isPink, scale: 1.08)
                  .animate()
                  .scale(
                    begin: const Offset(0.76, 0.76),
                    end: const Offset(1.0, 1.0),
                    duration: 420.ms,
                    curve: Curves.easeOutBack,
                  )
                  .fadeIn(duration: 280.ms),
              const SizedBox(height: 28),
              SchaleSkewBox(
                color: BaColors.bgSurface.withValues(alpha: 0.94),
                borderColor: isPink ? SchaleTokens.ssrPink : BaColors.borderSky,
                borderWidth: 1.6,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  children: [
                    Text(
                      isPink
                          ? '检测到彩光高能波动！请老师批复档案'
                          : '新的学习档案信封已送达，请老师签字',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: isPink
                            ? SchaleTokens.ssrPink
                            : BaColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '轻触屏幕立即进入签字批复',
                      style: TextStyle(
                        fontSize: 11.5,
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

  Widget _buildSignPhase() {
    final isPink = _initialPink;
    final accent = isPink ? SchaleTokens.ssrPink : BaColors.brandPrimary;

    return Padding(
      key: const ValueKey('phase_sign'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      child: Column(
        children: [
          const SizedBox(height: 6),
          _SchaleEnvelopeArt(isPink: isPink, scale: 0.78),
          const SizedBox(height: 16),
          Text(
            '请老师在下方签署批准 · SIGN TO APPROVE',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
              color: accent,
            ),
          ),
          const SizedBox(height: 10),

          // Interactive Signature Board (CustomPainter)
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460, maxHeight: 280),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: BaColors.bgSurface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isPink ? SchaleTokens.ssrPink : BaColors.brandPrimary,
                    width: 2.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.22),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Stack(
                    children: [
                      const SchaleGridOverlay(spacing: 20),
                      Positioned(
                        left: 16,
                        top: 12,
                        child: Text(
                          'SCHALE APPROVAL FORM // ${widget.result.cards.length}x',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: BaColors.inkTertiary.withValues(alpha: 0.8),
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      if (_strokes.isEmpty)
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.gesture_rounded,
                                size: 36,
                                color: accent.withValues(alpha: 0.55),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '手指在此任意划一笔签字拆封',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: BaColors.inkSecondary
                                      .withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (details) {
                            BaHaptics.gachaSignTick();
                            setState(() {
                              _strokes.add([details.localPosition]);
                            });
                          },
                          onPanUpdate: (details) {
                            if (_strokes.isEmpty) return;
                            final cur = _strokes.last;
                            final prev = cur.last;
                            final delta =
                                (details.localPosition - prev).distance;
                            _strokeDistance += delta;
                            final bucket = (_strokeDistance / 36).floor();
                            if (bucket > _lastTickBucket) {
                              _lastTickBucket = bucket;
                              BaHaptics.gachaSignTick();
                            }
                            setState(() => cur.add(details.localPosition));
                          },
                          onPanEnd: (_) {
                            if (_strokeDistance >= 38) {
                              _completeSignature();
                            }
                          },
                          child: CustomPaint(
                            painter: _SignaturePainter(
                              strokes: _strokes,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: SchaleHazardStripe(
                          height: 6,
                          color: accent,
                          opacity: 0.28,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),
          SchaleSkewButton(
            label: '直接盖章批准拆封',
            icon: Icons.verified_rounded,
            fillColor: accent,
            depthColor: isPink
                ? BaColors.momoPinkDepth
                : BaColors.brandPrimaryDepth,
            showChevrons: true,
            onPressed: _completeSignature,
          ),
        ],
      ),
    );
  }

  Widget _buildUpgradeFlashPhase() {
    return Center(
      key: const ValueKey('phase_upgrade'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SchaleEnvelopeArt(isPink: true, scale: 1.2)
              .animate()
              .shake(hz: 8, duration: 480.ms, offset: const Offset(5, 2))
              .scale(
                begin: const Offset(0.95, 0.95),
                end: const Offset(1.12, 1.12),
                duration: 500.ms,
                curve: Curves.easeOutBack,
              ),
          const SizedBox(height: 24),
          SchaleSkewBox(
            gradient: const LinearGradient(
              colors: [SchaleTokens.ssrPink, SchaleTokens.ssrViolet],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            shadows: [
              BoxShadow(
                color: SchaleTokens.ssrPink.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
            child: const Text(
              '✦ 蓝转粉逆转！必考王牌 SSR 降临 ✦',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
          )
              .animate()
              .scale(begin: const Offset(0.7, 0.7), duration: 360.ms, curve: Curves.elasticOut)
              .fadeIn(duration: 200.ms),
        ],
      ),
    );
  }

  Widget _buildRevealPhase() {
    final cards = widget.result.cards;
    final allFlipped = _flippedIndices.length >= cards.length;

    return Column(
      key: const ValueKey('phase_reveal'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      allFlipped ? '招募档案已解封 · 点选出击' : '轻触档案袋翻开你的学习目标',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: BaColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '点击任意已翻开的卡片即可立即开始对应微课 / 动画词典 / 刷题',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: BaColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!allFlipped) ...[
                const SizedBox(width: 8),
                SchaleSkewButton(
                  label: '全部翻开',
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  fillColor: BaColors.inkPrimary,
                  depthColor: const Color(0xFF1A2540),
                  onPressed: _flipAll,
                ),
              ],
            ],
          ),
        ),

        Expanded(
          child: cards.length == 1
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: _ArchiveRevealCard(
                        card: cards.first,
                        flipped: _flippedIndices.contains(0),
                        large: true,
                        onFlip: () => _flipCard(0),
                        onDeploy: () => Navigator.of(context).pop(cards.first),
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: cards.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final card = cards[idx];
                    return _ArchiveRevealCard(
                      card: card,
                      flipped: _flippedIndices.contains(idx),
                      large: false,
                      onFlip: () => _flipCard(idx),
                      onDeploy: () => Navigator.of(context).pop(card),
                    )
                        .animate()
                        .fadeIn(delay: (55 * idx).ms, duration: 240.ms)
                        .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic);
                  },
                ),
        ),

        // Bottom Bar
        Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          decoration: BoxDecoration(
            color: BaColors.bgSurface.withValues(alpha: 0.94),
            border: const Border(top: BorderSide(color: BaColors.borderSky)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SchaleSkewButton(
                  label: '收进图鉴并返回',
                  fillColor: BaColors.bgSubtle,
                  depthColor: BaColors.borderSky,
                  textColor: BaColors.inkPrimary,
                  borderColor: BaColors.borderSky,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(null),
                ),
              ),
              if (allFlipped) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: SchaleSkewButton(
                    label: '出击最强档案',
                    icon: Icons.bolt_rounded,
                    showChevrons: true,
                    expand: true,
                    fillColor: widget.result.hasSsr
                        ? SchaleTokens.ssrPink
                        : BaColors.brandPrimary,
                    depthColor: widget.result.hasSsr
                        ? BaColors.momoPinkDepth
                        : BaColors.brandPrimaryDepth,
                    onPressed: () {
                      // Pick highest rarity card (preferring SSR > SR > R)
                      final sorted = [...cards]..sort(
                          (a, b) => b.rarity.index.compareTo(a.rarity.index),
                        );
                      Navigator.of(context).pop(sorted.first);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 碧蓝档案信封矢量视觉（高光信封 + 光环封蜡）
class _SchaleEnvelopeArt extends StatelessWidget {
  final bool isPink;
  final double scale;
  const _SchaleEnvelopeArt({required this.isPink, this.scale = 1.0});

  @override
  Widget build(BuildContext context) {
    final glowColor = isPink ? SchaleTokens.ssrPink : BaColors.brandPrimary;
    return Transform.scale(
      scale: scale,
      child: Container(
        width: 230,
        height: 146,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isPink
                ? const [Color(0xFFFFFFFF), Color(0xFFFFF0F7), Color(0xFFF3E8FF)]
                : const [Color(0xFFFFFFFF), Color(0xFFF2FAFF), Color(0xFFDFF2FF)],
          ),
          border: Border.all(color: glowColor, width: 2.2),
          boxShadow: [
            BoxShadow(
              color: glowColor.withValues(alpha: isPink ? 0.42 : 0.28),
              blurRadius: isPink ? 36 : 24,
              spreadRadius: isPink ? 4 : 1,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Flap diagonal lines
            Positioned.fill(
              child: CustomPaint(
                painter: _EnvelopeFlapPainter(color: glowColor),
              ),
            ),
            // Center Halo Wax Seal
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: isPink
                        ? const [SchaleTokens.ssrPink, SchaleTokens.ssrViolet]
                        : const [SchaleTokens.electricCyan, BaColors.brandPrimary],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glowColor.withValues(alpha: 0.4),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Icon(
                  isPink ? Icons.auto_awesome_rounded : Icons.school_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
            Positioned(
              left: 14,
              bottom: 10,
              child: Text(
                'SCHALE // ARCHIVE',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                  color: glowColor.withValues(alpha: 0.78),
                ),
              ),
            ),
            Positioned(
              right: 14,
              bottom: 10,
              child: Text(
                isPink ? '★★★ SSR' : 'CONFIDENTIAL',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  color: glowColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnvelopeFlapPainter extends CustomPainter {
  final Color color;
  const _EnvelopeFlapPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(8, 8)
      ..lineTo(size.width / 2, size.height * 0.56)
      ..lineTo(size.width - 8, 8);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _EnvelopeFlapPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final Color color;
  const _SignaturePainter({required this.strokes, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final core = Paint()
      ..color = color
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final pts in strokes) {
      if (pts.length < 2) continue;
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (int i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      canvas.drawPath(path, glow);
      canvas.drawPath(path, core);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}

class _GachaAuraPainter extends CustomPainter {
  final double t;
  final bool isPink;
  final double burst;

  const _GachaAuraPainter({
    required this.t,
    required this.isPink,
    required this.burst,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.36);
    final maxR =
        math.sqrt(size.width * size.width + size.height * size.height) * 0.72;
    final baseColor = isPink ? SchaleTokens.ssrPink : SchaleTokens.electricCyan;

    // Soft rotating sunbeams
    const rays = 12;
    final rayPaint = Paint()
      ..color = baseColor.withValues(alpha: isPink ? 0.085 : 0.055)
      ..style = PaintingStyle.fill;
    for (int i = 0; i < rays; i++) {
      final a0 = (i / rays) * math.pi * 2 + t * math.pi * 2;
      final a1 = a0 + 0.14;
      final path = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(center.dx + math.cos(a0) * maxR,
            center.dy + math.sin(a0) * maxR)
        ..lineTo(center.dx + math.cos(a1) * maxR,
            center.dy + math.sin(a1) * maxR)
        ..close();
      canvas.drawPath(path, rayPaint);
    }

    // Burst shockwave ring when opening
    if (burst > 0 && burst < 1) {
      final r = maxR * 0.85 * Curves.easeOutCubic.transform(burst);
      final alpha = (1.0 - burst).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = baseColor.withValues(alpha: alpha * 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * alpha,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GachaAuraPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.isPink != isPink ||
      oldDelegate.burst != burst;
}

/// 档案袋 → 3D 翻转揭晓学习卡片
class _ArchiveRevealCard extends StatelessWidget {
  final GachaCardItem card;
  final bool flipped;
  final bool large;
  final VoidCallback onFlip;
  final VoidCallback onDeploy;

  const _ArchiveRevealCard({
    required this.card,
    required this.flipped,
    required this.large,
    required this.onFlip,
    required this.onDeploy,
  });

  (Color main, Color soft, Color depth, String folderLabel) _palette() =>
      switch (card.rarity) {
        GachaRarity.ssr => (
            SchaleTokens.ssrPink,
            SchaleTokens.ssrSoft,
            BaColors.momoPinkDepth,
            '粉彩王牌档案 · SSR'
          ),
        GachaRarity.sr => (
            SchaleTokens.srGold,
            SchaleTokens.srSoft,
            const Color(0xFFD98E00),
            '金色高频档案 · SR'
          ),
        GachaRarity.r => (
            SchaleTokens.rBlue,
            SchaleTokens.rSoft,
            BaColors.brandPrimaryDepth,
            '天青标准档案 · R'
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (main, soft, depth, folderLabel) = _palette();

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: flipped ? 1.0 : 0.0),
      duration: BaHaptics.reducedMotion
          ? const Duration(milliseconds: 140)
          : const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, value, _) {
        final isFront = value >= 0.5;
        final angle = value * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(isFront ? angle - math.pi : angle),
          child: isFront
              ? _buildRevealedFace(main, soft, depth)
              : _buildSealedFolder(main, soft, folderLabel),
        );
      },
    );
  }

  Widget _buildSealedFolder(Color main, Color soft, String folderLabel) {
    return BaSpringTap(
      onTap: onFlip,
      scaleTo: 0.96,
      child: Container(
        height: large ? 220 : 88,
        padding: EdgeInsets.all(large ? 22 : 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: card.rarity == GachaRarity.ssr
                ? const [Color(0xFFFFD6EA), Color(0xFFEDE2FF), Color(0xFFD6F2FF)]
                : [soft, BaColors.bgSurface],
          ),
          borderRadius: BorderRadius.circular(large ? 24 : 18),
          border: Border.all(color: main, width: 2.0),
          boxShadow: [
            BoxShadow(
              color: main.withValues(alpha: card.rarity == GachaRarity.ssr ? 0.32 : 0.16),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: large
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.mail_lock_rounded, size: 46, color: main),
                  const SizedBox(height: 12),
                  SchaleSkewBadge(text: folderLabel, bg: main, fg: Colors.white),
                  const SizedBox(height: 10),
                  const Text(
                    '点击拆封查看学习档案',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: BaColors.inkSecondary,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: main.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.folder_special_rounded,
                        color: main, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SchaleSkewBadge(
                          text: folderLabel,
                          bg: main,
                          fg: Colors.white,
                          fontSize: 10,
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          '轻触翻开此档案袋 »',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: BaColors.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.touch_app_rounded, color: main, size: 22),
                ],
              ),
      ),
    );
  }

  Widget _buildRevealedFace(Color main, Color soft, Color depth) {
    final kindLabel = switch (card.kind) {
      GachaCardKind.lesson => '核心微课',
      GachaCardKind.term => '交互词典',
      GachaCardKind.quiz => '面试刷题',
    };
    final kindIcon = switch (card.kind) {
      GachaCardKind.lesson => Icons.menu_book_rounded,
      GachaCardKind.term => Icons.style_rounded,
      GachaCardKind.quiz => Icons.bolt_rounded,
    };

    return Container(
      padding: EdgeInsets.all(large ? 20 : 14),
      decoration: BoxDecoration(
        color: BaColors.bgSurface,
        borderRadius: BorderRadius.circular(large ? 24 : 18),
        border: Border.all(color: main, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: main.withValues(alpha: card.rarity == GachaRarity.ssr ? 0.24 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: large
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SchaleSkewBadge(
                      text: '${card.rarity.code} ${card.rarity.stars}',
                      bg: main,
                      fg: Colors.white,
                    ),
                    const SizedBox(width: 8),
                    SchaleSkewBadge(
                      text: kindLabel,
                      bg: soft,
                      fg: depth,
                      border: main.withValues(alpha: 0.4),
                    ),
                    const Spacer(),
                    if (card.stackCount > 1)
                      SchaleSkewBadge(
                        text: '重复 ×${card.stackCount} · 置顶必学',
                        bg: BaColors.sparkYellow,
                        fg: BaColors.sparkYellowInk,
                      )
                    else if (card.isNew)
                      const SchaleSkewBadge(
                        text: 'NEW!',
                        bg: BaColors.sparkYellow,
                        fg: BaColors.sparkYellowInk,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  card.title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: BaColors.inkPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  card.subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: BaColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                SchaleSkewButton(
                  label: '立即出击学习',
                  icon: kindIcon,
                  fillColor: main,
                  depthColor: depth,
                  showChevrons: true,
                  expand: true,
                  onPressed: onDeploy,
                ),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: soft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: main.withValues(alpha: 0.45)),
                  ),
                  child: Icon(kindIcon, color: main, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SchaleSkewBadge(
                            text: '${card.rarity.code} ${card.rarity.stars}',
                            bg: main,
                            fg: Colors.white,
                            fontSize: 9.5,
                          ),
                          Text(
                            card.tag,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: depth,
                            ),
                          ),
                          if (card.stackCount > 1)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: BaColors.sparkYellowSoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: BaColors.sparkYellowBorder),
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
                            )
                          else if (card.isNew)
                            const Text(
                              'NEW',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: BaColors.sparkYellowInk,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        card.title,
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
                        card.subtitle,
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
                const SizedBox(width: 8),
                SchaleSkewButton(
                  label: '出击',
                  fillColor: main,
                  depthColor: depth,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  onPressed: onDeploy,
                ),
              ],
            ),
    );
  }
}
