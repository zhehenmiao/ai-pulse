import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/ba_tokens.dart';
import '../utils/ba_haptics.dart';
import 'ba_schale_ui.dart';

/// 120Hz「什亭之匣接入」开屏动画（~1.35 秒自动淡入大厅，点击屏幕任意处秒跳）
class BaShittimIntroOverlay extends StatefulWidget {
  final String senseiName;
  final VoidCallback onFinished;

  const BaShittimIntroOverlay({
    super.key,
    required this.senseiName,
    required this.onFinished,
  });

  @override
  State<BaShittimIntroOverlay> createState() => _BaShittimIntroOverlayState();
}

class _BaShittimIntroOverlayState extends State<BaShittimIntroOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1380),
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    // Trigger luminous Shittim Chest boot chime shortly after first frame
    Future.delayed(const Duration(milliseconds: 140), () {
      if (mounted && !_dismissed) {
        BaHaptics.playSfx('boot');
      }
    });
    _ctrl.forward();
  }

  void _finish() {
    if (_dismissed) return;
    _dismissed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        BaHaptics.selection();
        _finish();
      },
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = _ctrl.value;
          // Smooth exit fade during the final 22% (0.78 -> 1.0)
          final exitT = ((t - 0.78) / 0.22).clamp(0.0, 1.0);
          final opacity = (1.0 - Curves.easeInCubic.transform(exitT)).clamp(0.0, 1.0);
          final exitScale = 1.0 + Curves.easeOutCubic.transform(exitT) * 0.045;

          final haloIn = Curves.easeOutBack.transform((t / 0.44).clamp(0.0, 1.0));
          final titleIn = Curves.easeOutCubic.transform(((t - 0.16) / 0.30).clamp(0.0, 1.0));
          final welcomeIn = Curves.easeOutCubic.transform(((t - 0.34) / 0.26).clamp(0.0, 1.0));

          return Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: exitScale,
              child: Material(
                color: Colors.transparent,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Seamless sky-mist tactical backdrop + animated rings & scanning laser
                    CustomPaint(
                      painter: _ShittimIntroPainter(
                        progress: t,
                        haloScale: haloIn,
                      ),
                    ),
                    SafeArea(
                      child: Column(
                        children: [
                          // Top subtle telemetry bar
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                            child: Row(
                              children: [
                                const SchaleSkewBadge(
                                  text: 'SHITTIM CHEST // OS',
                                  bg: BaColors.inkPrimary,
                                  fg: SchaleTokens.electricCyan,
                                  fontSize: 9.5,
                                ),
                                const Spacer(),
                                Text(
                                  'TAP TO SKIP »',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.0,
                                    color: BaColors.inkSecondary
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(flex: 5),
                          // Center spacing reserved for painted animated Schale Halo
                          const SizedBox(height: 152),
                          const SizedBox(height: 20),
                          // Brand Title Reveal
                          Opacity(
                            opacity: titleIn,
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - titleIn) * 16),
                              child: Column(
                                children: [
                                  const Text(
                                    '蔚蓝智档',
                                    style: TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w900,
                                      color: BaColors.inkPrimary,
                                      letterSpacing: 3.0,
                                      height: 1.05,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 24,
                                        height: 2,
                                        color: SchaleTokens.electricCyan,
                                      ),
                                      const Padding(
                                        padding:
                                            EdgeInsets.symmetric(horizontal: 10),
                                        child: Text(
                                          'BLUE PULSE',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            fontStyle: FontStyle.italic,
                                            letterSpacing: 2.6,
                                            color: BaColors.brandPrimary,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: 24,
                                        height: 2,
                                        color: SchaleTokens.ssrPink,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          // Personalized Sensei Welcome Ribbon
                          Opacity(
                            opacity: welcomeIn,
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - welcomeIn) * 10),
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.skewX(SchaleTokens.skew),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF132645),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: SchaleTokens.electricCyan
                                          .withValues(alpha: 0.7),
                                      width: 1.3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: BaColors.brandPrimary
                                            .withValues(alpha: 0.2),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.skewX(-SchaleTokens.skew),
                                    child: Text(
                                      'WELCOME BACK, ${widget.senseiName.toUpperCase()}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.2,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Spacer(flex: 4),
                          // Bottom thin sync bar
                          Padding(
                            padding: const EdgeInsets.fromLTRB(44, 0, 44, 28),
                            child: Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: Container(
                                    height: 3.5,
                                    color: BaColors.borderSky
                                        .withValues(alpha: 0.5),
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor:
                                          (t / 0.80).clamp(0.05, 1.0),
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              SchaleTokens.electricCyan,
                                              BaColors.brandPrimary,
                                              SchaleTokens.ssrPink,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 7),
                                Text(
                                  'SCHALE NEURAL ARCHIVE · 120Hz',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.4,
                                    color: BaColors.inkSecondary
                                        .withValues(alpha: 0.72),
                                  ),
                                ),
                              ],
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
        },
      ),
    );
  }
}

class _ShittimIntroPainter extends CustomPainter {
  final double progress;
  final double haloScale;

  const _ShittimIntroPainter({
    required this.progress,
    required this.haloScale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Matches launch_background.xml sky-mist gradient seamlessly
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD8F0FF), Color(0xFFEAF6FF), Color(0xFFFFFFFF)],
        ).createShader(rect),
    );

    // Subtle tactical blueprint grid
    final gridPaint = Paint()
      ..color = BaColors.brandPrimary.withValues(alpha: 0.065)
      ..strokeWidth = 0.8;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Diagonal light beam sweeping across canvas
    final sweepX = size.width * (-0.3 + progress * 1.5);
    final beam = Path()
      ..moveTo(sweepX, 0)
      ..lineTo(sweepX + size.width * 0.28, 0)
      ..lineTo(sweepX - size.width * 0.08, size.height)
      ..lineTo(sweepX - size.width * 0.36, size.height)
      ..close();
    canvas.drawPath(
      beam,
      Paint()..color = Colors.white.withValues(alpha: 0.38),
    );

    // Center Schale Double Halo Emblem
    final center = Offset(size.width / 2, size.height * 0.38);
    final baseR = 64.0 * haloScale.clamp(0.01, 1.15);

    // Expanding shockwave ring
    final waveT = (progress / 0.65).clamp(0.0, 1.0);
    if (waveT < 1.0) {
      canvas.drawCircle(
        center,
        baseR * (0.8 + waveT * 1.35),
        Paint()
          ..color = SchaleTokens.electricCyan.withValues(alpha: (1 - waveT) * 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
    }

    // Outer rotating Schale Halo ring
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.24 + progress * 0.85);
    canvas.drawCircle(
      Offset.zero,
      baseR,
      Paint()
        ..color = BaColors.brandPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2,
    );
    // Pink SSR accent arc
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: baseR),
      -math.pi * 0.35,
      math.pi * 0.42,
      false,
      Paint()
        ..color = SchaleTokens.ssrPink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round,
    );
    // 4 tactical crosshair ticks
    final tickPaint = Paint()
      ..color = BaColors.brandPrimary
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      canvas.drawLine(
        Offset(math.cos(a) * (baseR - 8), math.sin(a) * (baseR - 8)),
        Offset(math.cos(a) * (baseR + 10), math.sin(a) * (baseR + 10)),
        tickPaint,
      );
    }
    canvas.restore();

    // Inner counter-rotating cyan ring
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(0.4 - progress * 1.1);
    canvas.drawCircle(
      Offset.zero,
      baseR * 0.70,
      Paint()
        ..color = SchaleTokens.electricCyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.restore();

    // Center radiant 4-point star
    final starR = baseR * 0.42;
    final innerR = starR * 0.32;
    final star = Path();
    for (int i = 0; i < 8; i++) {
      final r = i.isEven ? starR : innerR;
      final a = i * math.pi / 4 - math.pi / 2;
      final pt = Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
      if (i == 0) {
        star.moveTo(pt.dx, pt.dy);
      } else {
        star.lineTo(pt.dx, pt.dy);
      }
    }
    star.close();
    canvas.drawPath(star, Paint()..color = BaColors.brandPrimary);
    canvas.drawCircle(center, starR * 0.16, Paint()..color = Colors.white);

    // Horizontal scanning laser line
    final scanY = size.height * (0.14 + progress * 0.72);
    final scanAlpha = math.sin(progress * math.pi) * 0.45;
    if (scanAlpha > 0.02) {
      canvas.drawLine(
        Offset(0, scanY),
        Offset(size.width, scanY),
        Paint()
          ..color = SchaleTokens.electricCyan.withValues(alpha: scanAlpha)
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ShittimIntroPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.haloScale != haloScale;
}
